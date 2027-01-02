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
# the game - "175 countries" was true of the world file and false of the 1936 game. Two things are the
# exception, both measured at publish: the facts line (bytes and hash of the file actually served) and
# the map count (read out of the world file inside the APK being published, and dropped if it cannot be).
#
# A FAILED RENDER IS A FAILED PUBLISH. A bible that quietly stops updating is worse than one that
# is visibly broken, because the only reason to trust it is that it is always current.
#
#   tools/publish_site.sh            render, write, commit, push
#   tools/publish_site.sh --no-push  render and write only
#
# Build-side traps that cost a failed run are recorded in tools/BUILD-NOTES.md.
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

# --- the stamp must name a commit whose copy of the markdown is THIS file ---------------------
# The page's provenance line is the only thing that lets a reader see the copy lagging, and it is
# worth nothing if it names a commit that holds different text. 08dc5fc sat there through eight
# sections of edits tonight. So: if the stamped commit is in this repo, its copy of the markdown
# must be byte-identical to the file being rendered. Commit the markdown first, stamp that commit.
SRC_FILE="$(dirname "$BIBLE_MD")/SOURCE.txt"
[ -s "$SRC_FILE" ] || { echo "FAIL: no $SRC_FILE - the page cannot say which commit it is from" >&2; exit 1; }
STAMP="$(head -1 "$SRC_FILE" | tr -d '[:space:]')"
[ -n "$STAMP" ] || { echo "FAIL: $SRC_FILE is empty - the page cannot say which commit it is from" >&2; exit 1; }
# THE TEXT ITSELF IS PINNED. A commit sha in a repo this one cannot read proves nothing about which
# text was rendered, so the stamp also carries the markdown's own sha256 and it has to match.
WANT_SHA="$(sed -n 's/^sha256=//p' "$SRC_FILE" | tr -d '[:space:]')"
MD_SHA="$(sha256sum "$BIBLE_MD" | cut -c1-12)"
if [ -n "$WANT_SHA" ] && [ "$WANT_SHA" != "$MD_SHA" ]; then
	echo "FAIL: $SRC_FILE pins markdown sha256 $WANT_SHA but $BIBLE_MD is $MD_SHA - the stamp describes" >&2
	echo "      different text from the file being rendered. Update the sha line after committing." >&2
	exit 1
fi
OWNER="$(sed -n 's/^repo=//p' "$SRC_FILE" | tr -d '[:space:]')"
if [ "$OWNER" = "site" ]; then
	git cat-file -e "${STAMP}^{commit}" 2>/dev/null || {
		echo "FAIL: $SRC_FILE says this site owns the copy, but $STAMP is not a commit here - stamp the" >&2
		echo "      site commit that carries $BIBLE_MD." >&2; exit 1; }
fi
if git cat-file -e "${STAMP}^{commit}" 2>/dev/null; then
	if git show "$STAMP:$BIBLE_MD" 2>/dev/null | cmp -s - "$BIBLE_MD"; then
		echo "stamp: $STAMP - that commit's copy of $BIBLE_MD is byte-identical to this one"
	else
		echo "FAIL: the page would be stamped $STAMP, but that commit's $BIBLE_MD is not the file being" >&2
		echo "      rendered. Commit the markdown, stamp that commit in $SRC_FILE, then publish." >&2
		exit 1
	fi
else
	echo "stamp: $STAMP - not a commit in this repo (the Wars repo owns the markdown); not checked here"
fi

# The derived markdown sits BESIDE the source, not in /tmp: the generator reads SOURCE.txt from the
# markdown's own directory, and a copy elsewhere loses the stamp the page is supposed to carry.
DERIVED="$(dirname "$BIBLE_MD")/.derived-$$.md"
TMP="$(mktemp)"; trap 'rm -f "$TMP" "$DERIVED"' EXIT
# THE BIBLE'S NUMBERS ARE MEASURED, NOT TYPED. On 1 January the bible said 175 countries, 4,132 provinces
# and versionCode 349 while the page shipped 149, 4,136 and 380 - three wrong numbers in the document that
# is meant to be the truth about the game. tools/bible/derive.py fills every token from the APK being
# published; a token it cannot fill, or a token left unfilled, stops the publish instead of reaching a reader.
if ! python3 tools/bible/derive.py "$BIBLE_MD" "${WARS_APK:-/tmp/wars.apk}" > "$DERIVED"; then
	echo "FAIL: the bible's measured numbers could not be filled from the APK - refusing to publish" >&2
	exit 1
