#!/usr/bin/env python3
"""Read-only inspection of a disk whose sector size is reported incorrectly.

Situation (11.10.2026): /dev/sdd is a TOSHIBA DT01ACA050, 500 GB. The drive
itself reports 512-byte logical sectors (smartctl -x: "512 bytes logical,
4096 bytes physical"), but the USB-to-ATA bridge tells the kernel 4096, so the
kernel logs "p2 size ... extends beyond EOD" and sgdisk reports
"invalid GPT". The MBR on the media is written in 512-byte units and is fine.

Because the kernel now believes a logical sector is 4096 bytes, every normal
tool that asks it to interpret the partition table gets nonsense. This script
bypasses the block layer entirely: it reads the first 4 KiB and decodes the
MBR partition entries by hand, treating every field as 512-byte units.

Strictly read-only. Opens the device O_RDONLY, reads 4096 bytes, closes.
Never writes, never mounts, never issues fsck or parted.
"""

import os
import struct
import sys
import uuid

DEV = sys.argv[1] if len(sys.argv) > 1 else "/dev/sdd"

# MBR partition entry field offsets, relative to the entry start (16 bytes).
OFF_TYPE = 4
OFF_START = 8
OFF_SIZE = 12

TYPE_NAMES = {
    0x00: "пусто",
    0x07: "NTFS / Microsoft basic data",
    0x27: "Windows Recovery Environment",
    0x42: "Windows Dynamic / LDM",
    0x82: "Linux swap",
    0x83: "Linux",
    0xEE: "GPT protective MBR",
    0xEF: "EFI System",
}

# GPT protective MBR signature, located at LBA 0.
PROTECTIVE_TYPE = 0xEE


def main() -> int:
    print(f"=== {DEV}: чтение MBR напрямую ===")

    try:
        fd = os.open(DEV, os.O_RDONLY)
    except OSError as exc:
        print(f"  НЕ ОТКРЫТЬ: {exc}")
        return 1

    try:
        # 4 KiB covers sector 0 under either sector-size assumption.
        raw = os.read(fd, 4096)
    finally:
        os.close(fd)

    print(f"  прочитано байт: {len(raw)}")
    if len(raw) < 512:
        print("  прочитано меньше сектора, разбор невозможен")
        return 1

    # Boot signature: last two bytes of the 512-byte boot sector.
    sig = raw[510:512]
    if sig == b"\x55\xaa":
        print("  сигнатура загрузки 0x55AA: ПРИСУТСТВУЕТ (загрузочный код на месте)")
    else:
        print(f"  сигнатура загрузки: {sig.hex()} — 0x55AA НЕТ, загрузочный код повреждён")

    # Disk signature at offset 440, used by Windows for drive letters.
    disk_sig = raw[440:444]
    print(f"  сигнатура диска:  {disk_sig.hex()}")

    # OEM name, 8 bytes at offset 3.
    oem = raw[3:11].decode("ascii", errors="replace").strip("\x00 ")
    print(f"  OEM-строка:      {oem!r}")

    print()
    print("=== Разделы MBR (все поля в 512-байтных единицах) ===")
    print(f"  {'#':<3}{'start LBA':>12}{'секторов':>12}{'ГБ':>9}  {'тип':<34}")

    first_nonempty = None
    for i in range(4):
        entry = raw[446 + i * 16 : 462 + i * 16]
        ptype = entry[OFF_TYPE]
        if ptype == 0x00:
            print(f"  {i + 1:<3}{'-':>12}{'-':>12}{'-':>9}  {'пусто':<34}")
            continue

        start, size = struct.unpack("<II", entry[OFF_START : OFF_SIZE + 4])
        gb = size * 512 / 1024**3
        name = TYPE_NAMES.get(ptype, f"неизвестный 0x{ptype:02X}")
        print(f"  {i + 1:<3}{start:>12}{size:>12}{gb:>9.1f}  {name:<34}")
        if first_nonempty is None:
            first_nonempty = start

    # GPT protective MBR means the real table is GPT, not these entries.
    protective = raw[446 + OFF_TYPE] == PROTECTIVE_TYPE
    print()
    if protective:
        print("  ВНИМАНИЕ: protective MBR — настоящая таблица в GPT, эти четыре")
        print("  записи служебные и ничего не описывают.")
        print("  Если sgdisk писал про invalid GPT, читать надо gpt, а не mbr.")
    else:
        print("  Это обычная MBR-таблица, protective MBR нет.")
        print(f"  Первый раздел начинается с LBA {first_nonempty} "
              f"(смещение {first_nonempty * 512} байт от начала диска).")

    print()
    print("=== Сверка с тем, что сообщает ядро ===")
    print("  Если ядро считает логический сектор 4096 байт, то все номера")
    print("  разделов выше надо делить на 8, чтобы получить то, что ожидает")
    print("  ядро. Например раздел 1 со старта 2048 станет 2048/8 = 256.")
    print("  Совпадения не будет — именно поэтому sgdisk и ругается на EOD.")

    return 0


if __name__ == "__main__":
    sys.exit(main())
