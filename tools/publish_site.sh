#!/usr/bin/env bash
# Publish the install site: one run, every generated page.
#
# THE DESIGN BIBLE IS RENDERED HERE, NOT COPIED. /wars/bible/ is generated from
# tools/bible/GAME-BIBLE.md by tools/bible/bible_page.py on every publish, so the page and the
# markdown cannot disagree and the page cannot quietly stop updating.
#
# tools/bible/GAME-BIBLE.md AND tools/bible/bible_page.py ARE BUILD INPUTS. The Wars repo is the
# only place the markdown is ever edited; the copies here are overwritten on every publish. If you
# edit the copy in this repo, the next publish silently reverts it - do not spend an afternoon on it.
#
# DESCRIPTIVE COPY DOES NOT CARRY A COUNT. Only a measurement does, and a measurement names what it
# measured and when. A count in prose goes stale the moment the data changes and reads as a fact about
# the game - "175 countries" was true of the world file and false of the 1936 game. The facts line is
# the exception because it is measured at publish: bytes and hash of the file actually served.
#
# A FAILED RENDER IS A FAILED PUBLISH. A bible that quietly stops updating is worse than one that
# is visibly broken, because the only reason to trust it is that it is always current.
#
#   tools/publish_site.sh            render, write, commit, push
#   tools/publish_site.sh --no-push  render and write only
set -euo pipefail
cd "$(dirname "$0")/.."

PUSH=1
[ "${1:-}" = "--no-push" ] && PUSH=0

BIBLE_MD="${BIBLE_MD:-tools/bible/GAME-BIBLE.md}"
BIBLE_GEN="${BIBLE_GEN:-tools/bible/bible_page.py}"
OUT="wars/bible/index.html"
MIN_BYTES="${MIN_BYTES:-2000}"

[ -s "$BIBLE_MD" ] || { echo "FAIL: no design bible markdown at $BIBLE_MD" >&2
	echo "      The Wars repo owns it; nothing is published from this repo without it." >&2; exit 1; }
[ -s "$BIBLE_GEN" ] || { echo "FAIL: no bible generator at $BIBLE_GEN" >&2
	echo "      Nothing is published from this repo without it." >&2; exit 1; }

TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
# The generator takes the source and the output path as arguments and writes the file itself.
if ! python3 "$BIBLE_GEN" "$BIBLE_MD" "$TMP"; then
	echo "FAIL: the bible generator exited non-zero - refusing to publish" >&2
	exit 1
fi
# A TABLE RENDERS AS MUSH: the renderer has no table support, and paragraphs of pipes is worse
# than no page. Refuse and say so, so the section gets rewritten as a list instead.
if grep -qE '^[[:space:]]*\|.*\|[[:space:]]*$' "$BIBLE_MD"; then
	echo "FAIL: the markdown contains a table - this renderer has none, and a table would reach the reader as paragraphs" >&2
	grep -nE '^[[:space:]]*\|.*\|[[:space:]]*$' "$BIBLE_MD" | head -3 >&2
	exit 1
fi

# MARKDOWN GATES for the three defects that reached the page tonight. Two gates on the same class
# of defect is cheap: the Wars lane now gates its hand-over too, and the ones that got through were
# each found by a person reading the page.
python3 - "$BIBLE_MD" <<'MDGATE'
import re, sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()

def bold_open(text):
    """Count ** outside inline code spans; odd means a bold run is still open."""
    return re.sub(r"`[^`]*`", "", text).count("**") % 2 == 1

# Blocks: a plain paragraph, or a list item together with its indented continuation lines.
# A bold run may legitimately open in a list item and close on its continuation lines; what it may
# not do is open in a plain paragraph and run into a list marker, which is the defect that reached
# the page at 675b231.
blocks = []
cur = None
def close():
    global cur
    if cur:
        blocks.append(cur)
        cur = None

for i, line in enumerate(lines, 1):
    st = line.strip()
    if not st or st.startswith(("#", "```", ">", "---")):
        close(); continue
    m = re.match(r"^(\s*)([-*]|\d+\.)\s+(.*)$", line)
    if m:
        indent = len(m.group(1))
        if cur and cur["kind"] == "item" and indent > cur["indent"]:
            cur["text"].append(m.group(3)); continue
        close()
        cur = {"kind": "item", "start": i, "indent": indent, "text": [m.group(3)]}
        continue
    if cur is None:
        cur = {"kind": "para", "start": i, "indent": 0, "text": [line]}
    else:
        cur["text"].append(line)
close()

fails = []
for k, b in enumerate(blocks):
    if not bold_open(" ".join(b["text"])):
        continue
    nxt = blocks[k + 1] if k + 1 < len(blocks) else None
    if b["kind"] == "para" and nxt and nxt["kind"] == "item" and nxt["indent"] == 0:
        fails.append((b["start"], "a list marker inside an open bold run - the bold would bleed across the list", b["text"][0]))
    else:
        fails.append((b["start"], "bold opened here is never closed in the same block", b["text"][0]))

if fails:
    for n, why, text in fails[:5]:
        print("FAIL line %d: %s" % (n, why), file=sys.stderr)
        print("    %s" % text.strip()[:120], file=sys.stderr)
    sys.exit(1)
MDGATE
if [ $? -ne 0 ]; then
	echo "FAIL: the markdown has unbalanced bold or a list marker inside an open bold run - refusing to publish" >&2
	exit 1
fi