fi
# The generator takes the source and the output path as arguments and writes the file itself.
if ! python3 "$BIBLE_GEN" "$DERIVED" "$TMP"; then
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

# THE FRONT DOOR MUST SHOW FRESHNESS. A replaced asset keeps its version, so "latest 0.0.0.1" reads the same
# whether the build is minutes or days old - the user saw exactly that and could not tell tonight's build from
# an old one. The Wars card therefore carries the asset's own publish time (read from the release, not from this
# machine's clock) and the same one-line change the project page carries, trimmed to fit a card.
python3 - <<'CARD'
import json, subprocess, sys, pathlib
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

page = pathlib.Path("index.html")
html = page.read_text(encoding="utf-8")
lines = [l.strip() for l in pathlib.Path("tools/wars-latest.txt").read_text(encoding="utf-8").splitlines() if l.strip()]
if not lines:
    sys.exit("FAIL: tools/wars-latest.txt is empty - the card cannot say what changed")
line = lines[0]                      # the sentence the Wars page carries
card_line = lines[1] if len(lines) > 1 else None   # optional shorter line for the front-door card

def trim(text, limit=46):
    """A card gets the first whole clause, and no more than two lines of it at phone width.

    At 360px a card is 316 wide, so anything past about 46 characters clamps mid-phrase - which reads
    as a broken sentence rather than a short one. Prefer the first clause, then a word boundary.
    """
    if len(text) <= limit:
        return text
    first = text.split(",")[0].strip()
    if len(first) <= limit:
        return first
    cut = text[:limit]
    cut = cut[:cut.rfind(" ")] if " " in cut else cut
    return cut.rstrip(" ,.;:-")

