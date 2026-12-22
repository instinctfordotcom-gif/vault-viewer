# vault-viewer

`index.html` is the install page. It carries every project; each build gets a card with a Drive
link and an Install button, and the newest card sits on top with the LATEST tag.

## Before you edit index.html

**The GitHub contents API can serve a stale `index.html`** - the same blob sha as before the last
release, with the release missing from it. Editing from that read silently reverts the release, and
the commit looks deliberate.

This happened on 22 Dec 2026: the file returned by `api.github.com/.../contents/index.html` was the
copy from before the 0.3.37 card, and it was caught only because the previous build's Drive id was
still in it and was recognisable. A file without such a tell would have gone through.

So: **read the page from `raw.githubusercontent.com` with a cache-buster before you touch it.**

    https://raw.githubusercontent.com/instinctfordotcom-gif/vault-viewer/main/index.html?cb=<timestamp>

Check that the newest card on it is the one you expect before you edit. After committing, wait about
45 seconds and read the live page with a `?v=<timestamp>` cache-buster as well - a Pages build that
has not finished serves the previous file, and "the commit is there but the page is old" is a normal
state for a minute, not a failure.
