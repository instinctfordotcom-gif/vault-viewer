# Build notes for the Wars lane

Things that cost a failed run once and will cost the next one too. Not page facts: pipeline facts.

- **`export_presets.cfg` ships with an empty keystore path.** A fresh clone fails its first Android
  export until the presets are filled in with the key and its password. The build lane hit this
  tonight; fill the presets before the first export, or the export fails before it produces anything.
- **The APK's versionCode cannot be read out of the shipped file with the tools in this lane.** The
  versionName and the package are strings in the binary manifest and can be read; the code is an
  integer attribute and needs a real AXML parser. The page never prints it, so nothing false ships,
  but a number reported for it is the builder's, not a measurement made here.
- **Flag images ship as one `.import` per flag** under `assets/assets/flags/` with the textures
  compiled into `.godot/imported/`. The count of flags in a build is the count of those `.import`
  entries: 174 on the 08:10 build (173 country codes plus one atlas). The mapping from country to
  flag lives in code, so how many *countries* draw one is not readable from the artifact.
- **The harness set has one known flake: `diplo_check` failed once under six parallel Godot instances
  and passed on a quiet rerun with its baseline unchanged.** If these harnesses are ever run in
  parallel, that is the shape of a false red - a single failure under load is not a regression until
  it reproduces alone.
- **Report the world file's sha in every publish, and compare it across builds rather than against a
  remembered value.** `unzip -p wars.apk assets/data/world-1936.json | sha256sum`; the builder compares
  the same payload against `git cat-file -p HEAD:data/world-1936.json` in the game repo. If the APK's
  payload and the git blob differ, the shipped tree and the tested tree are two different trees, whatever
  the page says. Measured across the night: 351-354 carried `236cf2ae`, 355 and 356 carried `c526555a`,
  and the counts never moved (149 / 4,132 / 17,908 / 147 holding ground).
- **A province can draw and still be untappable.** `ids.png` does not ship as a PNG: it compiles to a
  `.ctex`, so a stale import leaves the map rendering a province that no tap can reach while every
  file-level check passes. The proof that catches it is two-step: hash the tree's `.ctex` against the
  one inside the APK, then tap the province in the running game. A file comparison alone is not enough.
