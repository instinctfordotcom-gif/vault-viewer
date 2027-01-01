# WARS — the game bible

The single source of truth for what this game is, what it does, and why.

**Read this before changing anything. Update it in the same commit as the change. If a change
contradicts an entry here, stop and bring it to Eyad rather than quietly overriding it.**

Last updated: 1 January 2027, build `0.0.0.1` (versionCode 349, package `com.instinct.ironborders`).

---

## 1. What the game is

WARS is a grand-strategy map game on Android, played on the real map of the world in 1936.
You are one country. You take provinces from your neighbours, they take them back, and money
and army come from the ground you hold.

It is a rebuild from scratch in Godot 4.3 of an earlier game (Iron Borders II, shipped as
`wars-1.13.255.apk`, a WebView app that was one 29 MB HTML file). **Only the data was carried
over. None of the old code.** The old build is the only copy of the map data, so it must not
be deleted.

The whole point of the rebuild, in his words: *"rebuild the game WARS. COMPLETELY FROM
SCRATCH SO IT ISNT CODE BUT ACTUALLY A GODOT GAME BUT REMOVE THE GODOT LOADING SCREEN CAUSE
ITS JUST BAD."*

---

## 2. Systems

### 2.1 The map
- 4,132 provinces across 175 countries, from `data/world.json`. Each province carries its
  country, value, capital flag, population and its neighbour list (`nb`).
- The province art is baked into `data/map.bin` (20.7 MB) and `data/ids.png`: the province a
  touch lands on is read from the id texture, not from geometry, which is why hit-testing is
  exact at any zoom.
- Ownership recolour is a **one-pixel write into `owner_map`**, sampled by the map shader.
  Taking a province changes one pixel and the map follows. There is no repaint, no reload.
- Country names and capital stars are drawn by `scripts/map_labels.gd`: wide capitals turned
  to each country's long axis, fixed size on screen, with a dark ring so a name holds over
  relief. A name is dropped rather than moved far, because a name in the wrong place is worse
  than no name.
- **Every name must stay inside the safe area on all four sides.** The guard is read from the
  top bar's own height (`labels.top_guard = TopBar.size.y + 18`), never a constant. The label's
  box is measured from the **cap line to the baseline**, because the baseline is not the middle
  of a capital letter's box.

### 2.2 Countries
The picker (`scenes/StartScreen.tscn`) shows one country at a time: capital, region, province
count, total value, borders, population, and the leader/party lines. **Leader and party say
"not in the data yet" on purpose.** The data's leader is the modern officeholder (Egypt's is a
2020s prime minister) and a wrong-but-plausible name in a 1936 game is worse than an honest
gap. Never invent a value to fill a slot; an empty framed slot is honest.

### 2.3 The campaign loop — **in progress: real time, not yet in a shipped build**
The loop is a clock, not a turn button. This landed after he said *"The game shouldn't be a
turn based game."* It runs, and it is measured, but no build with it has gone to him yet.

- **One month of game time = 60 seconds at 1x.** Speeds: PAUSE, 1x, 2x, 5x. A year is 12
  minutes at 1x, 2.4 minutes at 5x.
- **Orders can be given at any time, paused or running.** Pause is how a player thinks.
- **Gold** accrues continuously at `player value / 10` per month (Egypt's 113 value pays 11 a
  month), fractional and banked to whole gold.
- **Army** grows continuously at +1 per month.
- **Recruit** costs 10 gold for +1 army. **Fortify** costs 15 gold for +1 defence on the
  selected province. Both are instant, any time, paused or running.
- **Attack** costs 1 army and resolves the moment it is pressed. Chance is
  `army / (army + garrison)`, drawn from the generator carried in the state, so the same seed
  and the same command list always land in the same place and a replay is reproducible.
- **A garrison** is `1 + fortification` on that province.
- The date label shows the day, month and year, and it moves while the clock runs.
- The state saves as it goes (`user://campaign.json`), so Load is the same screen reading the
  file, and closing the game costs nothing.

### 2.4 The AI rule
Two pressures, because they answer different failures. Both are announced before they land.

- **Ambient pressure.** Every neighbour on your border arms at +1 army a month, and +2 every
  fourth month. It attacks when its army is at least **yours + 2**. Doing nothing is not free.
- **Retaliation.** A neighbour that lost ground to you within the last **3 months** comes back
  at a lower bar: its army at least **equal to yours**. Expanding makes enemies.
- **Warning.** The month a neighbour first becomes able to reach you, the notice band says
  *"[Country]'s army now outweighs yours."* A pressure the player cannot see is a bug.
