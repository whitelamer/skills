#!/usr/bin/env bash
# sync.sh — доставка скилов из библиотеки в проект по манифесту.
#
#   ./sync.sh list                 список проектов и размеры наборов
#   ./sync.sh show <проект>        состав манифеста и что уже стоит в проекте
#   ./sync.sh check <проект>       чего не хватает, что устарело
#   ./sync.sh install <проект>     доставить и обновить (--dry-run — только показать)
#   ./sync.sh remove <проект>      убрать из проекта то, чего нет в манифесте
#   ./sync.sh verify <проект>      сверить содержимое проекта с библиотекой
#
# Манифесты лежат в projects/<проект>.yaml.
# Откуда берётся скил: skills/curated/<имя> (проверенные копии) →
# skills/terminal-skills/<имя> (зеркало TerminalSkills) → skills/local/<имя>
# (локальный снимок того, что было установлено раньше).
#
# Ставится копия в <проект>/.agents/skills/<имя> — путь, который OpenCode
# сканирует. Глобальный набор (~/.agents/skills) не затрагивается.

set -euo pipefail

LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS="$LIB/projects"
CURATED="$LIB/skills/curated"
LOCAL="$LIB/skills/local"
MIRROR="$LIB/skills/terminal-skills"
PY="${PYTHON:-python3}"

usage() {
  sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

die() { echo "ошибка: $*" >&2; exit 1; }

# --- манифест ---------------------------------------------------------------

# Печатает строки "КЛЮЧ<TAB>значение". Путь к манифесту — $1.
mf_dump() {
  "$PY" - "$1" <<'PY'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1], encoding="utf-8")) or {}
print("PATH\t" + str(d.get("path", "")))
print("DIR\t" + str(d.get("skills_dir", "")))
print("STACK\t" + str(d.get("stack", "")))
print("DESC\t" + str(d.get("description", "")))
for s in d.get("skills") or []:
    print("SKILL\t" + str(s))
PY
}

