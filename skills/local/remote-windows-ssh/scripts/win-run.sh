#!/usr/bin/env bash
# Выполнить команду на удалённой Windows-машине по SSH с исправлением кодировки.
#
# Зачем он нужен. Через SSH Windows 10 отдаёт вывод в OEM-кодировке (cp866),
# поэтому русский текст приходит мусором и портит разбор. Лечится принудительным
# переключением на UTF-8: cmd /c "chcp 65001 > nul && <команда>".
#
# Это НЕ означает, что нельзя просто `ssh host <команда>`. Означает, что
# русский вывод будет нечитаемым, а сравнение строк по тексту может
# неожиданно провалиться.
#
# Проверено на win183 11.10.2026.
#
# Использование:
#   win-run.sh "hostname"
#   win-run.sh "docker ps"
#   win-run.sh "systeminfo" | head -20
set -uo pipefail

HOST="${WIN_HOST:-192.168.0.183}"
USER="${WIN_USER:-white}"
KEY="${WIN_KEY:-$HOME/.ssh/wl_winserver_key}"

if [ $# -eq 0 ]; then
    echo "Использование: $0 <команда для Windows>" >&2
    echo "Переменные: WIN_HOST=$HOST WIN_USER=$USER WIN_KEY=$KEY" >&2
    exit 1
fi

CMD="$*"

# Внутренние кавычки cmd нужно экранировать, иначе cmd /c отрежет команду.
# Команда передаётся целиком одним аргументом ssh, локальная оболочка её не
# разбирает, поэтому экранирование делаем только для внутреннего слоя cmd.
ESCAPED=$(printf '%s' "$CMD" | sed 's/"/\\"/g')

ssh -o BatchMode=yes -o ConnectTimeout=20 \
    -i "$KEY" "$USER@$HOST" \
    "cmd /c \"chcp 65001 > nul && $ESCAPED\"" 2>&1 | tr -d '\r'