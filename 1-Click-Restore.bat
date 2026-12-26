@echo off
title JMSC200A Stock Restore - 1-Click Rollback (mrsmith404)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\guided_flash.ps1" -Restore
pause
