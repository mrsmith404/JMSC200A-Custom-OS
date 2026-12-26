"""Minimal Android LP (liblp) metadata parser and partition unpacker for super.img."""
import os
import struct
import sys

LP_METADATA_GEOMETRY_MAGIC = 0x616C4467
LP_METADATA_HEADER_MAGIC = 0x414C5030
LP_GEOMETRY_OFFSET = 4096
LP_SECTOR_SIZE = 512


def parse_super(super_path, out_dir=None):
    with open(super_path, "rb") as f:
        f.seek(LP_GEOMETRY_OFFSET)
        geom = f.read(64)
        magic, struct_size, checksum, metadata_max_size, metadata_slot_count, logical_block_size = struct.unpack(
            "<II32sIII", geom[:52]
        )
        if magic != LP_METADATA_GEOMETRY_MAGIC:
            # Try backup geometry at 0? Wait: standard primary header is at 4096 + 4096 = 8192
            raise ValueError(f"Bad geometry magic: 0x{magic:x}")

        hdr_offset = LP_GEOMETRY_OFFSET + 8192  # primary + backup 4KB geometry = 0x3000
        f.seek(hdr_offset)
        hdr = f.read(256)
        h_magic, maj, min_v, hdr_sz = struct.unpack("<IHHI", hdr[:12])
        if h_magic != LP_METADATA_HEADER_MAGIC:
            raise ValueError(f"Bad header magic: 0x{h_magic:x} at 0x{hdr_offset:x}")

        tables_size = struct.unpack("<I", hdr[44:48])[0]
        # Table descriptors start at byte 80 (v1.0) or wait: let's unpack exact LpMetadataHeader v1.2
        # magic(4), maj(2), min(2), hdr_size(4), hdr_checksum(32), tables_size(4), tables_checksum(32) = 80 bytes!
        # Then 4 LpMetadataTableDescriptor (offset:u32, num_entries:u32, entry_size:u32) * 4 = 48 bytes
        part_off, part_cnt, part_sz = struct.unpack("<III", hdr[80:92])
        ext_off, ext_cnt, ext_sz = struct.unpack("<III", hdr[92:104])
        grp_off, grp_cnt, grp_sz = struct.unpack("<III", hdr[104:116])
        blk_off, blk_cnt, blk_sz = struct.unpack("<III", hdr[116:128])

        f.seek(hdr_offset + hdr_sz)
        tables = f.read(tables_size)

        extents = []
        for i in range(ext_cnt):
            e = tables[ext_off + i * ext_sz : ext_off + (i + 1) * ext_sz]
            num_sectors, target_type, target_data, target_source = struct.unpack("<QIQI", e[:24])
            extents.append((num_sectors, target_type, target_data, target_source))

        parts = []
        for i in range(part_cnt):
            p = tables[part_off + i * part_sz : part_off + (i + 1) * part_sz]
            name = p[:36].split(b"\x00", 1)[0].decode("ascii", "ignore")
            attrs, first_ext, num_exts, grp_idx = struct.unpack("<IIII", p[36:52])
            parts.append((name, attrs, first_ext, num_exts, grp_idx))

        for name, attrs, first_ext, num_exts, grp_idx in parts:
            part_exts = extents[first_ext : first_ext + num_exts]
            total_bytes = sum(e[0] for e in part_exts) * LP_SECTOR_SIZE
            print(f"{name:20s} extents={num_exts:2d} size={total_bytes:12d} ({total_bytes/1048576:.2f} MiB)")
            if out_dir and total_bytes > 0:
                os.makedirs(out_dir, exist_ok=True)
                out_file = os.path.join(out_dir, f"{name}.img")
                with open(out_file, "wb") as out:
                    for num_sec, ttype, tdata, tsrc in part_exts:
                        if ttype == 0:  # LP_TARGET_TYPE_LINEAR
                            f.seek(tdata * LP_SECTOR_SIZE)
                            rem = num_sec * LP_SECTOR_SIZE
                            while rem > 0:
                                chunk = f.read(min(rem, 4 * 1024 * 1024))
                                out.write(chunk)
                                rem -= len(chunk)
                        else:
                            out.write(b"\x00" * (num_sec * LP_SECTOR_SIZE))


if __name__ == "__main__":
    super_img = sys.argv[1]
    out_dir = sys.argv[2] if len(sys.argv) > 2 else None
    parse_super(super_img, out_dir)
