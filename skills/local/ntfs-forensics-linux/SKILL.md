---
name: ntfs-forensics-linux
description: >-
  Inspect a Windows NTFS volume from Linux — read the boot sector and partition table, loop-mount partitions read-only, examine the Windows installation, and read the BCD. Includes the ntfs-3g reparse-tag trap that makes healthy Windows installs look destroyed. Use when diagnosing a Windows disk that will not boot, checking whether kernel/HAL/winload files are present, reading NTFS reparse points, or when a mounted Windows partition shows thousands of "dangling symlinks". Triggers: Windows won't boot, read NTFS from Linux, ntfs-3g vs ntfs3, reparse tag, bootrec, BCD, fix Windows boot, диск Windows не грузится, прочитать Windows раздел с Linux.
metadata:
  triggers:
    - Windows не грузится
    - не загружается Windows
    - прочитать NTFS из Linux
    - ntfs3
    - ntfs-3g
    - reparse tag
    - симлинки в System32
    - BCD
    - bootrec
    - partition table NTFS
    - Windows disk won't boot
    - inspect Windows install from Linux
    - ntoskrnl missing
---

# NTFS-форensics: читаем Windows-раздел из Linux

Всё проверено 11.10.2026 на диске TOSHIBA DT01ACA050 (`/dev/sdd`), на котором
не грузилась Windows. **Только чтение.** Запись на неисправный или неясный
диск — не делать без явного согласия владельца.

## Главная ловушка: ntfs-3g врёт про Windows

**`ntfs-3g` не поддерживает reparse tag `0x80000017`.** Windows использует его
для связей хранилища компонентов. `ntfs-3g` превращает такие записи в
симлинки с текстом «unsupported reparse tag» вместо настоящей цели.

Что из этого следует:

```
ntfs-3g:  ntoskrnl.exe -> unsupported reparse tag 0x80000017
          симлинков: 4007, ведут в существующее: 0
ntfs3:    ntoskrnl.exe  10 859 424 байта
          симлинков верхнего уровня: 0
```

Отсюда два неверных вывода, которые я сделал и должен был отозвать:

1. **«В Windows нет ядра»** — неверно. Ядро есть, 10,8 МБ. Ошибка в том, что
   `find -printf %s` по симлинку печатает **длину строки цели** (34 байта), а
   не размер файла.
2. **«Сбой Windows разрушил установку»** — не подтверждено. Логи о неудачном
   `sysreset` есть, повреждения файлов из этого не следует.

### Правило

Читать NTFS с Windows только через ядерный драйвер:

```bash
mount -t ntfs3 -o ro <раздел> <точка>
```

### `ntfs-3g` не удалять

Он в системе нужен: **`ntfs3` отказывается открывать грязные тома** (тома,
которые Windows не завершила штатно) — это защита, сообщение
`volume is dirty and "force" flag is not set`. `ntfs-3g` такой том открывает
только на чтение. Удалите — потеряете единственный способ читать грязный том
без починки из Windows.

На этой машине `mount -t ntfs` идёт через `/sbin/mount.ntfs` →
`mount.ntfs-3g`. Просто указывать `-t ntfs3`.

## Порядок диагностики

### 1. Геометрия — фундамент всего

```bash
sudo smartctl -x /dev/sdX | grep 'Sector Sizes'
```

**`512 bytes logical` — обязательное условие.** Если `4096 bytes logical`,
диск подключён через USB-переходник, который врёт ядру, и **Windows тоже не
прочитает разделы** — она увидит мусор. Починить через такой переходник
нельзя в принципе, нужен прямой SATA или другой мост.

Это причина, по которой «ремонт через переходник» может не работать вообще:
не потому, что сломан диск, а потому что сломан доступ к диску.

### 2. Таблица разделов

```bash
sudo ./scripts/check-mbr.py /dev/sdX
```

Проверяет сигнатуру `0x55AA` и разбирает 4 primary-раздела. Если диск
читается — значит и Windows прочитает, если у неё правильная геометрия.

### 3. Loop-монтирование по смещениям

