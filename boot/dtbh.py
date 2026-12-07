#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Pack and unpack the Samsung Exynos DTBH table (the boot image "dt" area).

Layout, read from the a7y18lte stock BOOT:
  header  : b"DTBH", u32 version (2), u32 count
  entry   : u32 chip, platform, subtype, hw_rev, hw_rev_end, offset, size, space
  header area padded to one page; each DTB padded to a page multiple.

  dtbh.py unpack dt.img outdir/
  dtbh.py pack out.img a.dtb:0:0 b.dtb:1:2 c.dtb:3:255
  dtbh.py selftest dt.img
"""
import struct, sys, os

MAGIC, VERSION, PAGE = b"DTBH", 2, 2048
CHIP, PLATFORM, SUBTYPE, SPACE = 0x1ECD, 0x50A6, 0x217584DA, 0x20  # a7y18lte defconfig values
HDR, ENT = 12, 32


def roundup(n):
    return (n + PAGE - 1) // PAGE * PAGE


def parse(data):
    magic, ver, count = struct.unpack_from("<4sII", data, 0)
    if magic != MAGIC or ver != VERSION:
        sys.exit(f"not a DTBH v{VERSION} table: {magic!r} v{ver}")
    out = []
    for i in range(count):
        chip, plat, sub, rev, rev_end, off, size, space = struct.unpack_from("<8I", data, HDR + ENT * i)
        fdt = data[off:off + size]
        if fdt[:4] != b"\xd0\x0d\xfe\xed":
            sys.exit(f"entry {i}: no FDT magic at {off:#x}")
        total = struct.unpack_from(">I", fdt, 4)[0]
        out.append(dict(chip=chip, platform=plat, subtype=sub, rev=rev, rev_end=rev_end, space=space, dtb=fdt[:total]))
    return out


def build(entries):
    offset = roundup(HDR + ENT * len(entries))
    head, body = bytearray(struct.pack("<4sII", MAGIC, VERSION, len(entries))), bytearray()
    for e in entries:
        size = roundup(len(e["dtb"]))
        head += struct.pack("<8I", e.get("chip", CHIP), e.get("platform", PLATFORM), e.get("subtype", SUBTYPE),
                            e["rev"], e["rev_end"], offset + len(body), size, e.get("space", SPACE))
        body += e["dtb"].ljust(size, b"\0")
    return bytes(head.ljust(offset, b"\0") + body)


def main(argv):
    if len(argv) < 3:
        sys.exit(__doc__)
    cmd = argv[1]
    if cmd == "unpack":
        os.makedirs(argv[3], exist_ok=True)
        for i, e in enumerate(parse(open(argv[2], "rb").read())):
            name = os.path.join(argv[3], f"dtb{i}_rev{e['rev']}-{e['rev_end']}.dtb")
            open(name, "wb").write(e["dtb"])
            print(f"{name} chip={e['chip']:#x} platform={e['platform']:#x} subtype={e['subtype']:#x} {len(e['dtb'])} bytes")
    elif cmd == "pack":
        entries = []
        for spec in argv[3:]:
            path, rev, rev_end = spec.rsplit(":", 2)
            entries.append(dict(rev=int(rev), rev_end=int(rev_end), dtb=open(path, "rb").read()))
        open(argv[2], "wb").write(build(entries))
        print(f"wrote {argv[2]}: {len(entries)} entries")
    elif cmd == "selftest":
        data = open(argv[2], "rb").read()
        again = build(parse(data))
        assert again == data, f"round trip differs ({len(again)} vs {len(data)} bytes)"
        print(f"selftest ok: rebuilt {len(data)} bytes identical")
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
