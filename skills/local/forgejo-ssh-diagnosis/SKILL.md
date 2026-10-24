---
name: forgejo-ssh-diagnosis
description: >-
  Diagnose Forgejo or Gitea git-over-SSH failures — the case where ssh logs you into a shell instead of running git-upload-pack, and the forgejo doctor authorized-keys fix. Use when git push/pull over SSH fails, when SSH gives a Forgejo banner instead of accepting a repo, or when "the key is registered but access is denied". Triggers: Forgejo SSH, git-upload-pack, authorized_keys, forgejo doctor, ssh shell instead of git, баннер Forgejo вместо git.
metadata:
  triggers:
    - Forgejo SSH не работает
    - git push не работает
    - git-upload-pack
    - authorized_keys
    - forgejo doctor
    - ssh заходит в shell вместо git
    - ключ зарегистрирован но доступа нет
    - Forgejo banner
    - Gitea SSH
---

# Forgejo: диагностика git по SSH

Проверено 11.10.2026 на win183 (Forgejo 1.21 в Docker). Ключевая ловушка
разобрана и починена, порядок шагов рабочий.

## Симптом, который всё объясняет

**`ssh -T` заходит в обычный shell, а git ругается на баннер.**

```
$ ssh -T git@forgejo
Hi there, ...  ← это баннер Forgejo, а не ошибка
$ git push
remote: Hi there, ...
fatal: Could not read from remote repository.
```

Причина: в `authorized_keys` ключ прописан **без принудительной команды**.
SSH видит в `authorized_keys` знакомый ключ и решает, что это интерактивный
доступ, выплёвывает баннер и отдаёт shell. `git-upload-pack` не запускается,
git видит вместо ответа мусор.

## Починка одной командой

```bash
docker exec forgejo forgejo doctor check --run authorized-keys --fix
```

Имя контейнера может отличаться — сначала `docker ps`.

Команда переписывает `authorized_keys`, добавляя каждому ключу
принудительную команду:

```
command="/usr/local/bin/forgejo --config=/data/gitea/conf/app.ini serv key-6" ssh-ed25519 AAAA... user@host
```

`key-N` — номер записи в базе Forgejo. **Правь руками не надо**: при
добавлении ключа через веб-интерфейс Forgejo делает это сам, а вот после
ручного дописывания в файл — нет. Отсюда и поломка.

Бэкап `authorized_keys` Forgejo делает сам: `/data/git/.ssh/authorized_keys.bak.*`.

**Если после этого ssh снова «заходит» вместо git — повторить команду.**
Иногда нужно дважды, правка перетирается.

## Порядок проверки — по одному шагу за раз

Не перескакивать и не строить версий на основе одной команды. Каждый шаг —
отдельный вывод.

1. **Есть ли ключ в агенте:**

   ```bash
   ssh-add -l
   ```

   Частая причина: доступ есть через агент, а не через файл, и человек
   ищет проблему в самом Forgejo. Пустой вывод — уже ответ.

2. **Какие ключи предъявляются:**

   ```bash
   ssh -v -T -p 2222 git@localhost 2>&1 | grep "Will attempt key"
   ```

3. **Работает ли конкретный ключ:**

   ```bash
   ssh -T -p 2222 -i ~/.ssh/<ключ> -o IdentitiesOnly=yes git@localhost
   ```

4. **Зарегистрирован ли он в Forgejo:**

   ```bash
   ~/Sources/forgejo.py key
   ```

   Восстанавливает доступ одной командой, если ключ потерян.

5. **Влияет ли `~/.ssh/config`:**

   ```bash
   ssh -F <конфиг-без-правок> -T git@localhost
   ```

## Расшифровка `ssh -v`

Читать до вывода, а не по диагонали:

- какой ключ **предъявлен** — `Offering public key: ...`
- какой **отклонён** и почему — `send_pubkey_test` / `Trying private key`
- что **предложено дальше** — если ни один ключ не подошёл, сервер не
  предлагает ничего, и это другой класс проблемы

## Чего не утверждать без проверки

- **«Forgejo переустановлен»** — не утверждать, пока это не подтверждено
  выводом `key`-команды или API списка ключей.
- **«Ключ удалён»** — то же самое. Проверяется, а не додумывается.
- **«SSH настроен неправильно»** — сначала `ssh -v`, потом вывод.

Причина не установлена — так и сказать: что проверено, что осталось.

## Описание репозитория

Проставлять **сразу при создании**, 1–2 строки, чтобы в списке было понятно,
что это за проект. Заполнять, только если задача ясна и владелец её назвал.
**Не додумывать по имени каталога** — это то же самое, что справочные данные
по памяти. Непонятно — спросить или оставить пустым.

После PATCH перечитать репозиторий и убедиться, что описание на месте:
**Forgejo молча теряет поля, если их передавать через `curl -F`.** Работает
только JSON-тело.

## Скрипты

| Файл | Что делает |
|---|---|
| `~/Sources/forgejo.py` | `key` — восстановить доступ; `repo`, `task`, `note`, `time`, `untime`, `log` |
| `~/Sources/workspace/sync-forgejo.sh` | Массовое обновление репозиториев: отчёт, `--pull`, `--push`, `--fix-remote` |
| `~/Sources/workspace/retarget-forgejo.sh` | Смена хоста в origin; `github`, `master`, `oldhost` не трогает |

Автокоммит `sync-forgejo.sh` не делает — это осознанно.