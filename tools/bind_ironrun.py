#!/usr/bin/env python3
"""Bind the Iron Run page to the APK that is about to be served.

WHY. The button label, the byte count, the build number and both hash places were typed by a person
on every cut, and every one of them is a number that can disagree with the file. The Wars page had the
same disease and the cure was the same: read them out of the APK and refuse to publish when a place
cannot be found or the page and the file disagree afterwards.

WHAT IT WRITES, all from the file it is given:
  - the button's href: releases/download/ironrun-<versionName>/IronRun-<versionName>.apk
  - the button's label: Install KILL THOSE NAZIS <versionName>
  - the facts line: byte count, build <versionName>
  - the short sha256 span and the full sha256 in the footer

Usage: bind_ironrun.py <ironrun/index.html> <IronRun-x.y.z.apk>
"""
import hashlib
import pathlib
import re
import sys
import zipfile

FACTS_BYTES = re.compile(r"(<span><b>)[0-9][0-9,]*( bytes</b></span>)")
FACTS_BUILD = re.compile(r"(<span>build <b>)[^<]+(</b> &middot; version code <b>)[0-9]+(</b> &middot; Godot 4</span>)")
BTN_HREF = re.compile(r'(releases/download/ironrun-)[^/]+(/IronRun-)[^"]+(\.apk")')
BTN_LABEL = re.compile(r'(<a class="btn"[^>]*>Install )[^<]+(</a>)')
SHA_SHORT = re.compile(r"(sha256 <b>)[0-9a-f]{6,12}&hellip;[0-9a-f]{6,12}(</b>)")
SHA_FULL = re.compile(r"(sha256 <code>)[0-9a-f]{64}(</code>)")
LATEST = re.compile(r'(<p class="latest" id="latest-change">)[^<]*(</p>)')
ENTRY = r'<li><b>%s</b>.*?<br>\s*(.*?)</li>'


def axml_versions(apk):
    """versionCode and versionName out of the binary AndroidManifest.

    The parser lives in tools/bible/derive.py, which has read every Wars build's manifest since
    the bible started deriving its version stamp; a second hand-rolled copy here would be a second
    thing to get wrong, and the first one did.
    """
    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "bible"))
    from derive import axml_versions as _axml

    code, name = _axml(apk)
    if not isinstance(name, str):
        # derive.py reads the version name only when the attribute is typed as a string reference;
        # some exports store it otherwise. pyaxmlparser is installed and reads it either way.
        from pyaxmlparser import APK as _APK

        parsed = _APK(apk)
        if str(parsed.version_code).strip() != str(code).strip():
            sys.exit("FAIL: two parsers disagree on the versionCode: derive.py says %s, pyaxmlparser "
                     "says %s" % (code, parsed.version_code))
        name = parsed.version_name
    if not isinstance(name, str) or not name:
        sys.exit("FAIL: no versionName could be read from the APK")
    return code, name


def latest_sentence(src, name):
    """The lede under the facts line, taken from the newest changelog entry.

    WHY. The button, the byte count and both hashes were derived from the APK while the one line a
    reader sees first stayed typed by a person, so it went on describing the previous build: 0.1.17
    shipped with the lede still saying the bullets draw again, which was 0.1.13. The lede now comes
    out of the entry for the build being bound, and there is no way to publish it describing another.
    """
    m = re.search(ENTRY % re.escape(name), src, re.S)
    if not m:
        sys.exit("FAIL: no changelog entry for %s - the lede would describe a build this page is not "
                 "serving. Write the entry first." % name)
    text = re.sub(r"<[^>]+>", "", m.group(1))
    text = re.sub(r"\s+", " ", text).strip()
    stop = re.search(r"\.\s+[A-Z]", text)
    return text[:stop.start() + 1] if stop else text


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: bind_ironrun.py <ironrun/index.html> <IronRun-x.y.z.apk>")
    page, apk = sys.argv[1], sys.argv[2]
    path = pathlib.Path(apk)
    if not path.exists():
        sys.exit("FAIL: %s is not on disk - nothing to bind the page to" % apk)
    code, name = axml_versions(apk)
    size = path.stat().st_size
    digest = hashlib.sha256(path.read_bytes()).hexdigest()

    src = pathlib.Path(page).read_text(encoding="utf-8")
    filled = []

    def fill(pattern, repl, label):
        nonlocal src
        new, n = re.subn(pattern, repl, src)
        if n != 1:
            sys.exit("FAIL: %s has %d places for %s - it must be exactly one, or the page cannot be "
                     "checked against the file" % (page, n, label))
        src = new
        filled.append(label)

    fill(BTN_HREF, lambda m: m.group(1) + name + m.group(2) + name + m.group(3), "the button's href")
    fill(BTN_LABEL, lambda m: m.group(1) + "Kill Those Nazis build " + str(code) + m.group(2),
         "the button's label")
    fill(FACTS_BYTES, lambda m: m.group(1) + "{:,}".format(size) + m.group(2), "the byte count")
    fill(FACTS_BUILD, lambda m: m.group(1) + name + m.group(2) + str(code) + m.group(3),
         "the build number and version code")
    fill(SHA_SHORT, lambda m: m.group(1) + digest[:8] + "&hellip;" + digest[-8:] + m.group(2),
         "the short sha256")
    fill(SHA_FULL, lambda m: m.group(1) + digest + m.group(2), "the full sha256")
    lede = latest_sentence(src, name)
    fill(LATEST, lambda m: m.group(1) + lede + m.group(2), "the latest-change line")
    pathlib.Path(page).write_text(src, encoding="utf-8")

    back = pathlib.Path(page).read_text(encoding="utf-8")
    checks = [
        ("the button's href", "releases/download/ironrun-%s/IronRun-%s.apk" % (name, name) in back),
        ("the button's label", ("Install Kill Those Nazis build %d" % code) in back),
        ("the byte count", ("{:,} bytes".format(size)) in back),
        ("the build number", ("build <b>%s</b>" % name) in back),
        ("the version code", ("version code <b>%d</b>" % code) in back),
        ("the short sha256", (digest[:8] + "&hellip;" + digest[-8:]) in back),
        ("the full sha256", digest in back),
        ("the latest-change line", ('id="latest-change">' + lede + "</p>") in back),
    ]
    bad = [label for label, ok in checks if not ok]
    if bad:
        sys.exit("FAIL: after filling, the page still disagrees with the file on: %s" % ", ".join(bad))
    print("ironrun page bound to %s: versionCode %d, versionName %s, %s bytes, sha256 %s"
          % (path.name, code, name, "{:,}".format(size), digest))
    print("filled: " + ", ".join(filled))


if __name__ == "__main__":
    main()