stamp = ""
try:
    raw = subprocess.run(["curl", "-s", "https://api.github.com/repos/instinctfordotcom-gif/vault-viewer/releases?per_page=100"],
                         capture_output=True, text=True, timeout=30).stdout
    rel = json.loads(raw)
    asset = next(a for r in rel for a in r.get("assets", []) if a["name"] == "wars-0.0.0.1.apk")
    created = asset["created_at"]
    # THE ICON IS TIED TO THE APK IT CAME FROM. If the served asset is not the one the icon was extracted
    # from, the page is showing a picture of a build that no longer exists - which is exactly how the old
    # shield icon survived a rebuild. Refuse instead.
    # VERSIONS ARE READ, NOT TYPED. A "latest 0.1.45" that a person has to remember to change is the same
    # fault as the icon was: it looks right until it is a build behind. Both chips come from the release tags.
    tags = {r["tag_name"]: r["tag_name"].split("-", 1)[1] for r in rel}
    for name, prefix in (("kin-0.1.45", "kin"), ("wars-0.0.0.1", "wars")):
        version = tags.get(name)
        if not version:
            sys.exit("FAIL: the %s release is missing from the API - the card's version chip cannot be read" % name)
        marker = {"kin": "--ac:#f2b45a", "wars": "--ac:#c8503f"}[prefix]
        start = html.index(marker)
        end = html.index("</a>", start)
        seg = html[start:end]
        # The guard is that the chip EXISTS, not that its text changed: when the derived version equals the
        # one already on the page nothing changes, and the first version of this check refused that.
        if '<span class="chip">latest ' not in seg:
            sys.exit("FAIL: the %s card has no version chip to fill - refusing to publish a version a person has to keep in step" % prefix)
        import re as _re2
        seg2 = _re2.sub(r'(<span class="chip">latest )([^<]*)(</span>)', r'\g<1>%s\g<3>' % version, seg, 1)
        html = html[:start] + seg2 + html[end:]

    # Sleeve has no release to read a tag from, so its chip comes from its own page - the page the version
    # is published on. Themes keeps a phase chip that no build feeds; that one is still typed, and it is the
    # only version on the front door a person has to keep in step.
    sleeve_page = pathlib.Path("sleeve/index.html").read_text(encoding="utf-8")
    sleeve_ver = _re2.search(r'latest[^0-9]{0,80}([0-9]+\.[0-9]+\.[0-9]+)', sleeve_page)
    if not sleeve_ver:
        sys.exit("FAIL: sleeve/index.html states no latest version - the Sleeve chip cannot be read")
    start = html.index("--ac:#8f7dff"); end = html.index("</a>", start)
    seg = html[start:end]
    if '<span class="chip">latest ' not in seg:
        sys.exit("FAIL: the Sleeve card has no version chip to fill")
    html = html[:start] + _re2.sub(r'(<span class="chip">latest )([^<]*)(</span>)', r'\g<1>%s\g<3>' % sleeve_ver.group(1), seg, 1) + html[end:]

    fromfile = pathlib.Path("assets/icons/wars.from")
    if not fromfile.exists():
        sys.exit("FAIL: assets/icons/wars.from is missing - run tools/extract_icons.sh <apk> wars so the icon comes from the build")
    recorded = fromfile.read_text(encoding="utf-8").split()
    # Compare against the size the PAGE claims, not the release API: the API lags a fresh upload by
    # minutes and refused a good publish because of it.
    import re as _re
    claimed = _re.search(r"([0-9][0-9,]{5,}) bytes", pathlib.Path("wars/index.html").read_text(encoding="utf-8"))
    if not claimed:
        sys.exit("FAIL: wars/index.html states no byte size - the icon check cannot tell which build the page is claiming")
    page_size = int(claimed.group(1).replace(",", ""))
    if int(recorded[1]) != page_size:
        sys.exit("FAIL: the page icon was extracted from a %s-byte APK but the page claims %d bytes - "
                 "re-run tools/extract_icons.sh on the current APK before publishing" % (recorded[1], page_size))
    # THE ASSET IS IDENTIFIED BY ITS SHA, NOT ITS SIZE. Two builds of this game have shared a byte size and
    # differed in every byte of their map - 361 and 362 are both 38,740,010 B, 366 and 367 are both 38,761,591 B
    # with different world files - so a size comparison passes either build and is no evidence at all. The
    # release publishes the asset's own digest; compare it with the sha of the APK on disk, and with the hash
    # the page carries. This replaces the size check, which could not tell 366 from 367.
    import hashlib as _hash, os as _os
    _apk = pathlib.Path(_os.environ.get("WARS_APK", "/tmp/wars.apk"))
    if not _apk.exists():
        sys.exit("FAIL: no APK at %s - the release asset cannot be tied to a build" % _apk)
    _apk_sha = _hash.sha256(_apk.read_bytes()).hexdigest()
    _api_sha = (asset.get("digest") or "").split(":")[-1]
    if not _api_sha:
        sys.exit("FAIL: the release API reports no digest for the asset - the page cannot be tied to a build")
    if _api_sha != _apk_sha:
        sys.exit("FAIL: the release asset is sha256 %s but the APK on disk is %s - the button would serve a "
                 "different build than the page describes; re-run the publish when the upload has settled"
                 % (_api_sha[:8], _apk_sha[:8]))
    _page_hash = _re.search(r"sha256 <b>([0-9a-f]{8})&hellip;([0-9a-f]{8})</b>",
                            pathlib.Path("wars/index.html").read_text(encoding="utf-8"))
    if not _page_hash or (_page_hash.group(1), _page_hash.group(2)) != (_api_sha[:8], _api_sha[-8:]):
        sys.exit("FAIL: the page's sha256 does not match the release asset's digest %s - refusing to publish a "
                 "page that describes a different build" % _api_sha[:8])
    dt = datetime.strptime(created, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc).astimezone(ZoneInfo("Africa/Cairo"))
    stamp = "Updated %d %s %d, %02d:%02d" % (dt.day, dt.strftime("%b"), dt.year, dt.hour, dt.minute)
except Exception as exc:
    print("bible: WARNING could not read the asset publish time (%s) - the Wars card keeps its old date" % exc, file=sys.stderr)

wars = html.index("--ac:#c8503f")
end = html.index("</a>", wars)
card = html[wars:end]
new_card = card
if '<p class="change">' not in card:
    sys.exit("FAIL: the Wars card has no change line to fill - refusing to publish a card that cannot show what changed")
if stamp and '<div class="when">' not in card:
    sys.exit("FAIL: the Wars card has no date line to fill - refusing to publish a card that cannot show freshness")
if stamp:
    new_card = new_card.replace(new_card[new_card.index('<div class="when">'):new_card.index("</div>", new_card.index('<div class="when">')) + 6],
                                '<div class="when">%s</div>' % stamp)
new_card = new_card.replace(new_card[new_card.index('<p class="change">'):new_card.index("</p>", new_card.index('<p class="change">')) + 4],
                            '<p class="change">%s</p>' % (card_line or trim(line)))
