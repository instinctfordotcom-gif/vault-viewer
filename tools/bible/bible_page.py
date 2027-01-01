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
    out, in_ul, in_ol, in_code = [], False, False, False
    # A paragraph is collected before it is rendered. The bible wraps its bold across line breaks
    # ("**Read this before changing anything. ... contradicts an entry here**"), and a renderer that
    # works one line at a time leaves those asterisks on the page: measured 20 of them in the first
    # real render. Joining the paragraph first is also what markdown means by a paragraph.
    para: list[str] = []
    li_buf: list[str] = []

    def flush_li() -> None:
        if li_buf:
            out.append("<li>" + inline(" ".join(li_buf)) + "</li>")
            li_buf.clear()

    def flush_para() -> None:
        if para:
            out.append("<p>" + inline(" ".join(para)) + "</p>")
            para.clear()

    for raw in md.splitlines():
        line = raw.rstrip()
        if line.startswith("```"):
            out.append("</code></pre>" if in_code else "<pre><code>")
            in_code = not in_code
            continue
        if in_code:
            out.append(html.escape(line, quote=False))
            continue
        if not line.strip():
            flush_para()
            flush_li()
            if in_ul:
                out.append("</ul>")
                in_ul = False
            if in_ol:
                out.append("</ol>")
                in_ol = False
            continue
        m = re.match(r"^(#{1,4})\s+(.*)$", line)
        if m:
            flush_li()
            flush_para()
            if in_ul:
                out.append("</ul>")
                in_ul = False
            if in_ol:
                out.append("</ol>")
                in_ol = False
            level = len(m.group(1))
            out.append(f"<h{level}>{inline(m.group(2))}</h{level}>")
            continue
        if line.startswith("---"):
            flush_para()
            out.append("<hr>")
            continue
        if re.match(r"^\s*[-*]\s+", line):
            flush_li()
            flush_para()
            if not in_ul:
                out.append("<ul>")
                in_ul = True
            li_buf.append(re.sub(r"^\s*[-*]\s+", "", line).strip())
            continue
        m = re.match(r"^\s*(\d+)\.\s+(.*)$", line)
        if m:
            flush_li()
            flush_para()
            if not in_ol:
                out.append("<ol>")
                in_ol = True
            li_buf.append(m.group(2).strip())
            continue
        if in_ul or in_ol:
            li_buf.append(line.strip())
            continue
        para.append(line.strip())
    flush_li()
    flush_para()
    if in_ul:
        out.append("</ul>")
    if in_ol:
        out.append("</ol>")
    return "\n".join(out)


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
"""


def main() -> None:
    md = SRC.read_text(encoding="utf-8")
    body = render(md)
    OUT.write_text(
        "<!doctype html>\n<html lang=\"en\">\n<head>\n<meta charset=\"utf-8\">\n"
        "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">\n"
        "<title>WARS — the game bible</title>\n<style>" + CSS + "</style>\n</head>\n"
        "<body><main>\n" + body + "\n</main></body>\n</html>\n",
        encoding="utf-8",
    )
    print(f"wrote {OUT} from {SRC}")


if __name__ == "__main__":
    main()
