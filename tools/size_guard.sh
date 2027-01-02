#!/usr/bin/env bash
# Nothing over 2 MB goes into this repo unless it is a picture the site draws.
#
# WHY. The site repo reached 4.2 GB of history because build output was committed into it: 43 Kin
# APKs at about 100 MB each, nine sleeve-source.zip, a Wars source bundle split in three, and two
# asset containers. Every one of them was a normal commit at the time. Nothing looked, so nothing
# refused, and it ended with a 201 MB source bundle being served publicly from a public repo.
#
#   tools/size_guard.sh            check what is staged (used by the pre-commit hook)
#   tools/size_guard.sh --head     check what the commit about to be pushed would contain
#
# Pictures the pages draw are the only exception, and only under assets/shots and assets/icons.
set -euo pipefail
LIMIT=${LIMIT:-2000000}
MODE=${1:---staged}
cd "$(dirname "$0")/.."

if [ "$MODE" = "--head" ]; then
	LIST=$(git ls-tree -r -l HEAD | awk -v L="$LIMIT" '$4>L {print $4" "$5}')
else
	LIST=$(git diff --cached --name-only --diff-filter=ACM | while read -r f; do
		if [ -f "$f" ]; then
			s=$(stat -c%s "$f")
			if [ "$s" -gt "$LIMIT" ]; then echo "$s $f"; fi
		fi
	done)
fi

BAD=""
while read -r size path; do
	[ -n "${path:-}" ] || continue
	case "$path" in
		assets/shots/*|assets/icons/*) continue ;;
	esac
	BAD="${BAD}${size} ${path}"$'\n'
done <<< "$LIST"

if [ -n "$BAD" ]; then
	echo "REFUSED: these files are over $LIMIT bytes and are not a picture the site draws:" >&2
	printf '%s' "$BAD" >&2
	echo "Build output and source archives do not belong in the site repo - put them in a release" >&2
	echo "or in scratch. If one of these really is site content, say so and change this guard." >&2
	exit 1
fi
echo "size guard: nothing over $LIMIT bytes outside assets/shots and assets/icons"
