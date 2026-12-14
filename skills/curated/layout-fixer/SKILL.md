---
name: layout-fixer
description: Converts wrong-layout English text to Russian Cyrillic.
version: 1.0.0
author: hermes-agent
license: MIT
commands:
  - fix: Convert a message from wrong layout to Russian.
  - detect: Check if text looks like wrong-layout Russian.
metadata:
  hermes:
    tags:
      - keyboard
      - layout
      - russian
      - translit
    related_skills: []
---

# Layout Fixer Skill

## When to Use

Use when a user sends text that looks like gibberish Latin characters but is actually Russian typed with an English QWERTY keyboard layout active.

You fix text that was typed in Russian but with an English keyboard layout active.

## Layout mapping (QWERTY -> ЙЦУКЕН)

q->й, w->ц, e->у, r->к, t->е, y->н, u->г, i->ш, o->щ, p->з, [->х, ]->ъ,
a->ф, s->ы, d->в, f->а, g->п, h->р, j->о, k->л, l->д, ;->ж, '->э,
z->я, x->ч, c->с, v->м, b->и, n->т, m->ь, ,->б, .->ю, /->.

Same mapping applies for uppercase (shift held).

## How to use

1. `fix` — takes a garbled string and returns corrected Russian text.
2. `detect` — returns true/false whether the input looks like wrong-layout Russian.

## Example

Input:  `xnj, e;t vj;yj ,skj gjghj,jdfnm`
Output: `что делать как сделать что-то такое`

## Rules

- Only convert characters that exist in the mapping; leave digits, punctuation not in mapping, and Latin words untouched.
- Preserve case (uppercase stays uppercase).
- Preserve spaces and line breaks.
- If text is already valid Russian, return it unchanged.
- If text is mixed, convert only the segments that look like wrong-layout Russian.