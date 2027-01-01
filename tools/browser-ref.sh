#!/usr/bin/env bash
# Read a ref out of a cloud-browser accessibility snapshot, and fail loudly rather than return a fragment.
#   tools/browser-ref.sh <file-with-ax-text> <extended-regex-that-matches-the-line>
#
# WHY THIS EXISTS: a ref was once pulled out with `grep -o 'n[0-9]*'`, which happily matched the bare "n" in
# the words "Full control" - so the click was handed "n" instead of a number, the checkbox never got clicked,
# and the token that came out had no scopes at all. A ref is `ref=n` followed by DIGITS and nothing else.
# One match, digits only, or exit 1.
set -euo pipefail
FILE="$1"; PAT="$2"
[ -f "$FILE" ] || { echo "FAIL: no snapshot at $FILE" >&2; exit 1; }
LINE=$(grep -E "$PAT" "$FILE" | head -1 || true)
[ -n "$LINE" ] || { echo "FAIL: nothing in $FILE matched: $PAT" >&2; exit 1; }
REF=$(printf '%s\n' "$LINE" | grep -oE 'ref=n[0-9]+' | head -1 | cut -d= -f2 || true)
case "$REF" in
  n[0-9]*) printf '%s\n' "$REF" ;;
  *) echo "FAIL: the matched line carries no ref=n<digits> - refusing to guess a ref" >&2; exit 1 ;;
esac
