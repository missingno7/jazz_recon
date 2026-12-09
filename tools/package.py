"""Distribution packaging of JAZZ.EXE: the developers' post-link rename of the DPMI runtime files.

    python tools/package.py RAW.EXE OUT.EXE

BPC 7 links its DPMI loader stub with the runtime file names RTM.EXE and DPMI16BI.OVL. The shipped game installs
them as RTM.000 and DPMI.000 (like its data files: BLOCKS.000, SOUNDS.000), and every Jazz release in assets/
carries the .000 names in the stub, while no file of the pinned BP 7.0/7.01 toolchain contains them (STRONG:
a post-link step of the original distribution, not compiler output). This step reproduces exactly that rename:

  file offset 0BA4, 8-byte field:  'rtm.exe' NUL        -> 'rtm.000' NUL
  file offset 0BAC, 13-byte field: 'dpmi16bi.ovl' NUL   -> 'dpmi.000' NUL NUL NUL NUL NUL

Both fields lie in the MZ stub, before the NE header. The step refuses any input whose bytes at those offsets
are not the expected compiler output, writes OUT as a separate file (RAW is never modified), and checks that
OUT differs from RAW in exactly the 11 bytes the rename changes and nowhere else. Nothing else is ever edited.
"""
import struct
import sys
from pathlib import Path

FIELDS = [  # (file offset, compiler output, shipped value) - equal lengths, NUL-padded
    (0x0BA4, b'rtm.exe\x00', b'rtm.000\x00'),
    (0x0BAC, b'dpmi16bi.ovl\x00', b'dpmi.000\x00\x00\x00\x00\x00'),
]
CHANGED = 11      # bytes that differ between the two values (3 + 8)


def package(raw: bytes) -> bytes:
    ne_off = struct.unpack_from('<I', raw, 0x3C)[0]
    out = bytearray(raw)
    for off, old, new in FIELDS:
        assert len(old) == len(new)
        if off + len(old) > ne_off:
            raise ValueError(f'field at {off:04X} is not inside the MZ stub (NE header at {ne_off:04X})')
        if raw[off:off + len(old)] != old:
            raise ValueError(f'unexpected bytes at {off:04X}: {raw[off:off + len(old)]!r}, expected {old!r}')
        out[off:off + len(new)] = new
    diff = [i for i in range(len(raw)) if raw[i] != out[i]]
    allowed = {off + i for off, old, new in FIELDS for i in range(len(old)) if old[i] != new[i]}
    if len(out) != len(raw) or set(diff) != allowed or len(diff) != CHANGED:
        raise ValueError(f'packaging changed {len(diff)} bytes outside the documented fields')
    return bytes(out)


def main():
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    raw_p, out_p = Path(sys.argv[1]), Path(sys.argv[2])
    if raw_p.resolve() == out_p.resolve():
        raise SystemExit('OUT must be a separate file; the raw compiler output is kept')
    out = package(raw_p.read_bytes())
    out_p.parent.mkdir(parents=True, exist_ok=True)
    out_p.write_bytes(out)
    print(out_p)


if __name__ == '__main__':
    main()
