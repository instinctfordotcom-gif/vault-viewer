#!/usr/bin/env python3
"""Generate the published page from docs/GAME-BIBLE.md.

The page is never written by hand: run this after editing the bible and the two cannot
disagree. Deliberately a small renderer for the markdown the bible actually uses.
"""
import html
import re
import sys
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
# Paths may be passed in, because this file is also run from the install site, where the bible
# lives at tools/bible/GAME-BIBLE.md and the page is written straight into wars/bible/. Called
# with no arguments it behaves exactly as it did in the Wars repo: docs/ in, docs/ out.
SRC = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "docs" / "GAME-BIBLE.md"
OUT = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else ROOT / "docs" / "bible.html"


def inline(text: str) -> str:
    text = html.escape(text, quote=False)
    # CODE SPANS ARE PROTECTED BEFORE THE EMPHASIS PASSES. A literal ** inside backticks is not a
    # bold delimiter, and the bible is a document about a codebase: it will contain code containing
    # asterisks. A bold match that pairs with one of those swallows the rest of the bullet, which is
    # a paragraph silently lost rather than an error shown. Stash the code spans, format the text,
    # put them back.
    spans: list[str] = []

    def stash(m: "re.Match[str]") -> str:
        spans.append(m.group(1))
        return "\x00%d\x00" % (len(spans) - 1)

    text = re.sub(r"`([^`]+?)`", stash, text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"(?<!\*)\*([^*]+?)\*(?!\*)", r"<em>\1</em>", text)
    text = re.sub(r"\x00(\d+)\x00", lambda m: "<code>" + spans[int(m.group(1))] + "</code>", text)
    return text


def render(md: str) -> str:
    """Markdown the bible actually uses: h1-h6, hr, paragraphs, bold/em/code, fences,
    blockquotes, and lists that nest by indentation.

    Lists are the part that matters: the bible grows sections that are hierarchies (a mode with
    ten provinces, a ladder with five rungs, six institutions), and a renderer that flattens them
    turns a structure into a wall of siblings. Each open list is a frame holding its indent, its
    tag, and the text of the item not yet written out, so a deeper item opens its list INSIDE the
    item above it and a shallower one closes back out in the right order.
    """
    out: list[str] = []
    seen_ids: set[str] = set()
    para: list[str] = []
    frames: list[dict] = []          # {"indent": int, "tag": "ul"|"ol", "text": str|None, "open": bool}
    in_code = False
    in_quote = False

    def write_item(fr: dict) -> None:
        if fr["text"] is not None:
            out.append("<li>" + inline(" ".join(fr["text"].split())) )
            fr["text"] = None
            fr["open"] = True

    def close_item(fr: dict) -> None:
        write_item(fr)
        if fr["open"]:
            out.append("</li>")
            fr["open"] = False

    def close_all_lists() -> None:
        while frames:
            fr = frames.pop()
            close_item(fr)
            out.append("</%s>" % fr["tag"])

    def flush_para() -> None:
        if para:
            out.append("<p>" + inline(" ".join(para)) + "</p>")
            para.clear()

    def flush_quote() -> None:
        nonlocal in_quote
        if in_quote:
            out.append("</blockquote>")
            in_quote = False

    def flush_all() -> None:
        close_all_lists()
        flush_para()
        flush_quote()

    for raw in md.splitlines():
        line = raw.rstrip()
        indent = len(line) - len(line.lstrip(" "))

        if line.startswith("```"):
            flush_all()
            out.append("</code></pre>" if in_code else "<pre><code>")
            in_code = not in_code
            continue
        if in_code:
            out.append(html.escape(line, quote=False))
            continue

        if not line.strip():
            flush_all()
            continue

        m = re.match(r"^(#{1,6})\s+(.*)$", line)
        if m:
            flush_all()
            level = len(m.group(1))
            title = m.group(2)
            # A heading carries an id so a section can be linked to directly. Numbered headings
            # get s13 / s13-1; anything else falls back to a slug of its words.
            # 13.1a keeps its letter: without it 13.1a collides with 13.1 and the anchor lands on
            # the wrong heading (it did, on 489ff45).
            num = re.match(r"^\s*(\d+(?:\.\d+)*)([a-z]?)", title)
            if num:
                hid = "s" + num.group(1).replace(".", "-") + num.group(2)
            else:
                hid = re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")[:40] or "top"
            if hid in seen_ids:
                sys.exit("FAIL: two headings share the id %r - a link to one would land on the other" % hid)
            seen_ids.add(hid)
            out.append('<h%d id="%s">%s</h%d>' % (level, hid, inline(title), level))
            continue

        if line.startswith("---"):
            flush_all()
            out.append("<hr>")
            continue

        if line.lstrip().startswith(">"):
            close_all_lists()
            flush_para()
            if not in_quote:
                out.append("<blockquote>")
                in_quote = True
            out.append("<p>" + inline(line.lstrip()[1:].strip()) + "</p>")
            continue
        flush_quote()

        ul = re.match(r"^(\s*)[-*]\s+(.*)$", line)
        ol = re.match(r"^(\s*)(\d+)\.\s+(.*)$", line)
        if ul or ol:
            flush_para()
            tag = "ul" if ul else "ol"
            item = (ul.group(2) if ul else ol.group(3)).strip()
            while frames and (frames[-1]["indent"] > indent
                              or (frames[-1]["indent"] == indent and frames[-1]["tag"] != tag)):
                fr = frames.pop()
                close_item(fr)
                out.append("</%s>" % fr["tag"])
            if frames and frames[-1]["indent"] == indent:
                close_item(frames[-1])
            if not frames or frames[-1]["indent"] < indent:
                if frames:
                    write_item(frames[-1])      # the nested list opens inside this item
                out.append("<%s>" % tag)
                frames.append({"indent": indent, "tag": tag, "text": None, "open": False})
            frames[-1]["text"] = item
            continue

        if frames:
            if frames[-1]["text"] is not None:
                frames[-1]["text"] += " " + line.strip()
            else:
                flush_all()
                para.append(line.strip())
        else:
            para.append(line.strip())

    flush_all()
    return "\n".join(x for x in out if x != "")


