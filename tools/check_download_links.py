#!/usr/bin/env python3
"""Every download link on a page must actually download.

The Kin page carried two "Older builds" buttons whose releases had been removed: the page was fine to
read and dead to tap, and nothing in the pipeline looked. So the publish now fetches the pages that are
SERVED (not the copies in the repo - a page is only real once it is served), pulls out every download
link, and refuses unless each one resolves. A GitHub release link must also name an asset the release
actually holds, which is the check that catches a link to a build that was deleted.

A page with no download link is NOT a pass. It is reported as "nothing checked", because a green line
over a page nobody looked at is worse than no line at all.
"""
import json, re, subprocess, sys, time, hashlib, pathlib

API = "https://api.github.com/repos/instinctfordotcom-gif/vault-viewer/releases?per_page=100"
GH = re.compile(r"https://github\.com/([^/\"'\s]+)/([^/\"'\s]+)/releases/download/([^/\"'\s]+)/([^\"'\s>]+)")
ANCHOR = re.compile(r"<a\b([^>]*)>", re.I)
HREF = re.compile(r"href=\"([^\"]+)\"")


def curl_text(url, tries=3):
    for i in range(tries):
        r = subprocess.run(["curl", "-sSL", "--max-time", "30", url],
                           capture_output=True, text=True, timeout=45)
        if r.returncode == 0:
            return r.stdout
        time.sleep(2)
    return None


def status(url):
    r = subprocess.run(["curl", "-sSL", "--max-time", "30", "-o", "/dev/null", "-w", "%{http_code}", url],
                       capture_output=True, text=True, timeout=45)
    return r.stdout.strip() or "000"


def release_assets():
    raw = curl_text(API)
    if raw is None:
        sys.exit("FAIL: the release list could not be read - the download links were NOT checked")
    try:
        rel = json.loads(raw)
    except Exception:
        sys.exit("FAIL: the release list came back unreadable - the download links were NOT checked")
    held = set()
    for r in rel:
        for a in r.get("assets", []):
            held.add((r.get("tag_name", ""), a["name"]))
    return held


def downloads_on(html):
    """Every download target on the page: GitHub release URLs plus any anchor marked download."""
    found = []
    for m in GH.finditer(html):
        found.append(("release", m.group(0)))
    for m in ANCHOR.finditer(html):
        attrs = m.group(1)
        if not re.search(r"\bdownload\b", attrs, re.I):
            continue
        h = HREF.search(attrs)
        if not h:
            continue
        url = h.group(1)
        if url.startswith("#") or url.startswith("mailto:"):
            continue
        if GH.search(url):
            continue  # already counted as a release link
        found.append(("other", url))
    # one entry per distinct URL, keeping its kind
    seen, out = set(), []
    for kind, url in found:
        if url not in seen:
            seen.add(url)
            out.append((kind, url))
    return out


def main():
    args = sys.argv[1:]
    base = "https://instinctfordotcom-gif.github.io/vault-viewer"
    pages = []
    await_pairs = []
    i = 0
    while i < len(args):
        if args[i] == "--base":
            base = args[i + 1].rstrip("/"); i += 2
        elif args[i] == "--page":
            pages.append(args[i + 1]); i += 2
        elif args[i] == "--await":
            # local_path=page_path: the served page must match the file about to be published
            local, _, rel = args[i + 1].partition("=")
            await_pairs.append((local, rel)); i += 2
        else:
            sys.exit("usage: check_download_links.py [--base URL] [--page path]... [--await local=path]")

    for await_pair in await_pairs:
        local, rel = await_pair
        want = hashlib.sha256(pathlib.Path(local).read_bytes()).hexdigest()
        deadline, got = time.time() + 120, None
        while time.time() < deadline:
            tmp = pathlib.Path("/tmp/_served_check")
            subprocess.run(["curl", "-sSL", "--max-time", "30", "-o", str(tmp),
                            "%s/%s?cb=%d" % (base, rel, int(time.time() * 1000))], timeout=45)
            if tmp.exists():
                got = hashlib.sha256(tmp.read_bytes()).hexdigest()
                if got == want:
                    break
            time.sleep(5)
        if got != want:
            sys.exit("FAIL: the served page %s never caught up with the file being published "
                     "(served sha256 %s, file sha256 %s) - the download links would be checked against "
                     "a page nobody is being served" % (rel, (got or "none")[:8], want[:8]))
        print("served: %s is byte-for-byte the file just published (sha256 %s)" % (rel, want[:8]))

    held = release_assets()
    bad, checked, untouched = [], 0, []

    for page in pages:
        url = "%s/%s?cb=%d" % (base, page, int(time.time() * 1000))
        code = status(url)
        if code != "200":
            # A MISSING PAGE IS NOT A PAGE WITH NOTHING TO CHECK. A 404 body has no links in it, and reading
            # that as "nothing checked" would let a page that does not exist pass the gate.
            bad.append("%s: the page answered HTTP %s, so it is not being served and its download links "
                       "are unknown" % (page, code))
            continue
        html = curl_text(url)
        if html is None:
            bad.append("%s: the page could not be fetched, so its download links are unknown" % page)
            continue
        links = downloads_on(html)
        if not links:
            untouched.append(page)
            print("nothing checked on %s: it carries no download link" % page)
            continue
        for kind, link in links:
            checked += 1
            if kind == "release":
                m = GH.match(link)
                tag, name = m.group(3), m.group(4)
                if (tag, name) not in held:
                    bad.append("%s: %s names %s/%s, which the release does not hold - that button is dead"
                               % (page, link, tag, name))
                    continue
            code = status(link)
            if code not in ("200", "206"):
                bad.append("%s: %s answered HTTP %s" % (page, link, code))
        print("%s: %d download link(s), all resolve" % (page, len(links)) if not any(b.startswith(page + ":") for b in bad)
              else "%s: %d download link(s), at least one is dead" % (page, len(links)))

    if bad:
        for b in bad:
            print("FAIL: " + b, file=sys.stderr)
        sys.exit(1)
    if checked == 0:
        print("FAIL: no page carried a download link at all - the Wars page always has one, so this is a "
              "broken check rather than a clean site", file=sys.stderr)
        sys.exit(1)
    else:
        print("download links: %d checked against the release's own asset list, none dead; "
              "%d page(s) had nothing to check (%s)" % (checked, len(untouched), ", ".join(untouched) or "none"))


if __name__ == "__main__":
    main()
