---
name: forgejo-wiki-publish
description: Edit and push docs into a Forgejo wiki repo.
---

# Правка вики Forgejo

Вики — отдельный git-репозиторий `<repo>.wiki.git` рядом с основным; страница = markdown-файл в корне (`Home.md`, `Plan.md`, ...).

1. Клонировать один раз: `git clone https://dev.mera-q.ru/Forgejo/<org>/<repo>.wiki.git`.
2. В локальном конфиге репозитория задать креды: `git config credential.helper '!/home/whitelamer/Sources/workspace/meraq-git-credential.sh'`.
3. Править страницы markdown; ссылки между страницами — `[текст](Имя-Страницы)`.
4. Коммит с явными путями и осмысленным сообщением; push в `master`.
5. Проверить: `git log -1 --stat` и открыть страницу на `https://dev.mera-q.ru/Forgejo/<org>/<repo>/wiki`.

Правила:
- секреты, токены и пароли в вики не попадают;
- имена проектов других организаций не упоминать, только свои;
- инструменты разработки в тексте не упоминать.
