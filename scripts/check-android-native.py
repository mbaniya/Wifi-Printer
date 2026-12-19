#!/usr/bin/env python3
"""Inventory APK native libraries and check ELF PT_LOAD alignment for 64-bit ABIs.

This inspects actual packaged bytes, not the Gradle dependency declarations.
ZIP alignment is checked separately with the Android SDK zipalign utility.
"""
import hashlib
import pathlib
import struct
import sys
import zipfile

PAGE = 16384


def load_alignments(data):
    if len(data) < 64 or data[:4] != b"\x7fELF" or data[4] != 2 or data[5] not in (1, 2):
        raise ValueError("expected a 64-bit ELF shared library")
    endian = "<" if data[5] == 1 else ">"
    header = struct.unpack_from(endian + "16sHHIQQQIHHHHHH", data)
    offset, entry_size, count = header[5], header[9], header[10]
    if entry_size != 56 or not count or offset < 64 or offset + entry_size * count > len(data):
        raise ValueError("invalid ELF program header table")
    loads = []
    for index in range(count):
        kind, flags, file_offset, vaddr, paddr, filesz, memsz, alignment = struct.unpack_from(
            endian + "IIQQQQQQ", data, offset + index * entry_size)
        if kind == 1:
            if filesz > memsz or file_offset + filesz > len(data):
                raise ValueError("invalid load segment bounds")
            loads.append(alignment)
            if alignment < PAGE or alignment & (alignment - 1) or (file_offset - vaddr) % alignment:
                raise ValueError(f"invalid 16 KiB load alignment: {alignment}")
    if not loads:
        raise ValueError("no load segments")
    return loads


def check(apk):
    failures = []
    count = 0
    with zipfile.ZipFile(apk) as archive:
        for entry in archive.infolist():
            path = pathlib.PurePosixPath(entry.filename)
            if len(path.parts) != 3 or path.parts[0] != "lib" or path.suffix != ".so":
                continue
            data = archive.read(entry)
            count += 1
            print(f"{entry.filename} {len(data)} bytes SHA256={hashlib.sha256(data).hexdigest()}")
            if path.parts[1] not in ("arm64-v8a", "x86_64"):
                print("  16 KiB ELF check not applicable to this ABI")
                continue
            try:
                print("  PT_LOAD alignments:", *load_alignments(data))
            except ValueError as error:
                failures.append(f"{entry.filename}: {error}")
    if count == 0:
        failures.append("no native libraries found")
    for failure in failures:
        print("FAIL:", failure)
    if failures:
        return 1
    print(f"PASS: inventoried {count} libraries; checked all packaged 64-bit ELF load segments")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: check-android-native.py path.apk")
    sys.exit(check(sys.argv[1]))