Смещения в 512-байтных LBA. Нужен root:

```bash
b=$(( $1 * 512 ))
LP=$(sudo losetup --find --show --read-only --offset "$b" --sizelimit "$(( $2 * 512 ))" /dev/sdX)
sudo mount -t ntfs3 -o ro "$LP" /mnt/цель
```

**Петли залипают между прогонами.** В конце скрипта обязательно
`umount`, потом `losetup -d`, в таком порядке — иначе отсоединение падает.

**`udisks2` вмешивается:** увидев NTFS-сигнатуру на петле, он монтирует её
сам в `/media/<user>/<метка>`, и после этого `losetup -d` не сработает. Отсюда
илюзия «петли не отсоединяются». Гасить через `udisksctl unmount -b /dev/loopN`,
а не через `umount`. Готовый порядок — `scripts/release-sdd.sh`.

### 4. Что смотреть в установке Windows

```bash
ls -l /mnt/p2/Windows/System32/{ntoskrnl.exe,hal.dll,winload.exe,bootmgr.exe}
```

Нормальный размер ядра Windows 10 — около 10 МБ. Если видишь 34 байта или
«unsupported reparse tag» — это не размер файла, см. ловушку выше.

### 5. BCD

`Boot/BCD` на активном разделе — реестр-улей, но для поиска путей хватает
разбора UTF-16 строк:

```bash
python3 ./scripts/bcd-strings.py /tmp/bcd-p1.copy
```

Ищи в выводе путь, на который настроен загрузчик. Типичная находка после
неудачного сброса Windows — запись на каталог `$Windows.~BT\NewOS\WINDOWS`
(промежуточная площадка новой системы), а не на рабочий `\WINDOWS`. Признак:
загрузка падает с предложением восстановления, хотя файлы системы целы.

**Текстовый разбор не даёт структуры.** Чтобы увидеть, какой идентификатор у
какой записи, нужен hivex:
`sudo apt install hivex-tools`, затем `hivexshll`. Стоит того, если
`bootrec` не помогает и надо понять, что именно в BCD связано с чем.

### 6. Логи установки, если «что-то сломалось»

Читать журналы в `%WINDIR%\inf\setupapi.dev.log` и `setupact.log`. Дату и
текст ошибки искать по `sysreset`, `srRefreshMain`. Так находится, что
именно сломалось — не «почему не грузится», а «что запускалось и чем
кончилось».

## Где чинить

Всё вышеперечисленное — диагностика. Починка загрузки делается **изнутри
машины через SATA**, не через переходник и не из Linux:

```
bootrec /fixmbr
bootrec /fixboot
bcdboot C:\Windows /s C: /f BIOS /l ru-ru
```

Загрузка с установочного носителя → «Не знаю, что делать» → командная строка.
`/s C:` — раздел с Windows, системный раздел Windows подставит сама по
`BOOTNXT`. Разделы с данными (игры, фото) эти команды не трогают.

## Правила осторожности

- **Только чтение**, пока владелец явно не согласился на запись. Особенно
  когда SMART чистый, но причина поломки не установлена.
- Не утверждать «диск разрушен», пока это не проверено. SMART
  `PASSED`, `Reallocated_Sector_Ct` 0 и `Current_Pending_Sector` 0 означают,
  что диск **исправен**, и ремонт возможен.
- Каждый вывод — команда и её вывод. Гипотеза без проверки остаётся гипотезой,
  и если она ошибочная — отзывается явно.

## Скрипты

| Файл | Что делает |
|---|---|
| `scripts/check-mbr.py` | Разбор MBR: сигнатура, 4 primary-раздела, границы в байтах |
| `scripts/bcd-strings.py` | UTF-16 строки из BCD — по ним видно, куда настроен загрузчик |
| `scripts/release-sdd.sh` | Корректный порядок: `udisksctl unmount`, потом `losetup -d` |

Все три — из реальной диагностики, отработали. Взять из
`/var/storage/backups/scripts/20261011-workspace-cleanup/sdd-disk-diagnosis/`,
если потеряются.