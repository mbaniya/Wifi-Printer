"""Synthetic ELF controls for package verification – no executable is run."""
import importlib.util
import pathlib
import struct
import sys

path = pathlib.Path(__file__).resolve().parents[1] / "scripts" / "check-android-native.py"
spec = importlib.util.spec_from_file_location("native_check", path)
native = importlib.util.module_from_spec(spec)
spec.loader.exec_module(native)

def elf(alignment, *, offset=0, vaddr=0, memsz=120, filesz=120, kind=1):
    ident = b"\x7fELF\x02\x01\x01" + b"\0" * 9
    header = struct.pack("<16sHHIQQQIHHHHHH", ident, 3, 183, 1, 0, 64, 0, 0, 64, 56, 1, 0, 0, 0)
    return header + struct.pack("<IIQQQQQQ", kind, 5, offset, vaddr, 0, filesz, memsz, alignment)

assert native.load_alignments(elf(16384)) == [16384]
assert native.load_alignments(elf(65536)) == [65536]
for invalid in [elf(4096), elf(8192), elf(24576), elf(0), elf(16384, vaddr=1),
                elf(16384, filesz=121), elf(16384, kind=2), elf(16384)[:-1], b"invalid"]:
    try:
        native.load_alignments(invalid)
    except ValueError:
        continue
    raise AssertionError("invalid ELF accepted")
print("PASS: native ELF alignment controls (2 positive, 9 negative)")
