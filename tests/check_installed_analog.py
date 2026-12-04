"""Read-only verification of the installed controller layout; no process writes."""
from pathlib import Path
import hashlib
import re
import struct
import sys

exe = Path(sys.argv[1])
import zipfile
if exe.suffix.lower() == '.zip':
    with zipfile.ZipFile(exe) as archive:
        name = next(n for n in archive.namelist() if n.lower().endswith('ppssppwindows64.exe'))
        data = archive.read(name)
else:
    data = exe.read_bytes()
source = (Path(__file__).resolve().parents[1] / 'VC2-Analog.ahk').read_text(encoding='utf-8-sig')
official_hash = re.search(r'OfficialExeHash := "([0-9A-F]+)"', source)[1]
official = hashlib.sha256(data).hexdigest().upper() == official_hash
expected_hash = re.search(r'ExeHash := "([0-9A-F]+)"', source)[1]
stick_rva = int(re.search(r'StickRVA := (0x[0-9A-Fa-f]+)', source)[1], 16)
if official:
    expected_hash = official_hash
    stick_rva = int(re.search(r'OfficialStickRVA := (0x[0-9A-Fa-f]+)', source)[1], 16)
assert hashlib.sha256(data).hexdigest().upper() == expected_hash, 'Unsupported executable'
peek_rva = 0x4147E8 if official else 0x414378
set_rva = 0x414A6A if official else 0x4145FA
pe = struct.unpack_from('<I', data, 0x3c)[0]
assert data[pe:pe+4] == b'PE\0\0'
machine, sections = struct.unpack_from('<HH', data, pe+4)
assert machine == 0x8664
optional_size = struct.unpack_from('<H', data, pe+20)[0]
section_start = pe+24+optional_size
section_data = []
for index in range(sections):
    offset = section_start+index*40
    virtual_size, rva, raw_size, raw_offset = struct.unpack_from('<IIII', data, offset+8)
    flags = struct.unpack_from('<I', data, offset+36)[0]
    section_data.append((rva, max(virtual_size, raw_size), raw_offset, raw_size, flags))

def read_rva(rva, size):
    for start, _, offset, raw_size, _ in section_data:
        if start <= rva and rva+size <= start+raw_size:
            return data[offset+rva-start:offset+rva-start+size]
    raise AssertionError(f'RVA outside file: {rva:#x}')

assert read_rva(peek_rva,21).hex().upper() == ('F30F100DE401A2004C8D05B9A1E000410FB6447008' if official else 'F30F100D74C8A1004C8D053946E000410FB6447008')
assert read_rva(set_rva,17).hex().upper() == ('488D15479FE000488D0D28EED900881C7A' if official else '488D15C743E000488D0D9892D900881C7A')
# Independently decode both RIP-relative LEA instructions. The read uses
# ctrlCurrent + stick*2 + 8; the write uses an already-offset base + stick*2.
peek_base = peek_rva+8+7+struct.unpack('<i',read_rva(peek_rva+11,4))[0]
write_base = set_rva+7+struct.unpack('<i',read_rva(set_rva+3,4))[0]
assert peek_base+8 == stick_rva == write_base
assert stick_rva % 2 == 0
assert any(start <= stick_rva and stick_rva+2 <= start+size and flags & 0x80000000
           for start,size,_,_,flags in section_data), 'Stick pair must be inside writable data'
print(f'Installed PPSSPP verified: SHA-256, both controller references, aligned two-byte output at RVA {stick_rva:#x}.')

# CorrectCursor: bMouseControl and the immediately adjacent bMouseConfine.
# The script only reads the first bool, never writes configuration memory.
mouse_rva = int(re.search(r'MouseControlRVA := (0x[0-9A-Fa-f]+)', source)[1], 16)
if official:
    mouse_rva = int(re.search(r'OfficialMouseControlRVA := (0x[0-9A-Fa-f]+)', source)[1], 16)
assert read_rva(0xDCA16,7).hex().upper() == ('803D59FD130100' if official else '803D599D130100')
assert read_rva(0xDCA72,7).hex().upper() == ('803DFEFC130100' if official else '803DFE9C130100')
mouse_reference = 0xDCA16+7+struct.unpack('<i', read_rva(0xDCA18,4))[0]
confine_reference = 0xDCA72+7+struct.unpack('<i', read_rva(0xDCA74,4))[0]
assert mouse_reference == mouse_rva and confine_reference == mouse_rva+1
# Independent second use of bMouseControl in the cursor visibility condition.
assert 0xDCA49+6+struct.unpack('<i',read_rva(0xDCA4B,4))[0] == mouse_rva
print(f'Native mouse flag verified from three cursor references at RVA {mouse_rva:#x} (read only).')
