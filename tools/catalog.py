#!/usr/bin/env python3
"""Сборка CATALOG.tsv — плоский список всех скилов библиотеки для поиска.

Колонки: имя, источник (curated|terminal-skills), версия, оценка, описание.
Описание обрезается до одной строки, 180 символов — каталог читается grep'ом,
а не грузится в контекст.
"""
import json
import os
import sys

LIB = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCES = [("curated", os.path.join(LIB, "skills", "curated")),
           ("local", os.path.join(LIB, "skills", "local")),
           ("terminal-skills", os.path.join(LIB, "skills", "terminal-skills"))]


def front(path):
    """Достаёт name/description из YAML-заголовка без PyYAML (он не всегда есть)."""
    try:
        txt = open(path, encoding="utf-8").read()
    except OSError:
        return None
    if not txt.startswith("---"):
        return None
    head = txt.split("---", 2)[1]
    out, key, buf = {}, None, []
    for line in head.splitlines():
        if key and (line.startswith("  ") or line.startswith("\t") or not line.strip()):
            buf.append(line.strip())
            continue
        if key:
            out[key] = " ".join(x for x in buf if x)
            key, buf = None, []
        if ":" in line and not line.startswith(" "):
            k, v = line.split(":", 1)
            k, v = k.strip(), v.strip()
            if v in (">", "|", ">-", "|-"):
                key = k
            elif v:
                out[k] = v.strip('"').strip("'")
    if key:
        out[key] = " ".join(x for x in buf if x)
    return out


def main():
    rows = []
    for label, root in SOURCES:
        if not os.path.isdir(root):
            continue
        for name in sorted(os.listdir(root)):
            d = os.path.join(root, name)
            sk = os.path.join(d, "SKILL.md")
            if not os.path.isfile(sk):
                continue
            meta = front(sk) or {}
            desc = " ".join((meta.get("description") or "").split())
            ver = score = ""
            sc = os.path.join(d, "_scores.json")
            if os.path.isfile(sc):
                try:
                    j = json.load(open(sc, encoding="utf-8"))
                    ver = str(j.get("version") or "")
                    q = (j.get("quality") or {}).get("score")
                    score = "" if q is None else str(q)
                except (ValueError, OSError):
                    pass
            rows.append((name, label, ver, score, desc[:180]))
    rows.sort(key=lambda r: (r[1], r[0]))
    out = ["\t".join(("имя", "источник", "версия", "оценка", "описание"))]
    out += ["\t".join(r) for r in rows]
    sys.stdout.write("\n".join(out) + "\n")


if __name__ == "__main__":
    main()
