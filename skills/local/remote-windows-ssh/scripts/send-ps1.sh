#!/usr/bin/env bash
# Передать .ps1 на удалённую Windows-машину и выполнить, минуя подводные камни.
#
# Решает три проблемы разом, каждая из которых уже стоила потерянного времени.
#
# 1. КИРИЛЛИЦА ЛОМАЕТ СКРИПТ. PowerShell через SSH читает .ps1 как ANSI.
#    Любой не-ASCII байт в файле ломает разбор — иногда тихо, иногда с
#    сообщением об ошибке в невнятном месте. Проверяем файл ДО отправки и
#    отказываемся молчать не будем.
#
# 2. ЭХИРОВАНИЕ. Файл с кавычками, $переменными и обратными слэшами нельзя
#    запихнуть в команду ssh одной строкой — оболочка съест содержимое.
#    Поэтому файл кодируется в base64 и пишется на удалённую машину
#    бинарно, а выполняется уже оттуда.
#
# 3. МОСТИК ПО SSH. Windows-OpenSSH по умолчанию не даёт scp путь с
#    прямой слэш, поэтому используется путь Windows-стиля C:/Users/<u>/.
#
# Использование:
#   send-ps1.sh путь/к/скрипту.ps1                 # выполнить и показать вывод
#   OUT=/tmp/x.txt send-ps1.sh скрипт.ps1          # вывод в файл на Windows
#   send-ps1.sh скрипт.ps1                         # вывод уже в stdout
#
# Скрипт на Windows кладётся рядом с профилем пользователя, выполняется и
# остаётся там. Убирать за собой не нужно: имя фиксированное, следующий
# запуск перезапишет.
set -uo pipefail

HOST="${WIN_HOST:-192.168.0.183}"
USER="${WIN_USER:-white}"
KEY="${WIN_KEY:-$HOME/.ssh/wl_winserver_key}"
REMOTE_NAME="_opencode_task.ps1"
REMOTE_WIN="C:\\Users\\${USER}\\${REMOTE_NAME}"
REMOTE_POSIX="C:/Users/${USER}/${REMOTE_NAME}"

if [ $# -eq 0 ]; then
    echo "Использование: $0 <путь к .ps1>" >&2
    echo "Переменные: WIN_HOST=$HOST WIN_USER=$USER WIN_KEY=$KEY OUT=<файл на Windows>" >&2
    exit 1
fi

SRC="$1"
[ -f "$SRC" ] || { echo "Нет такого файла: $SRC" >&2; exit 1; }

# --- проверка на не-ASCII -------------------------------------------------
# Считаем именно байты с высоким битом, а не "небуквенные символы":
# латиница и цифры проходят, кириллица и любой мусор — нет.
NB=$(LC_ALL=C grep -c $'[\x80-\xFF]' "$SRC" || true)
if [ "${NB:-0}" -gt 0 ]; then
    echo "ОТКАЗ: в $SRC найдено $NB строк с не-ASCII байтами." >&2
    echo "PowerShell через SSH читает .ps1 как ANSI и сломает разбор." >&2
    echo "Покажи эти строки и перепиши комментарии и вывод по-английски:" >&2
    LC_ALL=C grep -n $'[\x80-\xFF]' "$SRC" | head -10 | sed 's/^/    /' >&2
    exit 1
fi
echo "  проверка ASCII: ок"

B64=$(base64 -w0 "$SRC")
SIZE=$(stat -c %s "$SRC")
echo "  файл: $SIZE байт, base64: ${#B64} символов"

# --- запись на удалённую машину ------------------------------------------
# Пишем через PowerShell, а не scp: так файл гарантированно ляжет
# байт-в-байт, независимо от того, как scp договорился о переводах строк.
ssh -o BatchMode=yes -o ConnectTimeout=20 -i "$KEY" "$USER@$HOST" \
    "powershell -NoProfile -Command \"[IO.File]::WriteAllText('${REMOTE_WIN}.b64','${B64}')\"" \
    >/dev/null 2>&1 || { echo "Не удалось передать файл на удалённую машину" >&2; exit 1; }
ssh -o BatchMode=yes -o ConnectTimeout=20 -i "$KEY" "$USER@$HOST" \
    "powershell -NoProfile -ExecutionPolicy Bypass -Command \"[IO.File]::WriteAllBytes('${REMOTE_WIN}', [Convert]::FromBase64String([IO.File]::ReadAllText('${REMOTE_WIN}.b64'))); Remove-Item '${REMOTE_WIN}.b64'\"" \
    >/dev/null 2>&1 || { echo "Не удалось записать файл на удалённую машину" >&2; exit 1; }
echo "  записано: ${REMOTE_POSIX}"

# --- запуск ---------------------------------------------------------------
# Если задан OUT, скрипт сам сохраняет свой вывод в этот файл — так
# результат переживает любые проблемы с кодировкой в канале SSH.
if [ -n "${OUT:-}" ]; then
    OUT_WIN="C:\\Users\\${USER}\\$(basename "$OUT")"
    echo "  вывод пишется на Windows в: ${OUT_WIN}"
    RUN="& '${REMOTE_WIN}' *>&1 | Out-File -Encoding UTF8 '${OUT_WIN}'; Write-Output 'DONE_OUT'"
else
    RUN="& '${REMOTE_WIN}'"
fi

echo
echo "=== вывод ==="
ssh -o BatchMode=yes -o ConnectTimeout=20 -i "$KEY" "$USER@$HOST" \
    "powershell -NoProfile -ExecutionPolicy Bypass -Command \"${RUN}\"" 2>&1 | tr -d '\r'

if [ -n "${OUT:-}" ]; then
    echo
    echo "=== забираю результат ==="
    scp -q -o BatchMode=yes -o ConnectTimeout=20 -i "$KEY" \
        "$USER@$HOST:${REMOTE_POSIX%/*}/$(basename "$OUT")" "$OUT" 2>&1 | head -3
    # PowerShell 5.1 пишет UTF8 с BOM, он мешает сравнению строк. Убираем.
    if [ -f "$OUT" ]; then
        sed -i '1s/^\xEF\xBB\xBF//' "$OUT" 2>/dev/null
        echo "  сохранено локально: $OUT ($(stat -c %s "$OUT") байт)"
    fi
fi