CSS = """
:root { color-scheme: dark; }
body { margin: 0; background: #0b0f14; color: #d9d3c4;
  font: 16px/1.65 -apple-system, "Segoe UI", Roboto, sans-serif; }
main { max-width: 46rem; margin: 0 auto; padding: 3rem 1.25rem 6rem; }
h1 { font-size: 2.4rem; letter-spacing: .04em; color: #e7d3a1; margin: 0 0 1.5rem;
  border-bottom: 1px solid #6b5a2f; padding-bottom: .6rem; }
h2 { font-size: 1.5rem; color: #e7d3a1; margin: 2.6rem 0 .8rem; letter-spacing: .03em; }
h3 { font-size: 1.15rem; color: #d3c39a; margin: 1.8rem 0 .5rem; }
h4 { font-size: 1rem; color: #c9b98f; margin: 1.2rem 0 .4rem; }
p, li { color: #cfc9bb; }
strong { color: #f0e6cc; }
code { background: #161c24; border: 1px solid #232c38; border-radius: 3px;
  padding: .08em .35em; font-size: .92em; color: #cbb98a; }
pre { background: #10161d; border: 1px solid #232c38; border-radius: 4px;
  padding: .9rem; overflow-x: auto; }
pre code { border: 0; background: none; padding: 0; }
hr { border: 0; border-top: 1px solid #2a2118; margin: 2.2rem 0; }
ul, ol { padding-left: 1.3rem; }
li { margin: .35rem 0; }
a { color: #e7d3a1; }
.src { font-size: .82rem; color: #8b8577; border-top: 1px solid #2a2118; margin-top: 3rem; padding-top: .8rem; }
"""


def source_note() -> str:
    """The commit the markdown came from, shown ON THE PAGE.

    The bible lives in the game repo and this site regenerates from a copy, so the copy can lag
    without anything looking wrong - it did, by eight sections, and the page read as complete the
    whole time. A reader who can see the commit can see the drift.
    """
    side = SRC.parent / "SOURCE.txt"
    if not side.exists():
        sys.exit("FAIL: no SOURCE.txt beside the markdown - the page cannot say which commit it is from")
    lines = [x.strip() for x in side.read_text(encoding="utf-8").splitlines() if x.strip()]
    if not lines:
        sys.exit("FAIL: SOURCE.txt is empty - the page cannot say which commit it is from")
    commit = lines[0]
    when = lines[1] if len(lines) > 1 else ""
    # WHO OWNS THE COPY. The markdown normally lives in the game repo and this site renders a copy.
    # When the site's own copy is the one being published (an edit made here that the game repo does
    # not have yet), saying "the game's own notes at commit X" would be false, so the file can say so.
    repo = ""
    digest = ""
    for extra in lines[2:]:
        if extra.startswith("repo="):
            repo = extra[5:].strip()
        elif extra.startswith("sha256="):
            digest = extra[7:].strip()
    if repo == "site":
        note = '<p class="src">Generated from this site\'s copy of the notes at commit <code>%s</code>' % html.escape(commit)
    else:
        note = '<p class="src">Generated from the game\'s own notes at commit <code>%s</code>' % html.escape(commit)
    if digest:
        note += " (markdown sha256 <code>%s</code>&hellip;)" % html.escape(digest)
    if when:
        note += ", %s" % html.escape(when)
    note += ". This page is rebuilt from that file on every publish; if the game has moved on, this is behind it.</p>"
    return note


def main() -> None:
    md = SRC.read_text(encoding="utf-8")
    body = render(md)
    note = source_note()
    OUT.write_text(
        "<!doctype html>\n<html lang=\"en\">\n<head>\n<meta charset=\"utf-8\">\n"
        "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n"
        "<title>WARS — the game bible</title>\n<style>" + CSS + "</style>\n</head>\n"
        "<body><main>\n" + body + "\n" + note + "\n</main></body>\n</html>\n",
        encoding="utf-8",
    )
    print(f"wrote {OUT} from {SRC}")


if __name__ == "__main__":
    main()
