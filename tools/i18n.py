#!/usr/bin/env python3
"""Texts of the game to translate (French is the source language, English the first translation).

  python3 tools/i18n.py extract   writes locale/messages.pot: every French text found
  python3 tools/i18n.py check     lists the texts with no English in locale/en.po (exit 1 if any)
  python3 tools/i18n.py stale     lists English entries whose French text is gone

What counts as a text: in scripts/, the double-quoted strings that a player can see (letters
and a space or an accent or a capital, not a path, an id or a debug print); in data/, the
fields of FIELDS. French text is the key: Godot translates a Label or Button whose text equals
a key on its own, and tr() / Lang.t() does it for the formatted ones.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FIELDS = {"name", "title", "text", "intro", "done", "lines", "desc", "diet", "size", "period", "fossils",
          "giver", "role", "origin", "reputation_levels", "unlock_text", "label", "hint", "description",
          "arbre", "buisson", "fougere", "prele", "cycas", "habitat_text", "short", "objective"}
SKIP_FILES = ("test_bot_",)
STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
SKIP_LINE = re.compile(r'^\s*(#|print\(|push_error|push_warning|printerr|assert\()')
LETTER = re.compile(r"[A-Za-zÀ-ÿœŒ]")


def has_word(s: str) -> bool:
    words = re.sub(r"%[-+ 0#]*\d*(?:\.\d+)?[sdfxX%]", " ", s)
    return len(re.findall(r"[A-Za-zÀ-ÿœŒ]{2,}", words)) > 0


def visible(s: str) -> bool:
    words = re.sub(r"%[-+ 0#]*\d*(?:\.\d+)?[sdfxX%]", " ", s)
    if len(re.findall(r"[A-Za-zÀ-ÿœŒ]{2,}", words)) == 0:
        return False   # only placeholders and signs: "%s x%d", " (%s)"
    if not LETTER.search(s) or s.startswith(("res://", "user://", "--", "%s", "/")) and " " not in s:
        return False
    if re.fullmatch(r"[a-z0-9_:.]+", s):   # ids, keys, actions
        return False
    if re.fullmatch(r"[A-Za-z0-9_]+", s) and not re.search(r"[A-Z]", s[1:] if s else ""):
        return s[:1].isupper() and len(s) > 1   # a single capitalised word: "Pause", "Bois"
    return " " in s or any(ord(c) > 127 for c in s) or s[:1].isupper()


def from_scripts():
    out = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True)):
        if os.path.basename(path).startswith(SKIP_FILES):
            continue
        rel = os.path.relpath(path, ROOT)
        for no, line in enumerate(open(path, encoding="utf-8"), 1):
            if SKIP_LINE.match(line):
                continue
            code = line.split("  #")[0].split("\t#")[0]
            for m in STRING.finditer(code):
                s = m.group(1).encode().decode("unicode_escape").encode("latin-1").decode("utf-8") if "\\" in m.group(1) else m.group(1)
                before = code[:m.start()].rstrip()
                in_t = before.endswith(("Lang.t(", "_label(", ".text =", "text =", "_button(")) and has_word(s)
                if (in_t or visible(s)) and not ("get_node" in code or "has_method" in code or "res://" in s):
                    out.setdefault(s, []).append("%s:%d" % (rel, no))
    return out


def from_data():
    out = {}

    def walk(o, key, rel):
        if isinstance(o, dict):
            for k, v in o.items():
                if not k.startswith("_"):
                    walk(v, k, rel)
        elif isinstance(o, list):
            for v in o:
                walk(v, key, rel)
        elif isinstance(o, str) and key in FIELDS and LETTER.search(o):
            out.setdefault(o, []).append(rel)

    for path in sorted(glob.glob(os.path.join(ROOT, "data", "**", "*.json"), recursive=True)):
        walk(json.load(open(path, encoding="utf-8")), "", os.path.relpath(path, ROOT))
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "species", "*.tres"))):
        rel = os.path.relpath(path, ROOT)
        for line in open(path, encoding="utf-8"):
            m = re.match(r'(size_text|diet_text|fossils|period|description) = "(.*)"$', line.strip())
            if m and LETTER.search(m.group(2)):
                out.setdefault(m.group(2), []).append(rel)
    return out


def po_escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def po_unescape(s):
    return s.replace('\\n', "\n").replace('\\"', '"').replace("\\\\", "\\")


def ignored():
    path = os.path.join(ROOT, "locale", "ignore.txt")
    if not os.path.exists(path):
        return set()
    return {l.rstrip("\n") for l in open(path, encoding="utf-8") if l.strip() and not l.startswith("#")}


def all_texts():
    texts = from_scripts()
    for k, v in from_data().items():
        texts.setdefault(k, []).extend(v)
    for s in ignored():
        texts.pop(s, None)
    extra = os.path.join(ROOT, "locale", "extra.txt")
    if os.path.exists(extra):
        for l in open(extra, encoding="utf-8"):
            if l.strip() and not l.startswith("#"):
                texts.setdefault(l.rstrip("\n"), []).append("locale/extra.txt")
    return texts


def read_po(path):
    entries = {}
    if not os.path.exists(path):
        return entries
    msgid = msgstr = None
    cur = None
    for line in open(path, encoding="utf-8"):
        line = line.rstrip("\n")
        if line.startswith("msgid "):
            if msgid is not None:
                entries[msgid] = msgstr
            msgid, msgstr, cur = po_unescape(line[7:-1]), "", "id"
        elif line.startswith("msgstr "):
            msgstr, cur = po_unescape(line[8:-1]), "str"
        elif line.startswith('"') and cur:
            if cur == "id":
                msgid += po_unescape(line[1:-1])
            else:
                msgstr += po_unescape(line[1:-1])
    if msgid is not None:
        entries[msgid] = msgstr
    entries.pop("", None)
    return entries


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    texts = all_texts()
    if cmd == "extract":
        os.makedirs(os.path.join(ROOT, "locale"), exist_ok=True)
        with open(os.path.join(ROOT, "locale", "messages.pot"), "w", encoding="utf-8") as f:
            f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n')
            for s in sorted(texts):
                f.write("#: %s\nmsgid \"%s\"\nmsgstr \"\"\n\n" % (" ".join(sorted(set(texts[s]))[:4]), po_escape(s)))
        print("%d texts in locale/messages.pot" % len(texts))
    elif cmd == "check":
        en = read_po(os.path.join(ROOT, "locale", "en.po"))
        missing = [s for s in sorted(texts) if not en.get(s)]
        for s in missing:
            print("sans anglais : %r  (%s)" % (s, texts[s][0]))
        print("%d textes, %d sans anglais" % (len(texts), len(missing)))
        sys.exit(1 if missing else 0)
    elif cmd == "stale":
        en = read_po(os.path.join(ROOT, "locale", "en.po"))
        for s in sorted(set(en) - set(texts)):
            print("plus utilisé : %r" % s)


if __name__ == "__main__":
    main()
