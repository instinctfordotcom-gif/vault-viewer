#!/usr/bin/env python3
"""Fill the design bible's numbers from the build that is being published.

WHY THIS EXISTS. On 1 January the bible said 175 countries, 4,132 provinces and versionCode 349
while the install page shipped 149 countries, 4,136 provinces and versionCode 380. Three wrong
numbers in the document that is supposed to be the truth about the game, and each of them was
typed by a person who then had to remember to retype it. The page had the same disease and was
cured the same way: the number is measured and substituted, so it cannot disagree.

A token left unfilled is a failure, not a blank: if the markdown names a number this script does
not know how to measure, the publish stops rather than shipping the token to a reader.

Usage: derive.py <GAME-BIBLE.md> <wars.apk>   -> the markdown with tokens filled, on stdout
"""
import json
import re
import struct
import sys
import zipfile

TOKENS = ("countries", "provinces", "value", "verified", "both", "straddles", "no_geometry",
          "per_state", "base_countries", "base_provinces", "values_distinct", "value1_count",
          "value1_share", "value8_count", "value8_share", "versionCode", "versionName")


def axml_versions(apk):
    """versionCode and versionName straight out of the binary AndroidManifest."""
    data = zipfile.ZipFile(apk).read("AndroidManifest.xml")
    if data[:4] != b"\x03\x00\x08\x00":
        raise SystemExit("FAIL: AndroidManifest.xml is not binary XML - cannot read the versionCode")
    off, strings, resmap = 8, [], []
    code = name = None
    while off + 8 <= len(data):
        ctype, hsize, csize = struct.unpack_from("<HHI", data, off)
        if csize == 0:
            break
        body = off + hsize
        if ctype == 0x0001:
            count, _style, flags, sstart, _st = struct.unpack_from("<IIIII", data, body)
            utf8 = bool(flags & (1 << 8))
            offs = struct.unpack_from("<%dI" % count, data, body + 20)
            base = body + sstart
            for o in offs:
                p = base + o
                if utf8:
                    n = data[p]
                    p += 2 if n & 0x80 else 1
                    n = data[p]
                    if n & 0x80:
                        n = ((n & 0x7F) << 8) | data[p + 1]
                        p += 2
                    else:
                        p += 1
                    strings.append(data[p:p + n].decode("utf-8", "replace"))
                else:
                    n = struct.unpack_from("<H", data, p)[0]
                    p += 2
                    if n & 0x8000:
                        n = ((n & 0x7FFF) << 16) | struct.unpack_from("<H", data, p)[0]
                        p += 2
                    strings.append(data[p:p + n * 2].decode("utf-16-le", "replace"))
        elif ctype == 0x0180:
            n = (csize - hsize) // 4
            resmap = list(struct.unpack_from("<%dI" % n, data, body))
        elif ctype == 0x0102:
            _ns, _nm, astart, asize, acount = struct.unpack_from("<IIHHH", data, body)
            a = body + astart
            for i in range(acount):
                _ans, aname, _araw, _ts, _r0, dtype, adata = struct.unpack_from("<IIIHBBI", data, a + i * asize)
                rid = resmap[aname] if aname < len(resmap) else None
                if rid == 0x0101021B:
                    code = adata
                elif rid == 0x0101021C:
                    name = strings[adata] if dtype == 0x03 and adata < len(strings) else adata
        off += csize
    if code is None:
        raise SystemExit("FAIL: the manifest carries no versionCode - the bible cannot name the build")
    return code, name


def measurements(apk):
    zf = zipfile.ZipFile(apk)
    # THE BASE MAP IS IN THE ARTEFACT. On 1 January this page claimed data/world.json was not shipped, so its
    # numbers had to be typed; they were in the APK the whole time, at assets/data/world.json. Both maps are
    # measured here, and a missing file is reported as missing - "the build does not carry it" and "this script
    # could not read it" are different sentences and only one of them can be true.
    try:
        base = json.loads(zf.read("assets/data/world.json"))
    except KeyError:
        raise SystemExit("FAIL: the APK carries no assets/data/world.json - the base map's counts cannot be "
                         "measured, and the bible must not claim they were")
    world = json.loads(zf.read("assets/data/world-1936.json"))
    conf = world.get("confidence") or {}
    countries = len(world["countries"])
    provinces = len(world["provinces"])
    if conf.get("provinces") and conf["provinces"] != provinces:
        raise SystemExit("FAIL: the world file's confidence block says %d provinces but holds %d"
                         % (conf["provinces"], provinces))
    # THE VALUE HISTOGRAM, counted rather than remembered: the economy mode's legend states what share of
    # the map each value covers, and those shares are a fact about the data, not a design choice.
    import collections
    hist = collections.Counter(p.get("value", 0) for p in world["provinces"])
    top = hist.most_common(2)
    v1 = hist.get(1, 0)
    v8 = hist.get(8, 0)
    code, name = axml_versions(apk)
    return {
        "countries": countries,
        "provinces": provinces,
        "value": sum(p.get("value", 0) for p in world["provinces"]),
        "verified": conf.get("verified", 0),
        "both": conf.get("both_sources_agree", 0),
        "straddles": conf.get("straddles", 0),
        "no_geometry": conf.get("no_geometry", 0),
        "per_state": round(provinces / countries) if countries else 0,
        "base_countries": len(base["countries"]),
        "base_provinces": len(base["provinces"]),
        "values_distinct": len(hist),
        "value1_count": v1,
        "value1_share": round(100.0 * v1 / provinces, 1) if provinces else 0,
        "value8_count": v8,
        "value8_share": round(100.0 * v8 / provinces, 1) if provinces else 0,
        "versionCode": code,
        "versionName": name if isinstance(name, str) else "",
    }


def main():
    md_path, apk = sys.argv[1], sys.argv[2]
    text = open(md_path, encoding="utf-8").read()
    vals = measurements(apk)
    out, seen = text, set()

    def sub(m):
        key = m.group(1)
        if key not in vals:
            raise SystemExit("FAIL: the bible asks for {{%s}}, which this script cannot measure" % key)
        seen.add(key)
        v = vals[key]
        return "{:,}".format(v) if isinstance(v, int) and key != "versionCode" else str(v)

    out = re.sub(r"\{\{([a-zA-Z0-9_]+)\}\}", sub, out)
    if "{{" in out:
        raise SystemExit("FAIL: a token survived substitution - the bible would show it to a reader")
    if not seen:
        raise SystemExit("FAIL: the bible asks for no measured number at all - either the tokens were "
                         "removed or the markdown is not the file this script expects")
    print("derive: " + ", ".join("%s=%s" % (k, vals[k]) for k in sorted(seen)), file=sys.stderr)
    sys.stdout.write(out)


if __name__ == "__main__":
    main()