- It takes your **weakest** bordering province, and spends 2 army doing it, so one neighbour
  cannot steamroll month after month.
- **Measured, real time, passive player:** warned at **4 months** of game time, first attacked
  at **8 months** (4:00 and 8:00 at 1x; 48 s and 96 s at 5x). Egypt 27 provinces → 26.
  The rule was tuned at "a passive player must be attackable within roughly eight to ten
  turns"; eight months is inside that. **Re-measure, do not carry the number, after any change
  to growth, starting armies or the clock.**

### 2.5 The screen
- Top bar: flag chip, country name, and the player's own province count and value.
- Right card: the selected province — owner, garrison, value, my army, their army, region,
  population, leader, party — with RECRUIT and FORTIFY on your own ground and ATTACK on a
  neighbour's.
- Bottom bar: date, gold, army, provinces, and the speed controls at the right.
- Notice band, above the bottom bar: one line at a time, four seconds, and it is where every
  consequence is announced.
- **The card follows the selection every refresh.** Deselect and it shows the country card,
  which is recomputed, so it cannot show numbers from an older month.
- **The panel is sized by its content**, never a fixed height: the rows take their text height
  and the actions stack under them.
- Decorative overlays are `MOUSE_FILTER_IGNORE` (`mouse_filter = 2`) or they eat touches.

### 2.6 The menu
`scenes/MainMenu.tscn`: the skull background (cover-fit, `menu_closed.jpg` with `menu_open.jpg`
crossfaded for the jaw), the bone frame, the carved title, the divider, four plaques.

- **The bone frame is its own element**: `assets/menu/frame.png` (the source frame with the
  middle cut transparent) drawn as a `NinePatchRect` pinned to all four edges, corners scaled
  from screen height. **The background is cover-fit, so a wide screen crops its top and bottom
  strips away — that is why the frame cannot live inside the background image.** His phone is
  2392x1080 (2.21:1) and it crops about 20% of a 16:9 image's height.
- **Title**: stone shader inside the glyphs (`assets/shaders/stone.gdshader`), a chiselled light
  edge behind it, dark drop shadow under it, Playfair Display at 122 px, embolden 0.55.
- **Divider**: two hairlines, a bright diamond on the axis, a smaller one either side, a tick at
  each end. Drawn, not a texture.
- **Plaques**: `scripts/menu_plaque.gd`, a `Button` subclass that empties the theme's box and
  paints its own face: stone gradient, bevelled top and bottom edge, thin gold frame, gold
  corner brackets, and a **gold lit state** on hover, press or selection.
- **Composition (signed off 3:21, "Perfect for now")**: WARS. centred on the panel axis, the
  four buttons stacked under it, the gap as it is. The axis is computed from the background as
  drawn, not from a fixed x, and clamped so the block stays on screen at narrow aspects.
- Buttons in order: NEW CAMPAIGN, LOAD, OPTIONS, EXIT. Load is disabled and dimmed when there
  is no save. Back on the menu needs two presses to quit.

### 2.7 The opening
Eagle → PRESENTS → WARS → menu, on the first launch only (`user://wars.cfg [opening] seen`).
`--skip-opening` bypasses it. The crow lands with the menu. The Godot boot splash is off
(`boot_splash/show_image=false`): a raw-export default is the first thing he sees, and it is
part of why the old build did not read as a game.

### 2.8 Audio
Menu theme: a quiet melody passed between instruments, cello and French horn, with a bowed bass
pedal. The crow on the menu. Volume for music and crow in Options, in 10% steps, saved to
`user://wars.cfg [audio]` and applied through the `Music` autoload.

### 2.9 Platform
- Landscape, sensor (`display/window/handheld/orientation=4`; **1 is PORTRAIT in Godot 4**).
- Immersive fullscreen, keep screen on, back button returns to the menu instead of quitting.
- Base canvas 1920x1080, stretch `canvas_items`, aspect `expand`.
- Package `com.instinct.ironborders`, versionCode 349, arm64 release, signed with the keystore
  that is **not in this repo** and must be backed up outside the sandbox.
- Data files are not resources: the export needs `include_filter="data/*"` and every build
  should be checked with `unzip -l`.

---

## 3. Decisions he made, in his words

- *"No same version"* (1 Jan) — fixes ship as the **same version number with the asset replaced
  in place**, so it reinstalls over what he has. Never a second release for a fix.
- **The version scheme** (04:10): `0.0.0.1` is everything before playable; **`0.0.1.0` is
  "when the game have become playable but still in testing"**, and *"Like when campaign and
  gameplay actually works."* Do not name a build `0.0.1.0` until it is actually playable.