# SECTION ORDER: numbered headings must ascend within their level. 2.10 landed between 2.8 and 2.9 in
# cd0ec88 - it rendered perfectly and read wrong, and only a person noticed. A capstone section filed
# among the systems is a reading fault, so this refuses rather than warns.
python3 - "$BIBLE_MD" <<'ORDER'
import re, sys
lines = open(sys.argv[1], encoding="utf-8").read().splitlines()
seen = {}
bad = []
for i, line in enumerate(lines, 1):
    m = re.match(r"^(#{2,3})\s+(\d+(?:\.\d+)*)([a-z]?)\b", line)
    if not m:
        continue
    level = len(m.group(1))
    key = tuple(int(x) for x in m.group(2).split(".")) + (m.group(3),)
    prev = seen.get(level)
    if prev and key < prev[1]:
        bad.append((i, "%s comes after %s" % (m.group(2) + m.group(3), prev[2])))
    seen[level] = (i, key, m.group(2) + m.group(3))
if bad:
    for n, why in bad[:5]:
        print("FAIL line %d: heading order - %s" % (n, why), file=sys.stderr)
    sys.exit(1)
ORDER
if [ $? -ne 0 ]; then
	echo "FAIL: numbered headings are out of order - refusing to publish a page whose sections read wrong" >&2
	exit 1
fi

# SAY WHAT THE STRUCTURE IS, so a flattened list is visible in the log rather than only on the page.
python3 - "$BIBLE_MD" <<'STRUCT'
import re, sys
md = open(sys.argv[1], encoding="utf-8").read().splitlines()
sections = [l.lstrip("#").strip() for l in md if re.match(r"^##\s", l)]
depth = {}
for l in md:
    m = re.match(r"^(\s*)[-*]\s+", l)
    if m:
        d = len(m.group(1)) // 2 + 1
        depth[d] = depth.get(d, 0) + 1
print("bible: %d sections, list items by depth %s" % (len(sections), dict(sorted(depth.items()))))
maxd = max(depth) if depth else 1
if maxd > 4:
    print("bible: WARNING deepest list is %d levels - check the page, deep nesting may not read" % maxd)
STRUCT

BYTES=$(wc -c < "$TMP")
grep -qi '<html' "$TMP" || { echo "FAIL: the render has no <html> - it is not a page" >&2; exit 1; }
if [ "$BYTES" -lt "$MIN_BYTES" ]; then
	echo "FAIL: the render is $BYTES bytes, under the $MIN_BYTES floor - a fragment is not a page" >&2
	exit 1
fi
# A LITERAL ** IN THE OUTPUT IS A LOST PARAGRAPH. The byte floor cleared two bad renders tonight;
# this check would have caught both. Asterisks inside a code span are legitimate (the bible is a
# document about a codebase), so they are stripped before the test rather than the test being softened.
if ! python3 - "$TMP" <<'STARS'
import re, sys
page = open(sys.argv[1], encoding="utf-8").read()
text = re.sub(r"<pre>.*?</pre>", "", page, flags=re.S)
text = re.sub(r"<code>.*?</code>", "", text, flags=re.S)
bad = [i for i in range(len(text)) if text.startswith("**", i)]
if bad:
    print("FAIL: %d literal ** outside a code span - emphasis that did not render" % len(bad))
    print("      first at: ...%s..." % re.sub(r"\s+", " ", text[max(0, bad[0] - 90):bad[0] + 90]))
    sys.exit(1)
STARS
then
	echo "FAIL: the render has literal ** outside a code span - refusing to publish" >&2
	exit 1
fi

mkdir -p "$(dirname "$OUT")"
cp "$TMP" "$OUT"
echo "bible: $OUT rendered from $BIBLE_MD ($BYTES bytes)"

# --- the latest-change line ---------------------------------------------------------------
# ONE line, overwritten on every publish, never appended: it says what he will notice when he
# opens the build, in his terms, not a commit message. The 188 entries below it are the old 1.13
# changelog and are not to be added to. The text lives in tools/wars-latest.txt so updating it is
# a one-line edit, and a publish with no line refuses rather than shipping the previous build's.
LATEST_FILE="${LATEST_FILE:-tools/wars-latest.txt}"
[ -s "$LATEST_FILE" ] || { echo "FAIL: no latest-change line at $LATEST_FILE - refusing to publish" >&2; exit 1; }
LATEST="$(head -1 "$LATEST_FILE")"
[ -n "$LATEST" ] || { echo "FAIL: $LATEST_FILE is empty - refusing to publish" >&2; exit 1; }
if ! python3 - wars/index.html "$LATEST" <<'LATESTLINE'
import re, sys, html
path, text = sys.argv[1], sys.argv[2]
src = open(path, encoding="utf-8").read()
new, n = re.subn(r'(<p class="latest" id="latest-change">).*?(</p>)',
                 lambda m: m.group(1) + html.escape(text, quote=False) + m.group(2),
                 src, count=1, flags=re.S)
if n != 1:
    sys.exit("FAIL: wars/index.html has no latest-change line to fill")
open(path, "w", encoding="utf-8").write(new)
print("latest change:", text)
LATESTLINE
then
	echo "FAIL: could not write the latest-change line - refusing to publish" >&2
	exit 1
fi

if [ "$PUSH" = "0" ]; then echo "== rendered only (--no-push)"; exit 0; fi
# wars/index.html is staged too: the bible is linked from the Wars page, and the two are published
# by this one run so the link and the page it points at can never be out of step.
git add -A tools/bible "$OUT" wars/index.html index.html "$LATEST_FILE"
git -c user.email=agent@instinct.local -c user.name="kin engine lane" commit -q -m "site: design bible at /wars/bible/ rendered from $BIBLE_MD ($BYTES bytes)" || true
GIT_SSH_COMMAND="ssh -i /tmp/keys/vv_deploy -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new" \
	git push git@github.com:instinctfordotcom-gif/vault-viewer.git HEAD:main 2>&1 | tail -2
echo "== published"