# The check is that the card CARRIES both lines, not that the text changed: republishing the same build
# with the same change line is legitimate, and the first version of this guard refused it.
if '<p class="change">' not in new_card or '<div class="when">' not in new_card:
    sys.exit("FAIL: the Wars card has no change line or no date line - refusing to publish a card that cannot show freshness")
page.write_text(html[:wars] + new_card + html[end:], encoding="utf-8")
print("front door: Wars card -> %s | %s" % (stamp or "(date unchanged)", card_line or trim(line)))
CARD
if [ $? -ne 0 ]; then
	echo "FAIL: could not refresh the front-door card" >&2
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

# --- the map counts, measured from the shipped APK ----------------------------------------
# A count in prose is a remembered number and it goes stale: "175 countries" was true of one world
# file and false of the 1936 game, and 148 was true of a pre-patch copy that reached three lanes.
# So the counts are read out of the world file INSIDE the APK being published, at publish time, and
# written to line 3 of the latest-change file so the number has exactly one home. If the APK cannot
# be read the page states no count at all - a count that is absent is honest, and a count that is
# stale looks like a fact.
WARS_APK="${WARS_APK:-/tmp/wars.apk}"
if python3 - wars/index.html "$LATEST_FILE" "$WARS_APK" <<'MAPCOUNT'
import hashlib, json, pathlib, re, sys, zipfile
page, latest_file, apk = sys.argv[1], sys.argv[2], sys.argv[3]

def fill_id(path, ident, text):
    src = pathlib.Path(path).read_text(encoding="utf-8")
    new, n = re.subn(r'(<span id="%s">).*?(</span>)' % re.escape(ident),
                     lambda m: m.group(1) + text + m.group(2), src, count=1, flags=re.S)
    if n != 1:
        sys.exit("FAIL: %s has no <span id=\"%s\"> to fill" % (path, ident))
    pathlib.Path(path).write_text(new, encoding="utf-8")

def write_page(text):
    # THE COUNT HAS ONE HOME AND THREE PLACES. The tagline, the about paragraph and the front-door
    # card all state the province count, and each was a typed number that could disagree with the
    # other two - the card and the about paragraph were both still 4,132 when the map held 4,133.
    fill_id(page, "map-count", text)
    fill_id(page, "map-count-body", text.split("and ", 1)[-1].split(" as they stood")[0] if text else "")
    fill_id("index.html", "wars-provinces", text.split("and ", 1)[-1].split(" as they stood")[0] if text else "")

def drop_line3():
    p = pathlib.Path(latest_file)
    lines = [l for l in p.read_text(encoding="utf-8").splitlines() if l.strip()]
    p.write_text("\n".join(lines[:2]) + "\n", encoding="utf-8")

# THREE DIFFERENT SITUATIONS, and they must not collapse into one:
#   no APK on disk        -> nothing to measure, the page states no count, loud in the log
#   the wrong APK         -> refuse: the counts would describe a different build
#   the shipped APK        -> measure, and a missing world file inside it is a defect, not a shrug
if not pathlib.Path(apk).exists():
    drop_line3()
    write_page("")
    print("map count: NOT MEASURED (%s is not on disk) - the page states no count" % apk)
    sys.exit(0)

src = pathlib.Path(page).read_text(encoding="utf-8")
m = re.search(r"sha256 <b>([0-9a-f]{8})&hellip;([0-9a-f]{8})</b>", src)
if not m:
    sys.exit("FAIL: the page carries no full-enough sha256 to check the APK against")
digest = hashlib.sha256(pathlib.Path(apk).read_bytes()).hexdigest()
if (digest[:8], digest[-8:]) != (m.group(1), m.group(2)):
    sys.exit("FAIL: %s is %s..%s but the page serves %s..%s - download the build the page points at"
             % (apk, digest[:8], digest[-8:], m.group(1), m.group(2)))

try:
    raw = zipfile.ZipFile(apk).read("assets/data/world-1936.json")
except Exception as exc:
    sys.exit("FAIL: the shipped APK carries no assets/data/world-1936.json (%s) - the count cannot be "
             "measured and must not be guessed" % exc)

w = json.loads(raw)
countries, provinces = len(w["countries"]), len(w["provinces"])
value = sum(p.get("value", 0) or 0 for p in w["provinces"])
conf = w.get("confidence") or {}
if conf.get("provinces") and conf["provinces"] != provinces:
    sys.exit("FAIL: the world file's own confidence block says %d provinces but it holds %d"
             % (conf["provinces"], provinces))
