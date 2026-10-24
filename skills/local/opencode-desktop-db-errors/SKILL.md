---
name: opencode-desktop-db-errors
description: >-
  Diagnose opencode desktop/TUI errors that are really a broken SQLite schema or migration. Use when opencode shows a generic UI error such as "select agent and model", when logs show "no such column", when a project won't open, or when an opencode update broke the local database. Covers reading the log, extracting code from app.asar, and comparing expected schema against the live database. Triggers: no such column, opencode database error, select agent and model, opencode won't open project, app.asar, sqlite schema mismatch, opencode migration failed.
metadata:
  triggers:
    - no such column
    - ошибка базы opencode
    - Выберите агента и модель
    - проект не открывается
    - opencode не запускается
    - app.asar
    - миграция opencode
    - opencode database error
    - opencode won't open project
---

# Ошибки opencode: за интерфейсом — битая миграция

Разобрано 12.10.2026 на этой машине: opencode desktop перестал открывать
проект, интерфейс показывал «Выберите агента и модель». Настоящая причина
оказалась не в моделях.

## Главное правило

**Сообщение в интерфейсе и причина в логах — разные вещи.** «Выберите
агента и модель» — это generic-реакция приложения на то, что бэкенд проекта
не поднялся. Не начинать с выбора модели: идти в лог.

```bash
grep -aiE "error|fail|exception" ~/.local/share/opencode/log/opencode.log | tail -30
```

Лог большой, ошибок много. Смотреть надо на **уникальность**, а не на
хвост:

```bash
grep -aoP "no such column: \w+" opencode.log | sort | uniq -c      # каких колонок не хватает
grep -aoP "at \w+\.\w+" opencode.log | sort | uniq -c | head        # где именно падает
```

Одна и та же ошибка 340 раз — это **одна** ошибка, а не 340 разных.

## Как подняться от симптома к причине

Трейс в логе указывает на **исходник в сборке**:

```
at Project.migrateProjectId (file:///opt/OpenCode/resources/app.asar/out/main/chunks/node-BMrDtCPn.js:670827:14)
at InstanceStore.boot
at Server.listen
```

Читаемо это или нет — неважно. Читается всё, просто `app.asar` это файл, а
не каталог. Нужен сам код функции:

```bash
python3 - <<'PY'
p="/opt/OpenCode/resources/app.asar"
data=open(p,'rb').read()
i=data.find(b"migrateProjectId")
print(data[max(0,i-1500):i+2500].decode('utf-8','replace'))
PY
```

`app.asar` — обычный файл с заголовком и данными, `grep -a` по нему работает,
`npx asar` не нужен. Внутри лежит читаемый JS после минификации.

## Сверка кода со схемой

Дальше всё тривиально. Код делает:

```js
d5.update(WorkspaceTable).set({ project_id: newID }).where(eq(WorkspaceTable.project_id, oldID))
```

Смотрим настоящую схему:

```bash
sqlite3 "file:$DB?mode=ro" ".schema workspace"
```

Колонки `project_id` там нет. **Код ссылается на колонку, которую его же
схема никогда не создавала** — это баг приложения, а не повреждение базы
у пользователя.

Полезно также проверить, где эта колонка вообще есть — так видно, что
мигратор забыл про одну таблицу из нескольких:

```bash
sqlite3 "file:$DB?mode=ro" "SELECT name FROM sqlite_master WHERE type='table';" | while read t; do
  sqlite3 "file:$DB?mode=ro" "PRAGMA table_info('$t');" | cut -d'|' -f2 | grep -q project_id && echo "$t: есть"
done
```

## Что вызывало миграцию именно у одного проекта

Миграция срабатывает не всегда, а только когда у проекта сменился
идентификатор. Проверить дубликаты:

```bash
sqlite3 "file:$DB?mode=ro" "SELECT worktree, COUNT(*) c, GROUP_CONCAT(id) FROM project GROUP BY worktree HAVING c>1;"
```

Два ID на один каталог означают: идентификатор выводится из git, и **что-то
поменяло git-конфигурацию**. Здесь это был перенос `origin` на другой
сервер — ID поехали, `previous` задан, сломанная миграция сработала.

**Вывод для диагностики:** если opencode сломался в день, когда что-то
меняли в git-ремоутах или переносили репозитории, — смотреть сюда.

## Правка и её проверка

Правка аддитивная, данные не трогает:

```bash
sqlite3 "$DB" <<'SQL'
PRAGMA busy_timeout = 15000;
ALTER TABLE workspace ADD COLUMN project_id text;
SQL
```

`busy_timeout` обязателен: база в режиме `wal`, её держит работающий сервер.

**Проверять на копии схемы, а не на живой базе:**

```bash
sqlite3 "file:$DB?mode=ro" ".schema workspace" > /tmp/s.sql
sqlite3 /tmp/t.db < /tmp/s.sql
sqlite3 /tmp/t.db "PRAGMA table_info(workspace);"        # колонок до
sqlite3 /tmp/t.db "ALTER TABLE workspace ADD COLUMN project_id text;"
sqlite3 /tmp/t.db "PRAGMA table_info(workspace);"        # колонок после
```

**Проверять сами запросы в откатываемой транзакции** — это доказывает, что
именно те операции, которые падали, теперь проходят:

```bash
sqlite3 "$DB" <<'SQL'
PRAGMA busy_timeout = 15000;
BEGIN IMMEDIATE;
UPDATE workspace SET project_id = 'новый' WHERE project_id = 'старый';
UPDATE session   SET project_id = 'новый' WHERE project_id = 'старый';
ROLLBACK;
SQL
```

## Порядок и предосторожности

1. **Бэкап через SQLite backup API**, он безопасен при открытой базе и даёт
   согласованный снимок:

   ```bash
   sqlite3 "file:$DB?mode=ro" ".backup '/var/storage/backups/opencode/opencode.db.$(date +%Y%m%d-%H%M%S)'"
   ```

   Не `cp` — тот скопирует базу плюс несогласованный WAL.

2. **`PRAGMA quick_check`** на копии, и сверить счётчики: сколько проектов,
   сессий, сообщений было до и после. Пустая проверка «нулевой строк» не
   говорит ничего.

3. Правка. Потом снова `quick_check` и те же счётчики.

4. **Приложение перезапустить.** Оно держит схему в памяти и после ALTER
   само не перечитает.

## Откат

```bash
cp /var/storage/backups/opencode/opencode.db.<метка> ~/.local/share/opencode/opencode.db
rm -f ~/.local/share/opencode/opencode.db-wal ~/.local/share/opencode/opencode.db-shm
```

Удалять `-wal` и `-shm` обязательно: иначе SQLite восстановит из WAL
состояние, противоречащее подменённой базе.

## Оговорка

Это баг конкретной версии приложения. Если обновиться — он может исчезнуть
сам. Правка базы не помешает обновлению, но проверять схему после
обновления всё равно стоит: `PRAGMA table_info(workspace)`.

Факты установлены 12.10.2026 на версии, установленной 11.10. Не переносить
на другую версию без проверки.