# Заполняет глобальные переменные по манифесту. $1 — имя проекта или путь.
mf_load() {
  local arg="$1" mf
  case "$arg" in
    */*|*.yaml) mf="$arg" ;;
    *) mf="$MANIFESTS/$arg.yaml" ;;
  esac
  [ -f "$mf" ] || die "нет манифеста: $mf (список: ./sync.sh list)"
  MF_FILE="$mf"
  MF_NAME="$(basename "$mf" .yaml)"
  PATH_VAL=""; DIR_VAL=""; STACK_VAL=""; DESC_VAL=""; SKILLS=()
  while IFS=$'\t' read -r key val; do
    case "$key" in
      PATH)   PATH_VAL="$val" ;;
      DIR)    DIR_VAL="$val" ;;
      STACK)  STACK_VAL="$val" ;;
      DESC)   DESC_VAL="$val" ;;
      SKILL)  SKILLS+=("$val") ;;
    esac
  done < <(mf_dump "$mf")

  [ -n "$PATH_VAL" ] || die "в манифесте $mf нет поля path"
  # ~ в путях YAML не раскрывается — делаем сами
  PATH_VAL="${PATH_VAL/#\~/$HOME}"
  if [ -z "$DIR_VAL" ]; then
    DIR_VAL="$PATH_VAL/.agents/skills"        # обычный проект
  else
    DIR_VAL="${DIR_VAL/#\~/$HOME}"            # глобальный набор и подобное
  fi
  LOCK="$PATH_VAL/skills-lock.json"
  [ ${#SKILLS[@]} -gt 0 ] || die "в манифесте $mf пустой список skills"
}

# --- скилы ------------------------------------------------------------------

resolve_skill() {
  if [ -d "$CURATED/$1" ]; then echo "$CURATED/$1"; return 0; fi
  if [ -d "$MIRROR/$1" ]; then echo "$MIRROR/$1"; return 0; fi
  if [ -d "$LOCAL/$1" ]; then echo "$LOCAL/$1"; return 0; fi
  return 1
}

# Хеш каталога: sha256 от списка «путь + содержимое» всех файлов.
dir_hash() {
  local d="$1"
  ( cd "$d" && find . -type f ! -name '_scores.json' -print0 \
      | LC_ALL=C sort -z | xargs -0 -r sha256sum ) | sha256sum | cut -d' ' -f1
}

lock_write() {  # $1 — файл замка, $2 — имя проекта, $3 — файл со списком «имя\tисточник\thash»
  "$PY" - "$1" "$2" "$3" <<'PY'
import sys, json, datetime, os
lock_path, project, listfile = sys.argv[1], sys.argv[2], sys.argv[3]
skills = {}
for line in open(listfile, encoding="utf-8"):
    line = line.rstrip("\n")
    if not line:
        continue
    name, source, h = line.split("\t")
    skills[name] = {"source": source, "sha256": h}
skills = dict(sorted(skills.items()))
# Состав не изменился — файл не трогаем, иначе каждый install пачкает git
# только из-за отметки времени.
if os.path.isfile(lock_path):
    try:
        old = json.load(open(lock_path, encoding="utf-8"))
        if old.get("skills") == skills and old.get("project") == project:
            sys.exit(0)
    except (ValueError, OSError):
        pass
data = {
    "project": project,
    "library": "ssh://git@whitelamer.duckdns.org:2222/whitelamer/skills.git",
    "syncedAt": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
    "skills": skills,
}
with open(lock_path, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
    f.write("\n")
PY
}

# .agents/skills/ — копия библиотеки, в git проекта не нужна (правило 11).
# Дописывается один раз, при установке набора.
ensure_gitignore() {
  local root="$1"
  [ -d "$root/.git" ] || return 0
  local gi="$root/.gitignore"
  if [ -f "$gi" ] && grep -qxF '.agents/skills/' "$gi"; then return 0; fi
  if [ -f "$gi" ]; then
    [ -n "$(tail -c1 "$gi")" ] && echo >> "$gi"      # файл без перевода строки в конце
    printf '\n# скилы OpenCode: копия из библиотеки, ставится ./sync.sh install\n.agents/skills/\n' >> "$gi"
  else
    printf '# скилы OpenCode: копия из библиотеки, ставится ./sync.sh install\n.agents/skills/\n' > "$gi"
  fi
  echo "  .gitignore: добавлено .agents/skills/"
}

lock_names() {  # имена скилов из замка проекта
  [ -f "$LOCK" ] || return 0
  "$PY" -c 'import json,sys; print("\n".join(json.load(open(sys.argv[1]))["skills"]))' "$LOCK"
}

lock_has() {  # $1 — имя
  [ -f "$LOCK" ] || return 1
  "$PY" -c 'import json,sys; sys.exit(0 if sys.argv[2] in json.load(open(sys.argv[1]))["skills"] else 1)' "$LOCK" "$1"
}

status_of() {  # $1 — имя → installed | missing | stale
  local name="$1" src dst
  src="$(resolve_skill "$name")" || { echo "absent"; return; }
  dst="$DIR_VAL/$name"
  if [ ! -d "$dst" ]; then echo "missing"; return; fi
  if [ "$(dir_hash "$src")" = "$(dir_hash "$dst")" ]; then echo "installed"; else echo "stale"; fi
}

# --- команды ----------------------------------------------------------------

cmd_list() {
  printf '%-26s %-5s %-34s %s\n' "проект" "скилы" "стек" "путь"
  local f base n
  for f in "$MANIFESTS"/*.yaml; do
    base="$(basename "$f" .yaml)"
    n="$(mf_dump "$f" | grep -c '^SKILL' || true)"
    local p s
    p="$(mf_dump "$f" | awk -F'\t' '$1=="PATH"{print $2}')"
    s="$(mf_dump "$f" | awk -F'\t' '$1=="STACK"{print $2}')"
    printf '%-26s %-5s %-34s %s\n' "$base" "$n" "${s:0:34}" "${p/#\~/$HOME}"
  done
}

cmd_show() {
  mf_load "$1"
  echo "проект:  $MF_NAME"
  echo "стек:    $STACK_VAL"
  echo "описание: $DESC_VAL"
  echo "цель:    $PATH_VAL"
  echo "скилы:   $DIR_VAL"
  echo
  printf '  %-38s %-10s %s\n' "скил" "в проекте" "источник"
  local s st src
  for s in "${SKILLS[@]}"; do
    st="$(status_of "$s")"
    if src="$(resolve_skill "$s")"; then src="${src#$LIB/skills/}"; else src="НЕТ В БИБЛИОТЕКЕ"; fi
    case "$st" in
      installed) st="есть" ;;
      missing)   st="нет" ;;
      stale)     st="устарел" ;;
      absent)    st="—" ;;
    esac
    printf '  %-38s %-10s %s\n' "$s" "$st" "$src"
  done
}

cmd_check() {
  mf_load "$1"
  local s st missing=() stale=() extra=()
  for s in "${SKILLS[@]}"; do
    st="$(status_of "$s")"
    case "$st" in
      missing) missing+=("$s") ;;
      stale)   stale+=("$s") ;;
      absent)  die "скила нет в библиотеке: $s" ;;
    esac
  done
  if lock_names >/dev/null && [ -f "$LOCK" ]; then
    while IFS= read -r s; do
      [ -n "$s" ] || continue
      if [[ ! " ${SKILLS[*]} " == *" $s "* ]]; then extra+=("$s"); fi
    done < <(lock_names)
  fi
  echo "проект: $MF_NAME → $PATH_VAL"
  echo "  в манифесте: ${#SKILLS[@]}"
  echo "  отсутствует: ${#missing[@]}${missing[*]:+ — ${missing[*]}}"
  echo "  устарело:    ${#stale[@]}${stale[*]:+ — ${stale[*]}}"
  echo "  лишнее (по замку): ${#extra[@]}${extra[*]:+ — ${extra[*]}}"
  if [ ${#missing[@]} -eq 0 ] && [ ${#stale[@]} -eq 0 ]; then
    echo "  состояние: в порядке"; return 0
  fi
  echo "  что сделать: ./sync.sh install $MF_NAME"
  return 1
}

cmd_install() {
  local dry=""
  [ "${2:-}" = "--dry-run" ] && dry=1
  mf_load "$1"
  [ -d "$PATH_VAL" ] || die "нет каталога проекта: $PATH_VAL"
  local s src dst st changed=() same=0 failed=0
  local listfile
  listfile="$(mktemp)"
  for s in "${SKILLS[@]}"; do
    if ! src="$(resolve_skill "$s")"; then
      echo "  ПРОПУСК $s — нет ни в curated, ни в зеркале" >&2
      failed=1; continue
    fi
    dst="$DIR_VAL/$s"
    st="$(status_of "$s")"
    case "$st" in
      installed) same=$((same+1)) ;;
      *)
        changed+=("$s")
        if [ -n "$dry" ]; then
          echo "  [dry-run] $s: $st → скопировать из ${src#$LIB/}"
        else
          rm -rf "$dst"
          mkdir -p "$DIR_VAL"
          cp -a "$src" "$dst"
          rm -f "$dst/_scores.json"   # служебный файл TerminalSkills в проекте не нужен
          echo "  $s: $([ "$st" = missing ] && echo установлен || echo обновлён)"
        fi
        ;;
    esac
    printf '%s\t%s\t%s\n' "$s" "${src#$LIB/skills/}" "$(dir_hash "$src")" >> "$listfile"
  done
  if [ -z "$dry" ]; then
    ensure_gitignore "$PATH_VAL"
    lock_write "$LOCK" "$MF_NAME" "$listfile"
  fi
  rm -f "$listfile"
  echo
  echo "проект $MF_NAME: изменено ${#changed[@]}, без изменений $same, всего ${#SKILLS[@]}"
  local total
  total="$(find "$DIR_VAL" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l)"
  echo "всего в $DIR_VAL: $total скилов (~$((total*100)) токенов метаданных в сессии)"
  [ "$failed" -eq 0 ] || return 1
}

cmd_remove() {
  local dry=""
  [ "${2:-}" = "--dry-run" ] && dry=1
  mf_load "$1"
  [ -f "$LOCK" ] || die "нет замка $LOCK — не знаю, что удалять"
  local s removed=0
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    if [[ " ${SKILLS[*]} " == *" $s "* ]]; then continue; fi
    if [ -d "$DIR_VAL/$s" ]; then
      if [ -n "$dry" ]; then echo "  [dry-run] удалить $s"; else rm -rf "$DIR_VAL/$s"; echo "  удалён $s"; fi
      removed=$((removed+1))
    fi
  done < <(lock_names)
  echo "проект $MF_NAME: удалено $removed"
  if [ -z "$dry" ] && [ "$removed" -gt 0 ]; then
    local listfile; listfile="$(mktemp)"
    for s in "${SKILLS[@]}"; do
      local src; src="$(resolve_skill "$s")" || continue
      printf '%s\t%s\t%s\n' "$s" "${src#$LIB/skills/}" "$(dir_hash "$src")" >> "$listfile"
    done
    lock_write "$LOCK" "$MF_NAME" "$listfile"
    rm -f "$listfile"
  fi
}

cmd_verify() {
  mf_load "$1"
  local s src dst bad=0
  for s in "${SKILLS[@]}"; do
    src="$(resolve_skill "$s")" || { echo "  $s: нет в библиотеке"; bad=1; continue; }
    dst="$DIR_VAL/$s"
    if [ ! -d "$dst" ]; then echo "  $s: отсутствует в проекте"; bad=1; continue; fi
    if [ "$(dir_hash "$src")" = "$(dir_hash "$dst")" ]; then
      echo "  $s: совпадает"
    else
      echo "  $s: РАСХОДИТСЯ с библиотекой"; bad=1
    fi
  done
  [ "$bad" -eq 0 ] && echo "проект $MF_NAME: всё совпадает"
  return "$bad"
}

# --- точка входа ------------------------------------------------------------

[ $# -ge 1 ] || usage 1
case "$1" in
  -h|--help|help) usage 0 ;;
  list)   cmd_list ;;
  show)   [ $# -ge 2 ] || usage 1; cmd_show "$2" ;;
  check)  [ $# -ge 2 ] || usage 1; cmd_check "$2" ;;
  install) [ $# -ge 2 ] || usage 1; cmd_install "$2" "${3:-}" ;;
  remove) [ $# -ge 2 ] || usage 1; cmd_remove "$2" "${3:-}" ;;
  verify) [ $# -ge 2 ] || usage 1; cmd_verify "$2" ;;
  *) usage 1 ;;
esac
