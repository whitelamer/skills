#!/usr/bin/env bash
# mirror.sh — обновление зеркала github.com/TerminalSkills/skills
#
#   ./mirror.sh                     забрать свежий main
#   ./mirror.sh <url|путь>          забрать из другого источника
#   ./mirror.sh --dry-run           только показать, что изменится
#
# Зеркало кладётся в skills/terminal-skills/ целиком (все скилы upstream),
# коммит-источник пишется в .mirror.json. Каталог CATALOG.tsv пересобирается.
# После обновления проверить: git diff --stat, ./sync.sh check <проект>

set -euo pipefail

LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIRROR="$LIB/skills/terminal-skills"
PY="${PYTHON:-python3}"

DRY=""
ARGS=()
for a in "$@"; do
  case "$a" in
    --dry-run) DRY=1 ;;
    *) ARGS+=("$a") ;;
  esac
done
SRC="${ARGS[0]:-https://github.com/TerminalSkills/skills.git}"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "источник: $SRC"
git clone --depth 1 -q "$SRC" "$TMP/up" || { echo "ошибка: не удалось склонировать $SRC" >&2; exit 1; }
[ -d "$TMP/up/skills" ] || { echo "ошибка: в источнике нет каталога skills/" >&2; exit 1; }

COMMIT="$(git -C "$TMP/up" rev-parse HEAD)"
CDATE="$(git -C "$TMP/up" log -1 --format=%cs)"
NEW_COUNT="$(find "$TMP/up/skills" -maxdepth 1 -mindepth 1 -type d | wc -l)"
echo "коммит:   ${COMMIT:0:10} ($CDATE), скилов: $NEW_COUNT"

OLD_LIST="$TMP/old.txt"; NEW_LIST="$TMP/new.txt"
[ -d "$MIRROR" ] && find "$MIRROR" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' | LC_ALL=C sort > "$OLD_LIST" || : > "$OLD_LIST"
find "$TMP/up/skills" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' | LC_ALL=C sort > "$NEW_LIST"

ADDED="$(comm -13 "$OLD_LIST" "$NEW_LIST" | wc -l)"
REMOVED="$(comm -23 "$OLD_LIST" "$NEW_LIST" | wc -l)"
echo "новых: $ADDED, исчезло из upstream: $REMOVED"
[ "$ADDED" -gt 0 ] && comm -13 "$OLD_LIST" "$NEW_LIST" | head -20 | sed 's/^/  + /'
[ "$REMOVED" -gt 0 ] && comm -23 "$OLD_LIST" "$NEW_LIST" | head -20 | sed 's/^/  - /'

if [ -n "$DRY" ]; then
  echo "(dry-run: файлы не изменены)"
  exit 0
fi

rm -rf "$MIRROR"
mkdir -p "$MIRROR"
cp -a "$TMP/up/skills/." "$MIRROR/"
[ -f "$TMP/up/LICENSE" ] && cp -a "$TMP/up/LICENSE" "$MIRROR/LICENSE"
[ -f "$TMP/up/README.md" ] && cp -a "$TMP/up/README.md" "$MIRROR/README.upstream.md"

"$PY" - "$MIRROR" "$SRC" "$COMMIT" "$CDATE" "$NEW_COUNT" <<'PY'
import json, sys
mirror, src, commit, cdate, count = sys.argv[1:6]
data = {"upstream": src, "commit": commit, "commitDate": cdate,
        "skills": int(count), "note": "зеркало без правок; обновляется ./mirror.sh"}
open(mirror + "/.mirror.json", "w", encoding="utf-8").write(
    json.dumps(data, ensure_ascii=False, indent=2) + "\n")
PY

"$PY" "$LIB/tools/catalog.py" >/dev/null
echo
echo "зеркало обновлено; каталог пересобран: CATALOG.tsv"
echo "дальше: git -C \"$LIB\" status --short | head; ./sync.sh check <проект>"
