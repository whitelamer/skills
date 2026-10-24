#!/usr/bin/env bash
# Release /dev/sdd completely so the disk can be moved back into the machine.
#
# Context (11.10.2026): while diagnosing the disk, my scripts created two
# read-only loop devices on it. udisks2 noticed the NTFS signature on those
# loops and mounted them itself:
#     /dev/loop18 -> /media/whitelamer/12C2BAE2C2BAC8ED
#     /dev/loop19 -> /media/whitelamer/Обмен
# Both are read-only, so no data is at risk, but they must be released before
# the disk is unplugged or the filesystem could be left in a dirty state.
#
# Order matters: unmount FIRST, detach loops SECOND. Detaching a loop that is
# still mounted fails, which is why two earlier cleanup attempts reported
# "осталось петель: 2".
#
# udisksctl is used for the unmount because plain umount does not tell udisks
# the volume was released, and udisks then mounts it straight back.
#
# Nothing here writes to the disk.
set -uo pipefail

DEV="${DEV:-/dev/sdd}"

echo "=== Состояние до очистки ==="
losetup -a 2>/dev/null | grep "$DEV" | sed 's/^/  петля: /'
findmnt -rn -o SOURCE,TARGET,FSTYPE | grep -E "/dev/(sdd|loop)" | grep -i ntfs | sed 's/^/  монтирование: /'

echo
echo "=== 1. Размонтирую через udisks2 (чтобы не смонтировал обратно) ==="
for lp in $(losetup -a 2>/dev/null | grep "$DEV" | cut -d: -f1); do
    tgt=$(findmnt -rn -o TARGET --source "$lp" 2>/dev/null)
    if [ -n "$tgt" ]; then
        printf "  %s (%s): " "$lp" "$tgt"
        if udisksctl unmount -b "$lp" >/dev/null 2>&1; then
            echo "размонтировано"
        elif umount "$tgt" 2>/dev/null; then
            echo "размонтировано через umount"
        else
            echo "НЕ УДАЛОСЬ размонтировать"
        fi
    else
        printf "  %s: не смонтировано\n" "$lp"
    fi
done

echo
echo "=== 2. Отсоединяю петли ==="
for lp in $(losetup -a 2>/dev/null | grep "$DEV" | cut -d: -f1); do
    printf "  %s: " "$lp"
    if losetup -d "$lp" 2>/tmp/ld.err; then
        echo "отсоединена"
    else
        echo "НЕ УДАЛОСЬ: $(tr -d '\n' < /tmp/ld.err)"
    fi
done

echo
echo "=== 3. Итог ==="
left=$(losetup -a 2>/dev/null | grep -c "$DEV")
mnt=$(findmnt -rn -o SOURCE | grep -cE "^/dev/(sdd|loop)")
echo "  петель на $DEV осталось: $left"
echo "  монтирований с sdd/loop:  $mnt"

if [ "$left" -eq 0 ] && [ "$mnt" -eq 0 ]; then
    echo
    echo "  ГОТОВО: диск ничего не держит, его можно отключать."
    echo "  Перед отключением имеет смысл синхронизировать буферы:"
    echo "      sudo sync"
    echo "  после отключения в другой машине:"
    echo "      sudo hdparm -C /dev/sdX    # должно показать drive state: active/idle"
    echo "  и проверить, что диск виден с ПРАВИЛЬНЫМ размером сектора:"
    echo "      sudo smartctl -x /dev/sdX | grep 'Sector Sizes'"
    echo "  ожидается 512 bytes logical — если 4096, значит тот же переходник."
else
    echo
    echo "  ОСТАСЬСЯ: что-то ещё держит диск, выньте кабель только после разбора."
fi