- **Landscape** — he found the build locked to portrait; it was fixed and it stays landscape.
- *"The game shouldn't be a turn based game."* (04:51) — real time with pause. **Overrides the
  turn-based loop**, which is why §2.3 is written as the clock.
- *"Title and buttons only please."* (03:24, after "Copy these looks") — the menu restyle is
  the title and the buttons. **The background does not change.**
- *"Perfect for now."* (03:21) — the menu composition: centred block, that gap, those four
  buttons in that order. The restyle does not move them.
- *"Send images of what you add everything"* — every change comes with a frame, and a frame
  that would look the same if the change had not been made is not evidence.
- *"Make a bible for the game where everything added is stored and things to keep in mind is
  too and before you do anything you go back and make sure nothing contradicts the other."*
  (05:02) — this file, and the rule at the top of it.
- **Multiplayer is coming** (05:01): *"the systems ready for it now, and setup later."* No
  netcode, but nothing that would have to be torn out. See §5.

---

## 4. Things to keep in mind

- **Anchors, never fixed pixels.** The picker was laid out for 1920 and broke at 2392; the
  label guard was a 72 px constant and a name crossed the top bar. Both were the same mistake.
  Read the thing you need from the thing that owns it.
- **Prove every layout at 2392x1080 and at 1280x720.** His phone is 2392x1080. The last two
  layout faults were both aspect faults.
- **A number the UI caches will disagree with the source.** The stale-card bug was exactly
  that, and in multiplayer it is fatal. The state is the only place a number lives; the card
  and the bars read it.
- **A check that reads a property back from the thing it just set reports success while the
  screen is wrong.** The frame is the only proof. Screenshot, render or read the pixels.
- **Decorative overlays eat touches.** `mouse_filter = 2` on anything laid over a control.
- **Reachability is not the same as working.** The AI fired when forced and could never fire in
  a normal game; both facts had to be measured before it was real.
- **Never invent a value to fill the screen.** "not in the data yet" is the honest answer.
- **The old APK is the only copy of the data.** Do not delete `wars-1.13.255.apk`.
- **The keystore is not in the repo and never goes in it.** Losing it means every future build
  is a different app that cannot install over his.
- **Frames go through the parent.** Publishing is the engine lane's; the build crosses as parts
  with every hash checked.

---

## 5. Open questions and work not done

- **Multiplayer readiness (asked 05:01, in progress).** Three things, none of them netcode:
  1. **Every player action is a command, not a mutation** — recruit, fortify, attack, speed each
     become a value consumed by one `apply_command(state, cmd)`. No button handler writes state.
  2. **A fixed tick with a seeded RNG in the state**, so the same seed and the same command list
     produce the same result. 1x/2x/5x then means ticks per second, not a different simulation.
  3. **One serialisable snapshot** — every province, army, country, the tick, the seed and the
     generator's position — which is the save file *and* the sync payload.
  Status: **the clock, the fixed tick and the command layer are in.** The simulation advances
  in fixed slices (`TICK = 0.25` game seconds) and speed chooses how many run per real second,
  never how much time each covers; the generator lives in the state (`rng`), seeded when a
  campaign starts and saved with its position; every action is a command consumed by
  `apply_command`. **The single snapshot is not done**: the save carries the whole simulation
  but the card and the bars still read the campaign's own fields rather than one canonical
  object. A month is 240 ticks, and 240 x (1/240) does not land on 1.0 in binary, so the
  income and army fractions are banked with a tolerance - without it the player's army arrives
  a month late and the AI's edge opens a month early, which moves the whole squeeze.
  (This was caught by re-measuring: the tick refactor moved the warning from 4 months to 1 and
  the attack from 8 to 4 until the tolerance was added.) — `apply_command(cmd)` in
  `scripts/campaign.gd` consumes `recruit`, `fortify`, `attack`, `ai_take` and `speed`, each
  carrying the game time it was issued at, and no button handler writes state any more. **The
  fixed tick and the single snapshot are not done**: the clock is a per-frame accumulator, the
  attack roll is seeded from the date rather than from a generator held in the state, and the
  card and bars still read the campaign's own fields.
- **Leader and party are empty** until there is 1936 data for them.
- **The picker's National Spirit slots are empty**, and there is no ideology or government data.
- **Nothing has been verified by the playtester since the three defects** were fixed, and no
  build has the clock in it.
- **A month at 1x is 60 seconds.** If that reads as slow in the hand, the number to change is
  `MONTH_SECONDS`; the rule itself does not depend on it.