line3 = "countries=%d provinces=%d value=%d verified=%d both=%d" % (
    countries, provinces, value, conf.get("verified", 0), conf.get("both_sources_agree", 0))
p = pathlib.Path(latest_file)
lines = [l for l in p.read_text(encoding="utf-8").splitlines() if l.strip()][:2]
p.write_text("\n".join(lines + [line3]) + "\n", encoding="utf-8")
write_page(" %d countries and %s provinces as they stood on 1 January 1936."
           % (countries, format(provinces, ",")))
print("map count: " + line3 + " (measured from assets/data/world-1936.json inside the shipped APK)")
# THE CHANGELOG'S OWN HEADLINE IS A COUNT OF ITS OWN ENTRIES. "All 188 builds" was typed beside a list
# that could hold any number; counting the entries makes the sentence true by construction.
# The 1.13 changelog left the Wars page on 1 January (main, 15:26): that history is in git and the release, not
# on a page whose subject is the rebuild. So the count is filled only when the list is actually there - and a list
# with no count span is still a failure, because that would be a changelog nobody can say the size of.
_pg = pathlib.Path(page).read_text(encoding="utf-8")
entries = _pg.count("<details")
if entries == 0 and 'id="update-count"' not in _pg:
    print("update count: no changelog on the page (the 1.13 history lives in git and the release)")
else:
    fill_id(page, "update-count", str(entries))
    print("update count: %d entries in the changelog list" % entries)
MAPCOUNT
then :; else echo "FAIL: the map count could not be settled - refusing to publish" >&2; exit 1; fi

# THE VERSION ON THE PAGE IS THE VERSION IN THE FILE, and it is read out of the binary manifest rather than
# typed. The byte size and both hash halves were bound at publish years ago; the version number was still two
# typed digits in two places, which is the same class of fault as the mistyped hash suffix - a page can state a
# version the button does not serve and nothing notices. So: fill both places from the APK, then read the page
# back and refuse if it still disagrees with the file. A pattern that is missing is a failure, not a shrug,
# because a page whose version cannot be found cannot be checked at all.
if python3 - wars/index.html "$WARS_APK" <<'VERSIONBIND'
import pathlib, re, sys
sys.path.insert(0, "tools/bible")
from derive import axml_versions

page, apk = sys.argv[1], sys.argv[2]
code, name = axml_versions(apk)
src = pathlib.Path(page).read_text(encoding="utf-8")

def fill(pattern, build, label):
    global src
    new, n = re.subn(pattern, build, src)
    if n != 1:
        sys.exit("FAIL: the page has no single %s to fill - it cannot be checked against the APK" % label)
    src = new

fill(r"(Install Wars build )\d+", lambda m: m.group(1) + str(code), "button label")
fill(r"(version code <b>)\d+(</b>)", lambda m: m.group(1) + str(code) + m.group(2), "version code in the facts line")
pathlib.Path(page).write_text(src, encoding="utf-8")

back = pathlib.Path(page).read_text(encoding="utf-8")
label = re.search(r"Install Wars build (\d+)", back)
facts = re.search(r"version code <b>(\d+)</b>", back)
if not label or not facts:
    sys.exit("FAIL: the page lost its version number between filling and reading it back")
if label.group(1) != str(code) or facts.group(1) != str(code):
    sys.exit("FAIL: the page says build %s and version code %s but the APK is versionCode %s - refusing to "
             "publish a page that names a build the button does not serve"
             % (label.group(1), facts.group(1), code))
print("version: page states build %s (versionCode %s), read out of the APK's own manifest" % (code, code))
VERSIONBIND
then :; else echo "FAIL: the version number could not be bound to the APK - refusing to publish" >&2; exit 1; fi

# THE IRON RUN PAGE IS BOUND THE SAME WAY, by tools/bind_ironrun.py: versionCode, versionName, byte size
# and both hash places come out of the APK and the page is read back afterwards. Set IRONRUN_APK to the
# file being served; unset means no Iron Run publish is in this run, which is normal for a Wars-only publish.
if [ -n "${IRONRUN_APK:-}" ]; then
	if ! python3 tools/bind_ironrun.py ironrun/index.html "$IRONRUN_APK"; then
		echo "FAIL: the Iron Run page could not be bound to $IRONRUN_APK - refusing to publish" >&2
		exit 1
	fi
fi

