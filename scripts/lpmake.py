"""Minimal Android LP (liblp) v10.2 image packer for JMSC200A super.img."""
import hashlib
import os
import struct
import sys

LP_SECTOR_SIZE = 512
LP_GEOMETRY_OFFSET = 4096
LP_PRIMARY_META_OFFSET = 0x3000  # 12288
LP_DATA_START_SECTOR = 2048      # 1 MiB offset (1048576 bytes)
LP_ALIGNMENT = 512
LP_SUPER_TOTAL_SIZE = 2147483648  # 2 GiB
LP_GROUP_NAME = b"amlogic_dynamic_partitions_a"
LP_GROUP_MAX_SIZE = 2136997888


def pad36(b: bytes) -> bytes:
    assert len(b) <= 36
    return b + b"\x00" * (36 - len(b))


def pack_super(parts_dict, out_path, template_super_path):
    # Read exact 8KB geometry (0x1000..0x3000) and 256B header template from stock super
    with open(template_super_path, "rb") as tf:
        tf.seek(0)
        pre_geom = tf.read(LP_GEOMETRY_OFFSET)
        geom_8k = tf.read(8192)
        tf.seek(LP_PRIMARY_META_OFFSET)
        hdr_template = bytearray(tf.read(256))

    # Clear VIRTUAL_AB_DEVICE flag (offset 128) since we pack clean linear partitions without -cow
    struct.pack_into("<I", hdr_template, 128, 0)

    # Compute sequential sector allocations starting at LP_DATA_START_SECTOR
    cur_sec = LP_DATA_START_SECTOR
    part_entries = []
    ext_entries = []
    img_list = []

    for name, img_path in parts_dict:
        sz = os.path.getsize(img_path)
        if sz % LP_SECTOR_SIZE != 0:
            raise ValueError(f"{img_path} size {sz} is not sector-aligned")
        num_sec = sz // LP_SECTOR_SIZE
        # Align to 4096 bytes (8 sectors) for clean ext4 I/O
        if cur_sec % 8 != 0:
            cur_sec += 8 - (cur_sec % 8)
        first_ext = len(ext_entries)
        # LpMetadataExtent: num_sectors(Q), target_type=0(I), target_data(Q), target_source=0(I)
        ext_entries.append(struct.pack("<QIQI", num_sec, 0, cur_sec, 0))
        # attrs: readonly (0x1) = 1, group_index = 1
        part_entries.append(struct.pack("<36sIIII", pad36(name.encode("ascii")), 1, first_ext, 1, 1))
        img_list.append((name, cur_sec, sz, img_path))
        cur_sec += num_sec

    total_used_bytes = cur_sec * LP_SECTOR_SIZE
    if total_used_bytes > LP_SUPER_TOTAL_SIZE:
        raise ValueError(f"Partitions overflow super: {total_used_bytes} > {LP_SUPER_TOTAL_SIZE}")
    # Also check group max size (data bytes excluding 1 MiB metadata header)
    group_bytes = (cur_sec - LP_DATA_START_SECTOR) * LP_SECTOR_SIZE
    if group_bytes > LP_GROUP_MAX_SIZE:
        raise ValueError(f"Group size {group_bytes} exceeds max {LP_GROUP_MAX_SIZE}")

    # Groups: [0] default (flags=0, max=0), [1] amlogic_dynamic_partitions_a
    grp_entries = [
        struct.pack("<36sIQ", pad36(b"default"), 0, 0),
        struct.pack("<36sIQ", pad36(LP_GROUP_NAME), 0, LP_GROUP_MAX_SIZE),
    ]
    # Block device: super
    blk_entries = [
        struct.pack("<QIIQ36sI", LP_DATA_START_SECTOR, LP_ALIGNMENT, 0, LP_SUPER_TOTAL_SIZE, pad36(b"super"), 0)
    ]

    part_blob = b"".join(part_entries)
    ext_blob = b"".join(ext_entries)
    grp_blob = b"".join(grp_entries)
    blk_blob = b"".join(blk_entries)

    part_off = 0
    ext_off = part_off + len(part_blob)
    grp_off = ext_off + len(ext_blob)
    blk_off = grp_off + len(grp_blob)
    tables = part_blob + ext_blob + grp_blob + blk_blob
    tables_csum = hashlib.sha256(tables).digest()

    struct.pack_into("<I", hdr_template, 44, len(tables))
    hdr_template[48:80] = tables_csum
    struct.pack_into("<III", hdr_template, 80, part_off, len(part_entries), 52)
    struct.pack_into("<III", hdr_template, 92, ext_off, len(ext_entries), 24)
    struct.pack_into("<III", hdr_template, 104, grp_off, len(grp_entries), 48)
    struct.pack_into("<III", hdr_template, 116, blk_off, len(blk_entries), 64)

    # Zero header checksum [12:44] and hash entire 256-byte header
    hdr_template[12:44] = b"\x00" * 32
    hdr_csum = hashlib.sha256(hdr_template).digest()
    hdr_template[12:44] = hdr_csum

    meta_slot = bytes(hdr_template) + tables
    assert len(meta_slot) <= 65536
    meta_slot_padded = meta_slot + b"\x00" * (65536 - len(meta_slot))

    # Write output super image (2 GiB sparse-compatible / full raw image, actually write up to cur_sec or 2 GiB)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "wb") as out:
        out.write(pre_geom)
        out.write(geom_8k)
        # Write 3 primary + 3 backup metadata slots (6 * 64 KiB)
        for _ in range(6):
            out.write(meta_slot_padded)
        # Pad up to LP_DATA_START_SECTOR (1 MiB)
        pos = out.tell()
        assert pos <= LP_DATA_START_SECTOR * LP_SECTOR_SIZE
        out.write(b"\x00" * (LP_DATA_START_SECTOR * LP_SECTOR_SIZE - pos))
        for name, sec, sz, img_path in img_list:
            cur_pos = out.tell()
            target_pos = sec * LP_SECTOR_SIZE
            if target_pos > cur_pos:
                out.write(b"\x00" * (target_pos - cur_pos))
            with open(img_path, "rb") as pf:
                while True:
                    buf = pf.read(4 * 1024 * 1024)
                    if not buf:
                        break
                    out.write(buf)
        # Extend file to full 2 GiB without writing slow trailing zeros if possible (truncate)
        out.truncate(LP_SUPER_TOTAL_SIZE)

    print(f"Packed {out_path}: group_used={group_bytes/1048576:.2f} / {LP_GROUP_MAX_SIZE/1048576:.2f} MiB")
    for name, sec, sz, _ in img_list:
        print(f"  {name:16s} @ sector {sec:8d} ({sz/1048576:7.2f} MiB)")


if __name__ == "__main__":
    # Test roundtrip parse with lpunpack or pack args
    tmpl = sys.argv[1]
    out_img = sys.argv[2]
    pairs = []
    for arg in sys.argv[3:]:
        n, p = arg.split("=", 1)
        pairs.append((n, p))
    pack_super(pairs, out_img, tmpl)