if [ "$PUSH" = "0" ]; then echo "== rendered only (--no-push)"; exit 0; fi
# wars/index.html is staged too: the bible is linked from the Wars page, and the two are published
# by this one run so the link and the page it points at can never be out of step.
# The pipeline versions itself: a gate that only exists in one working copy is a gate the next
# clone does not have.
git add -A tools/bible tools/publish_site.sh tools/bind_ironrun.py tools/check_download_links.py tools/extract_icons.sh tools/size_guard.sh tools/BUILD-NOTES.md ironrun "$OUT" wars/index.html index.html "$LATEST_FILE" assets/icons assets/shots
# NOTHING OVER 2 MB GOES IN UNLESS IT IS A PICTURE THE SITE DRAWS. The repo reached 4.2 GB of history
# because build output was committed here a commit at a time and nothing looked. This refuses instead of
# warning, and it runs on the index that is about to be committed, not on a later read of the tree.
bash tools/size_guard.sh || { echo "FAIL: the publish would commit a file the site repo must not carry - refusing" >&2; exit 1; }
git -c user.email=agent@instinct.local -c user.name="kin engine lane" commit -q -m "site: design bible at /wars/bible/ rendered from $BIBLE_MD ($BYTES bytes)" || true
GIT_SSH_COMMAND="ssh -i /tmp/keys/vv_deploy -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new" \
	git push git@github.com:instinctfordotcom-gif/vault-viewer.git HEAD:main 2>&1 | tail -2
# EVERY DOWNLOAD LINK ON A SERVED PAGE MUST ACTUALLY DOWNLOAD. The Kin page carried two "Older builds"
# buttons whose releases had been deleted: readable, and dead to tap, and nothing looked. So after the push this
# fetches the pages people are actually served, pulls every download link out of them, and refuses unless each
# one resolves and - for a GitHub release link - names an asset the release still holds. It runs against the
# SERVED page, not the copy in the repo, and it waits for the served copy to match what was just pushed rather
# than checking the previous version. A page with no download link is reported as nothing checked, never green.
if ! python3 tools/check_download_links.py --await wars/index.html=wars/index.html \
	--await ironrun/index.html=ironrun/index.html \
	--page wars/index.html --page ironrun/index.html --page kin.html --page sleeve/index.html --page index.html
then
	echo "FAIL: the publish is NOT finished - a served page carries a download link that does not download." >&2
	exit 1
fi
# THE PAGE'S CLAIM AND THE RELEASE'S CONTENTS ARE COMPARED AT THE END, NOT ONLY AT THE START. On 1 January an
# upload died mid-POST after the old asset had been deleted: for two minutes the button 404'd while the page still
# described the previous build, and nothing in this script was running to say so. So the last thing a publish does
# is ask the release what it actually holds and refuse to call the run finished unless there is exactly one asset
# and its digest is the hash the page now carries.
if ! python3 - "$WARS_APK" <<'ENDCHECK'
import json, pathlib, re, subprocess, sys
apk = sys.argv[1]
page = pathlib.Path("wars/index.html").read_text(encoding="utf-8")
m = re.search(r"sha256 <b>([0-9a-f]{8})&hellip;([0-9a-f]{8})</b>", page)
if not m:
    sys.exit("FAIL: the page carries no sha256 to check the release against")
raw = subprocess.run(["curl", "-s", "https://api.github.com/repos/instinctfordotcom-gif/vault-viewer/releases?per_page=100"],
                     capture_output=True, text=True, timeout=30).stdout
try:
    rel = json.loads(raw)
except Exception:
    sys.exit("FAIL: the release API could not be read - the served bytes were not checked")
assets = [a for r in rel for a in r.get("assets", []) if a["name"] == "wars-0.0.0.1.apk"]
if not assets:
    sys.exit("FAIL: the release holds NO wars asset - the button is dead even though the page was published")
if len(assets) > 1:
    sys.exit("FAIL: the release holds %d wars assets - the button's target is ambiguous" % len(assets))
digest = (assets[0].get("digest") or "").split(":")[-1]
if not digest or (digest[:8], digest[-8:]) != (m.group(1), m.group(2)):
    sys.exit("FAIL: the release asset is sha256 %s but the page describes %s - the button and the page disagree"
             % (digest[:8] or "unknown", m.group(1)))
print("release: one asset, sha256 %s...%s, which is what the page describes" % (digest[:8], digest[-8:]))
ENDCHECK
then
	echo "FAIL: the publish is NOT finished - the served asset does not match the page. Fix the release before" >&2
	echo "      anything else: an interrupted upload leaves it empty, and recovery is re-uploading." >&2
	exit 1
fi
echo "== published"
