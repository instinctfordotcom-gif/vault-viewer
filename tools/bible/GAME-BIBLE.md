# WARS — the game bible

The single source of truth for what this game is, what it does, and why.

**Read this before changing anything. Update it in the same commit as the change. If a change
contradicts an entry here, stop and bring it to Eyad rather than quietly overriding it.**

Last updated: 1 January 2027, build `0.0.0.1` (versionCode {{versionCode}}, package `com.instinct.ironborders`).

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
- **The game you play is {{countries}} countries and {{provinces}} provinces** as they stood on
  1 January 1936, with **{{value}} total value**. Those three numbers are measured from the shipped
  build's own `world-1936.json` when this page is published, so they cannot disagree with the game.
- They are built on the **modern base map, `data/world.json`: {{base_countries}} countries and
  {{base_provinces}} provinces**, which the game ships beside the 1936 layer and which the 1936 layer
  regroups. **Both maps are measured from the same APK when this page is published**, so neither pair
  can drift from the build - and if the APK ever stops carrying `world.json`, the publish fails rather
  than falling back to a number someone remembers.
- Each province carries its country, value, capital flag, population and its neighbour list (`nb`).
- The province art is baked into `data/map.bin` (20.7 MB) and `data/ids.png`: the province a
  touch lands on is read from the id texture, not from geometry, which is why hit-testing is
  exact at any zoom.
- Ownership recolour is a **one-pixel write into `owner_map`**, sampled by the map shader.
  Taking a province changes one pixel and the map follows. There is no repaint, no reload.
- Country names and capital stars are drawn by `scripts/map_labels.gd`: wide capitals turned
  to each country's long axis, fixed size on screen, with a dark ring so a name holds over
  relief. A name is dropped rather than moved far, because a name in the wrong place is worse
  than no name.
- **A name sits on the ground its country holds now, not on the ground the file gave it.** Three
  rules, all the same rule:
  - the name is placed at the centre of the **largest contiguous cluster** the country holds
    now, not the mean of everything it owns, so a country with one province across the water is
    named where it actually is;
  - **no provinces, no name** - a country that has been wiped off the map keeps no label, because
    a name over someone else's land is a click that goes nowhere. A capital star goes with a
    name, so a country with no name has no star either;
  - a name is **placed on the largest block but sized by everything the country holds**: where
    it goes is a question about its shape, how big it reads is a question about its size. A
    country cut in two by an invasion is still 19 of 27 provinces and its name reads that way
    (84% of full size) while sitting on the 10-province block it still holds, because the
    centroid of a split country can land in enemy ground. It never grows past its 1936 size, and
    it is dropped below 45% of it, because an unreadable name is worse than no name.
  - **a country split by water is named on its larger piece, never between them.** Measured on
    Indonesia: 33 provinces in clusters, largest 8, name inside that block's box and 36 map
    units away from the centroid of all its provinces.
  At 1 January 1936 nothing moves: ownership is the file's, so every name is placed exactly where
  it was before this rule existed (measured: 10 of 2,583,360 pixels differ between the frame
  before and after the change, maximum channel delta 1, which is shading noise, not a label).
  A rebuild touches only the countries that changed hands: 0.38 ms for a conquest, 3.2 ms for a
  full comparison, and a load or a restore rebuilds everything in one pass instead of 4,000
  one-province moves.
- **Every name must stay inside the safe area on all four sides.** The guard is read from the
  top bar's own height (`labels.top_guard = TopBar.size.y + 18`), never a constant. The label's
  box is measured from the **cap line to the baseline**, because the baseline is not the middle
  of a capital letter's box.

### 2.2 Countries
Two screens show a country and **only one of them is live**.

- **The picker** (`scenes/StartScreen.tscn`) shows one country at a time: capital, region,
  province count, total value, borders, population, and the leader/party lines, all read from
  `data/world.json`. **It is static on purpose**: it chooses a 1936 start, before any state
  exists, so the file is the right source there. If the picker and the campaign card ever
  disagree while a campaign is running, the card is right and the picker is a snapshot.
  `_load_country()` in `scripts/start_screen.gd` says so in the code.
- **The campaign's country card** recomputes from the state on every show and on every refresh
  (`_show_country_card` → `map.describe_country(PLAYER, _owner_of, facts)`): provinces and
  total value count the provinces the player *owns in the state*, borders are recomputed from
  the current owner map's adjacency, and leader, party and population are passed in from the
  state. It used to count `data/world.json`, which is the 1936 file, so it read `27` and `113`
  on the first frame and on every frame after while the bars showed 19 and 49.
- **Leader and party are state fields** (`leader`, `party`), empty in the 1936 campaign, and the
  card says "not in the data yet". The reason is the data, not a gap in the code: `world.json`
  carries a `leader` for 171 of its 175 countries and it is the modern officeholder (Egypt's is
  Mostafa Madbouly, prime minister from 2018), and it carries a `party` for none of them. A
  wrong-but-plausible name in a 1936 game is worse than an honest gap. Founding fills both.
- **Population is a state field** seeded from the data. The data carries a population per
  country and none per province, so a country that has lost half its provinces still has the
  whole country's figure behind it. Making it fall with the ground needs a province-level count
  the data does not have.
- **The card wraps its content** (`ui.fit_card()`), and so does the picker's right panel
  (`_fit_panel()`), so neither leaves an empty black block under its last line.
- Never invent a value to fill a slot; an empty framed slot is honest.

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
- **Three resources besides gold, kept separate because the co-op mode spends them against
  each other**, all derived from what the map already carries and none invented:
  - **Industrial capacity** accrues at `player value / 20` per month - half the rate of gold,
    so capacity is the scarcer thing and building is the slow decision.
  - **Manpower** is the country's population / 100,000 (Egypt: 1,003), and **army growth draws
    one man per army**: a country whose pool is spent stops growing while a neighbour that
    still has men does not.
  - **Political will** starts at 100, gains 1 when the player takes a province and **loses 2
    when he loses one - including when the AI takes one, which is the case that was missing and
    made the whole mechanic dead.** **A neighbour reads it**: with any will spent, it attacks at
    one lower bar. The first line was "half the starting will", and it was unreachable - a
    passive player loses six provinces in two years, twelve points, not fifty - which is the
    same defect as an AI rule that never fires: **a threshold nobody can reach is not a rule.**
  - They are shown on the country line: `113 value · CAP 0 · MEN 1,003 · WILL 100`. **The
    province count lives in the bottom bar only** - one fact, one place.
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

**And the inverse, learned the hard way: a consequence that fires must be announced, and the
announcement must survive the month it is made in.** The warning that a neighbour had become able
to attack was being generated and then overwritten by the attack itself in the same month, because
the notice band carries one line. **Nothing errored, nothing was missing from the log, and the
player was never told.** So: **a country that has just become able to reach the player is announced
this month and attacks next month** - the announcement gets its own month, not its own line. **Moving the
attack was the fix for this case; the room to be seen is the fix for the class.** A notice that shares a
line with the thing it warns about can still be overwritten by it, so **the announcement must have
somewhere to be seen, not only a month in which to be made.**
- It takes your **weakest** bordering province, and spends 2 army doing it, so one neighbour
  cannot steamroll month after month.
- **Measured, real time, passive player, in a played run:** the warning lands on **6 May 1936**
  and the first attack on **6 Sep 1936**, with Egypt going 27 provinces → 26 and a second
  neighbour following a month later. That is **four months and eight months of game time** from
  the 1 January start - 4:00 and 8:00 at 1x, 48 s and 96 s at 5x - and the dates read a few
  game days after the month turns because the notice stays up for four real seconds and the
  frame is taken inside that window. **Both readings are the same measurement; quote the dates
  to a player and the months to a builder.**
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

**One modal, not one per panel.** The chrome a modal wears - the curtain that dims the map, the
frame, the title, the close button, the scrolling list, and the rect derived from the viewport - lives
once, in `scripts/modal.gd`, and every panel extends it. **Two panels written separately is how the
diplomacy curtain came to dim the map at 2392x1080 and not at 1280x720**; the fix was not to patch one
panel's rect, it was to make there be one rect.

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
- Package `com.instinct.ironborders`, versionCode {{versionCode}}, arm64 release, signed with the keystore
  that is **not in this repo** and must be backed up outside the sandbox.
- Data files are not resources: the export needs `include_filter="data/*"` and every build
  should be checked with `unzip -l`.

---

### 2.10 How a campaign ends — **designed, not built, awaiting his word**

**The game has no result.** It runs until the player stops, so nothing is at stake except the
ground itself. **Every number below is open. None of them is decided and none should be guessed
into code.**

#### 2.10.1 What winning is, and whether it is the same for Egypt as for Germany
**The test is the same for every country; the target is not a number, it is your own start.**
That is the only way one rule can be honest for Egypt (27 provinces, value 113, two real
neighbours with armies) and for Germany (a great power with a dozen borders). A fixed "hold 40
provinces" is either trivial for Germany or impossible for Egypt, and it is the shallow condition
that makes a strategy game feel like a checklist.

**So a campaign is scored on two of the three things the state already tracks, against where the
campaign began:**
- **Ground** - value held now against value held on day one.
- **Consent** - will now against will on day one.
- **Time** is the third, and it is the end date, not a score.

**And the result is a rank, not a threshold: where you finished among every state on the map by
growth in value.** *First guess, not a decision: **the top ten places are a victory.*** A threshold can be reached by accident - take one province in the first month,
sit still for nine years, and "ahead of your start" is true. A rank cannot: it compares you to
what everyone else did with the same years. **That is also the answer to the passive-player
question in 2.10.4.**

*Open: how many places count as a victory, whether rank is by value growth alone or by growth and
consent together, and whether the AI needs to grow among itself for the rank to mean anything in
a long campaign - today it only takes ground from the player.*

#### 2.10.2 What losing is, beyond having no provinces
A country can be cut to a rump here and keep playing, and that is a real state that needs a real
ending. Three ways to lose, and only the first exists today:
- **Conquest** - no provinces. The campaign is over and the result screen says so.
- **Collapse** - will reaches zero and stays there. Will starts at 100, falls 2 for every
  province lost and rises 1 for every province taken, so **it is the one number that records how
  much of the country's consent the war has spent.** At zero the government has lost the country
  and the campaign ends without the last province being taken. *Open, first guess, not a
  decision: **will at zero for six consecutive months** - a month is 60 seconds of game time, so
  that is six minutes at 1x.*

  **Collapse is a churn condition, and the arithmetic is the reason it has to be.** At 2 will per
  province lost, a country needs **50 provinces lost** to collapse on losses alone. The map
  averages about {{per_state}} provinces per state ({{provinces}} across {{countries}}), and Egypt has 27: **ground down
  passively it reaches conquest at will 46 and never collapses at all.** So collapse is not the
  rout, it is the **long war**: will falls 2 per province lost and rises 1 per province taken, so
  a player who trades ground evenly is **1 will down per cycle** - lose two, take one back, net
  one down. **100 will at 1 per cycle is a hundred cycles, which is a decade of attrition**, and
  it is reached by the player who keeps fighting a war he is not winning rather than by the one
  who is simply beaten. The numbers 2 and 1 are already in the game and measured, so this is a
  statement about what they mean, not a new guess. *Open: whether a cycle should cost 1 will or
  more, and whether taking ground should ever restore will above where the campaign began - it is
  clamped at 100 today, so a player who wins ground back cannot bank consent he never lost.*
- **Capitulation** - the capital is lost and value stays below a share of the starting value for
  a sustained period. This is the "losing but not yet dead" state made real: the war is lost while
  provinces remain. *Open, first guess, not a decision: **the capital lost and value below half
  the starting value for twelve consecutive months.***

**A rump is not an ending by itself, and the loop already says why:** every province lost costs
will and nothing restores it except taking ground. A country reduced to five provinces is a
country that must attack to live, which is the game.

#### 2.10.3 Whether losing is done to him or by him
**Both, and the design is incomplete without the second.**
- **Done to him:** conquest and capitulation. These are the neighbours' work.
- **Done by him:** **will is spent by his own aggression.** Today attacking costs gold and army
  and *earns* will; the open proposal is that launching a war costs will as well as earning it
  when it succeeds, so a player who overreaches can lose the country's consent while winning the
  map. That is what makes losing something a player does rather than something that only happens
  to him. *Open: whether aggression costs will at all, and what it costs.*

**Without that, the only way to lose is to be beaten, and a player who is never beaten is playing
a sandbox with a clock.**

#### 2.10.4 What stops a passive player winning
**This is the condition the design has to pass, and it is testable in the existing regression
run.** A passive player must never end in victory. Three things stop it:
- **Ground is not passive.** Value is the ground, and the AI takes ground from a passive player -
  measured: warned at 4 months, first attacked at 8, 27 provinces to 19 in two years. A player who
  does nothing ends *below* his start, so the ground half of 2.10.1 is already out of reach.
- **Consent is not passive either.** Every province lost costs will, and the passive run ends at
  84 from 100.
- **And the result is a rank, not a threshold**, so even a small early gain that is then defended
  for nine years does not read as a victory if everyone else grew more.

**The acceptance tests, in the same form as every other one in this file:**
- **Test one, the passive player.** Run the passive regression to the end date: the result must be
  **defeat or survival, never victory**. If a passive run can end in victory, the condition is
  wrong, not the numbers.
- **Test two, the active player.** An active game that takes ground must be **able** to reach
  victory, or the condition is unreachable and the game has no win.
- **Test three, and it replaces the rank comparison that used to be here.** **The old test said a
  frozen-world rank must be no worse than a moving-world rank, and it cannot mean anything once
  countries can be destroyed:** a frozen world finishes with 143 survivors and a moving one with
  128, so the two ranks are drawn from different populations and the comparison is a living last
  against a dead last. **The replacement is a fact rather than a comparison: a passive player must
  be conquered by the world, and the month is the number.** **It does not matter which country does it** -
  a conquest by a country that is itself about to die still counts, because it happened; the test is that
  standing still is fatal, not that a particular neighbour is the killer. On the shipped rule that month is
  **65**; with the world moving it is **42**, and it is re-measured whenever the AI changes rather
  than assumed to hold.
- **Test four, collapse.** **The passive regression can never produce a collapse** - the passive
  player is conquered first, at will 46, so a collapse assertion hung on that run can never fail
  and proves nothing. Collapse is tested by **a churn script**: a headless run that alternately
  loses and retakes one province, one cycle per month, and must reach will zero inside a stated
  number of months. *First guess, not a decision: the churn script runs 240 months and must
  collapse inside them, which at 1 will per cycle is 100 cycles with room to spare.* **And the
  passive run asserts the opposite, so the two tests pin the rule from both sides:** the passive
  player is conquered, the churning player collapses, and neither reaches zero will by simply
  being attacked.
- **The end date is a parameter, not a constant.** *First guess, not a decision: **1 January
  1946**, ten years from the 1936 start.*
- **How the tests run, because ten years is 7,200 game seconds - two hours at 1x, 24 minutes at
  5x, per run - and a verification cycle has four of them.** None of these tests is played in
  real time. **Every one of them runs through `skip_month()`, which jumps a month instantly: the
  passive regression already covers 36 months in about two seconds, so a 120-month campaign is
  seconds, not hours.** Real time is used only where the thing under test *is* the clock (the
  clock-rate check), and never for a win or lose condition. *The churn script of test four is the
  one piece of harness this needs that does not exist yet, and it is the same shape as the
  existing `skip_month()` runs.*

#### 2.10.5 The result screen, and which ending wins when two of them are true
**Collapse and capitulation overlap, and the overlap needs a rule or the result screen is a race.**
A player can sit at zero will for six months while also being under the capitulation line for
twelve; both conditions are true and only one sentence can be shown.

- **The earliest month wins.** A condition that fired in March is the ending, even if another
  condition becomes true in June.
- **When two fire in the same month, the more concrete one is shown, in this order: conquest,
  then capitulation, then collapse.** The result screen names the most visible fact about the map
  first - the country is gone, then the war is lost, then the country has withdrawn its consent.
  **This is a display rule, not a severity rule:** all three are defeat, and none of them is
  softer than another.

**The screen itself: one sentence naming which result happened and the date, with the numbers
behind it** - value and provinces against the start, will against the start, and the rank. A
campaign that ends without saying why is the same as one that never ended.

**Not in it:** campaigns as goals (§8), historical objectives, and any reward for winning beyond
the result screen. Those are designed elsewhere and stay unbuilt.

### 2.11 Events, and where an annexation row sits

**The table holds 658 events from 1936 onward** - leaders changing on their real dates, countries annexed,
wars starting when they started. **That count is the events lane's, not a measurement: the shipped APK
carries the events as Godot translation resources with the messages hashed, so the build cannot be
re-counted from the artifact.** It is here because a reader of the bible wants to know how much is in
there. **It is not on the install page, where a number nobody can check does not belong.**

**An annex effect moves the provinces of the row's own country, so a row on the annexer runs the map
backwards - and nothing errors.** Twenty-one of the thirty-nine annex rows in the event table sat on
the annexer: **Germany's Anschluss would have moved German ground to Austria.** The row belongs to
the country losing the ground, never the one gaining it.

**This is a rule, not a caution: a row whose effect is annex and whose country is not the victim is a data
error the loader rejects.** Twenty-one of thirty-nine were wrong and nothing errored, so "be careful" is
not a protection and a rejection is. **The loader already refuses a bad id by name and row number; this
is the same rule one level up.**

**Partial annexation takes a province set.** `effect: annex` accepts an optional `effect_provinces`
list. **The entries are province ids from the 1936 map, never names** - names are ambiguous, with two
provinces called Călărași and two called Rezina, and a name-to-id conversion moved the wrong one twice.
**Five historical cases cannot be expressed without it:** the Sudetenland, Memel, Northern
Transylvania, Libya's coastal provinces, and Bessarabia with Northern Bukovina - and **Bessarabia as
a whole-country annex erases Romania in June 1940.** Where the map's provinces straddle the
historical line the rule is **to under-move: a country keeping ground it lost is a smaller lie than
losing ground it kept.**

### 2.12 The month log — built
**The log is not a second system that reports on the game. It is the game's own sentences, kept.** Every
line the player sees in the notice band is appended to a record tagged with the month it happened in, so
the log cannot disagree with the game - it is the same sentence, stored, not a summary written about it.

- The panel is titled **THE WAR SO FAR**, with the line "Every month, newest first. This is the record of
  what the game told you." Newest month first; a month with nothing in it is recorded as **quiet**.
- **Quiet is a claim the build checks.** A month that lost ground is never allowed to read as quiet; a
  recognition must appear in the month it happened; no entry may belong to a month that has not happened
  yet; every finished month must be in the record. Those four are the shipped checks, and they are the
  reason the log can be trusted where a summary could not.
- It survives a reload, and it is **bounded** - the record is capped, so a long campaign cannot grow it
  without limit. The cap is a number in the code rather than a printed one, so it is not stated here;
  the check that the log is bounded is in the build.

### 2.13 The map is painted, and subjects are not the same as sovereigns — built
**A baked artefact and a live rule will disagree, so something has to compare them - and the
comparison has to be able to fail on a map that was never repainted.** `data/map.bin` carries a
colour per province, and those colours were baked when most of the world's provinces were drawn as
sovereign. `paint_all()` repaints all **{{provinces}}** provinces from the data at ready, and
`map_paint_check` fails if any province is still sitting on the baked vertex colour ("nothing is
left on the baked vertex colour", "every province is painted from the data"). The general rule is
worth keeping beyond the map: **if a number or a colour can be baked into an artefact, something must
recompute it from the live data and refuse when the two disagree.**

- **A subject wears its master's colour, at one separation.** The separation is **one number** and
  the lift is arithmetic per colour - the check says so in those words ("the rule is one number and
  the lift is arithmetic"), and it fails when any subject is not at that separation or is identical
  to its master. Where a master has no headroom toward white, the subject takes the separation the
  other way rather than being clamped into a colour nobody chose.
- **The autonomy table lives once**, in `scripts/data/autonomy.gd`, and is read by both the campaign
  and `country_stats.gd`. Its vocabulary, from the build: sovereign, free city (league), de facto
  autonomous, US commonwealth, dominion, condominium, protectorate, mandate, colony, Soviet
  satellite, Soviet dependent, puppet of Japan, US territory.
- **Tribute** is paid in the monthly tick and logged, in the build's own lines: "Tribute to %s: %d
  gold and %d men." and "Tribute from %d subject%s: %d gold and %d men." The two stats are defined in
  the stat registry as *the share of a subject's gold and manpower that goes to its overlord*, and a
  sovereign pays nobody.
- **Only the player's flows are real, and only the player's are logged.** The world has no
  per-country treasury, so a line saying one AI country pays another would be a lie and there is no
  such line. **That is a design decision, not an omission** (his word, 1 January): the books the
  player sees are the player's.
- **A subject does not go to war on its own account.** The refusal is in words - "%s cannot declare
  war: it is %s's subject. %s declares for it." - and a master drags its subjects into its own wars
  in the month the war started. **Participation lives inside the war's own `sides`, so it cannot
  drift**, and `at_war` reads `sides`; it did not before, which meant a country dragged into a war
  was in it while every other system called it at peace. The shipped checks: the subject is in the
  war, the log names master, subject and enemy, and when the master's war ends the subject is out.
- **Call to arms** is the diplomacy screen's second verb, on a subject's row, only while that subject
  is at war, and it costs the subject's goodwill - the build refuses with "refused: its goodwill is
  spent" and the check asserts that a call puts the subject in the war *and costs its goodwill*. The
  control is only on the player's own subjects. **The standing it costs is set in the code and is not
  printed by the build, so it is not stated here.**

### 2.14 Three map modes, and manpower that is produced — built
**The modes are lenses, not states.** Economy paints each province by its value, manpower by the men it
raises, and connections by the fronts the game will actually let two countries attack across. **Switching
a mode changes nothing about the game** - the shipped check hashes the whole state, switches through all
three and back, and fails unless the hash comes out identical. Anything that a mode could alter is a bug
in the mode, not a feature of it.

- **The economy legend states the data instead of pretending to a gradient.** The map has
  **{{values_distinct}} distinct province values**, and two of them cover almost all of it: value 1 on
  **{{value1_count}} provinces ({{value1_share}}%)** and value 8 on **{{value8_count}} ({{value8_share}}%)**.
  A legend that showed a smooth ramp would be lying about a map that is two colours and a scatter.
  Those shares are counted from the shipped `world-1936.json` when this page is published.
- **The manpower mode sums to the gain**, and the check compares its total against the growth the game
  already had, to three decimals. **Nothing was rebalanced to make the mode exist:** the old rule
  `1 + value/100` is exactly one man from the capital province plus one per hundred points of value in
  every province, so province-level manpower reproduces the old numbers per province - the shipped
  measure prints old, new and the ratio country by country.
- **Manpower is produced, not stocked.** Men accrue monthly and return to the pool, so spending them is
  no longer permanent.
- **Connections are drawn as real border runs**, read from `conn_borders.bin` in the artefact
  (**749,032 bytes**), not as lines between capitals. The layer refuses a file with the wrong header
  rather than drawing nonsense from it. The graph is the same border data the AI's attack decision
  reads, so the mode shows the fronts the game will act on - and it names the pairs the graph calls a
  front although they share no border on the ground, rather than hiding them.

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
- **Fixing one symptom of a component is not fixing the component.** The info band ate the
  END TURN touches, so it was made mouse-transparent - and left *drawn*, where it dimmed the
  whole bottom bar for hours. **Ask what else the thing does before calling it fixed.**
- **A check that reads a property back from the thing it just set reports success while the
  screen is wrong.** The frame is the only proof. Screenshot, render or read the pixels.
- **An integer that can exceed 2^53 crosses a serialisation boundary as text, or it is a bug
  waiting for a long enough game.** The generator's position is a 64-bit value and JSON
  numbers are doubles: it came back changed by six after a save, and a replay or a peer would
  have diverged silently. The round trip is checked by **wrecking the world before loading** -
  a round trip that trusts its own write passes a broken save.
- **A measurement can measure the instrument instead of the thing.** Three times in one night:
  a 0.026 that was the ruler and not the map, a tick rounding that moved the difficulty curve
  by three months, and a 2,000-byte "the page rendered" floor that passed a page full of
  literal asterisks where the bold should have been. **When a number matters, ask what would make it move if the thing were fine, and check that too.** A threshold is not a check.
- **Decorative overlays eat touches.** `mouse_filter = 2` on anything laid over a control.
- **The passive measurement is the regression test for anything touching the loop.** Three
  refactors in a row (the tick, the snapshot, the three resources) were proven safe by the same
  check: warned at four months, first attacked at eight, Egypt 27 to 26. **If a change to the
  loop moves that, the change is wrong, not the number.**
- **Reachability is not the same as working.** The AI fired when forced and could never fire in
  a normal game; both facts had to be measured before it was real.
- **Never invent a value to fill the screen.** "not in the data yet" is the honest answer.
- **The old APK is the only copy of the data.** Do not delete `wars-1.13.255.apk`.
- **The keystore is not in the repo and never goes in it.** Losing it means every future build
  is a different app that cannot install over his.
- **Frames go through the parent.** Publishing is the engine lane's; the build crosses as parts
  with every hash checked.

---

## 5. Multiplayer — designed, not built

He asked for multiplayer at 05:01: **"the systems ready for it now, and setup later."** Two modes,
designed by him at 05:25. **No lobby, no transport, no host election, no split UI is built.**

### 5.1 Free-for-all
Each player picks a country and controls it fully, exactly as in solo, against real people.
**Two players minimum; every other country is AI.**

### 5.2 Co-op on one country
Two players run **one** country together, and the mode is built on them having to talk to each
other. **The split is by authority, not by screen:**

- **Military player:** divisions, generals, training new divisions, weapons research, military
  factories and production lines, secret service, fortifications, parties and the divisions
  affecting them, airports and planes and their research, navy. **Plus a system that exists only
  in this mode, still to be designed.**
- **Economy player:** **the only one who can build anything** - if the military player wants
  something built he has to ask him. Infrastructure and production investment, economy
  decisions, railways and supply hubs, hiring advisors, the focus tree, taxes, **the only one
  who can assign research scientists**, can cap or extend the manpower limit, population
  investment, diplomacy but more constrained than the military side. **Plus his own mode-only
  system, still to be designed.**
- **The AI plays against them with different purposes in this mode**, and that is what is meant
  to make it harder than the rest.

### 5.2a The two exclusive systems — designed, to be tuned, nothing built
**No numbers exist for either of these. Bills, build times, capacities and thresholds are all
to be tuned; inventing them now would put guesses in a document whose whole purpose is that
nothing in it is a guess.**

**MILITARY — "Operations".** Not a unit manager: a campaign author. An operation is a named
campaign with a front, an objective, a deadline in months, a **bill** (shells per month,
divisions, trucks, fuel, planes) and a **reserve**. He runs two or three at once. **Every
operation is fully visible to the economy player - bill, deadline, objective - but the economy
player never sees the front: no map, no divisions, no battles, only what an operation asks for
and whether it is being met.** An operation runs whether funded or not; underfunded it stalls
and bleeds, divisions lose strength, the deadline slips, and calling it off costs the ground
taken and the men spent.

**ECONOMY — "The Works".** Not a build menu: a programme. A queue of works - factories,
railways, supply hubs, ports, housing - each with a cost, a build time and an output once
finished, with the order and the share of national effort set by him. **He sees the whole
economy and a live demand register of every operation's bill; he never sees the front.**

**What each of them can see — his correction, 05:32, and it is the better design:**

- **The map is shared. The war and the money are not.**
- **The economy player sees the map exactly as it is today** — the country, the provinces,
  ownership, everything a player sees now. **He does not see divisions, battles, the front
  line, or an attack in progress. He sees the aftermath:** a province is suddenly a different
  colour and the notice says who took it. **He never sees it coming and he never sees why.**
- **The military player sees the whole war** — divisions, battles, the front — **and the
  economy only as a bill and whether it is being met.** He does not see the factories being
  built, the taxes, or what manpower was spent on instead.
- **Both see the country. Neither sees the other's job.** His words: *"Make the economy guy see
  the map normal but doesn't see the fights or anything it just sees the aftermath of an attack
  or whatever."*
- **Why it is designed this way:** a player with no map at all is disorientated; a player with
  the map and no war **watches his country shrink and has to ask why.** That is the
  conversation the mode exists to force, and it produces a decision rather than confusion.
- **The architectural consequence:** visibility is **per-viewer, not global** — the same state
  rendered through two different filters. **Two views of one object is a filter; two copies is
  a desync** — which is another reason the snapshot has to be the single source.

**The interlock, and it is the actual mechanic: both plans draw on the same three finite things -
industrial capacity, manpower and political will.** A factory building tanks is not building
railways. A man in the army is not in a factory. Political will is spent by both sides,
mobilisation on one and taxes and conscription on the other. **Neither plan can be fully
funded. Every yes is a no to something the other player wanted.**

**The AI in this mode does not read their plans, it reads the balance.** Where supply is thin,
where manpower is stretched, where political will is cracking - it attacks there or waits
there. **So if the two players do not talk, the seam opens by itself and the AI finds it. In
solo it fights a country; in co-op it fights the relationship.**

### 5.3 What is built towards it
- **Every command carries its issuer** - `{player, country, kind, args, at}` - and
  `apply_command` **refuses a command the issuer has no authority for**. A UI that hides a
  button is not a permission model: the same command can arrive from a replay, a network peer
  or a bug.
- **The state holds the permission table**: player -> country -> allowed command kinds, saved
  with everything else. **Solo is one player holding every kind on one country; free-for-all is
  N players each holding every kind on their own; co-op is two players holding complementary
  halves of one country.** One table, three contents.
- **The economy player's exclusive build right is the gate that is built and tested**: a
  military player's `build` command is refused and logged, the economy player's is accepted,
  and an unknown player is refused. `tools/perm_check.gd` proves all of it.
- The AI is the server, not a player, so its moves (`ai_take`) are not gated by the table.
- **The three resources the co-op mode spends are in the state**: `cap`, `men` and `will`,
  beside `gold` and `army`, derived from province value and population as described in §2.3,
  saved and restored with everything else, and readable by the AI through `balance()` and
  `weakest()`. **The AI reads them for one thing so far** - the lower bar against a government
  whose will is spent. The rest of what reads the balance is the co-op mode, which is not
  built.

### 5.4 Unresolved
- **"He may attack the government that the players choose but can't change it"** is not clear.
  It is written down as he said it and **nothing is implemented on a guess** - it needs his
  correction before it becomes a mechanic.
- The two mode-only systems (one for each player in co-op) are named but not designed.

## 6. Achievements — designed, not built

**He asked for them at 05:33, at least some in each of the three modes. Ten per mode is the
number he was given; he may change it. Nothing is implemented - no trigger, no UI, no list.**

**The principle, and the reason the three sets are not one list relabelled: each mode's
achievements reward what that mode is actually about. In solo an achievement is about what one
player did; in co-op it is about what two managed between them; in free-for-all it is about
beating a person.**

- **Solo rewards mastering the campaign** - first province taken, a whole country taken, a year
  survived without losing ground, a war won from a starting disadvantage, a country held
  together with political will under 30.
- **Free-for-all rewards beating a person** - first win against a human, a minor power beating a
  major, another player's capital taken, a comeback from losing half your provinces, a win
  against two players fighting you at once.
- **Co-op rewards the communication itself** - a war won where the economy player never refused
  a request; a year with both plans fully funded; a campaign where neither player changed their
  plan mid-war; a province lost and retaken in the same year; a win where the military player
  never asked for more than the economy player could give.

**Two constraints, written down before anyone builds them wrong:**
- **A trigger is evaluated inside the tick, against the state** - never in a UI callback. An
  achievement that only fires while a panel is open is not an achievement.
- **They are deterministic**: the same state and the same seed produce the same unlocks, or two
  players in a co-op game will disagree about what they earned.

**In the state already:** `unlocked` - achievement id to the game time it fired - saved,
restored and snapshotted with everything else, and **empty in every mode until the modes
exist.** Nothing writes to it.

## 7. Routes — designed, not built

**His words, 05:35: "maybe for solo it's about winning with a side route of a country or
reviving a past empire etc."**

**The game has routes.** Each country has the path it historically took and the side routes it
could have taken instead - **the big one being the empire it used to belong to.** Achievements
then hang off the route rather than off a generic win: won as Egypt without restoring anything,
won having restored the Ottoman lands, won as a minor that never formed anything at all.

- **Routes are part of the campaign's data set, not the country's.** A country does not have
  routes; **a country in a campaign does.** His words, 05:39: *"For each campaign each country
  has to have different route based on its events back then so routes shouldn't be identical
  with each campaign."* Egypt's 1936 routes are Ottoman restoration and an Arab union; Egypt in
  1100 is a Fatimid state with entirely different options, and neither of those applies.
- **The state is already shaped for it and must not gain a campaign dimension**: a state knows
  its `campaign_id`, so `routes` keyed by country inside it is campaign-scoped by construction.
  A `campaign -> country -> route` map in the state would carry a dimension that can only ever
  hold one value.
- **The route work doubles as a playability check per era** - the same country can be a strong
  pick in one campaign and a dull one in another, and writing the routes is how that becomes
  visible before anyone plays it.
- **A route is a named goal with conditions, not a scripted sequence.** "Restore the Ottoman
  lands" is a set of provinces to hold and a state to be in, and the game recognises when a
  country has become something it was not.
- **The historical route is always available and is never the interesting one.** The side routes
  are the content.
- **Egypt in 1936 is the worked example**: Ottoman until 1914, so Ottoman restoration is the
  obvious one; an Arab union is another; a Pharaonic revival is the joke route and should exist
  as one. **These are examples of the shape, not a decision** - he is being asked whether he
  wants to name the routes himself or have them worked out.
- **It changes what solo is.** Without routes, solo is "take provinces until you are big". With
  them it is "decide what your country is trying to become", which is a different and better
  game.
- **It gives co-op something to argue about**: two players on one country choose the route
  together, which is the same forced conversation the mode is built on.

**In the state already:** `routes` - country id to route id - saved, restored and snapshotted
with everything else, and **empty: no route exists yet.** No routes, no conditions, no UI.

## 8. Campaigns — designed, not built

**His words, 05:36: "There will be different campaigns too the current one, modern one, WW1,
Napoleonic wars, and 5 other campaigns."** Nine in total. The five others are proposals, not
decisions: Cold War, Crusades, Antiquity, Age of Sail, Industrial Empires.

**The rule: a campaign is data; the engine has no campaign in it.** Map, borders, country data,
unit set, technology, starting state and rules are all content the engine takes as input. Built
that way now, the eighth campaign is a data job; built the other way, every campaign is a fork
of the game and the second one is where that becomes unfixable.

**What exists:** `campaign_id` in the state, `"1936"`, saved and restored with everything else.
**Only 1936 exists. No picker, no second campaign, and no second campaign is to be started
until he says.** Naming what would need to move behind the campaign boundary is the next step
when it is time: the world map, the province values, the populations, the borders.

## 9. Historical and non-historical — designed, not built

**Status on 1 January 2027: the historical side ships.** Events, leaders on their real dates and
annexations through the same operation as a conquest are in the build; **the AI is not, so the world
follows the calendar and does not yet act on its own.** Everything below describes the design.

**His words, 05:40: "the game will either be set to historical game mode where ai attacks based
on history or non historical which is random."**

**Historical mode is countries staying on the route they actually took** - the ones that went
fascist go fascist, the ones that stayed out stay out, the invasions land when they landed.
**Non-historical is them free to take the side routes**, including things that never happened.

- **It is a per-campaign-start choice, not a mid-game toggle.** A game that can flip between
  them is neither, and the AI's decisions become unreviewable.
- **The achievements distinguish the two.** A win in historical mode is a win against what
  actually happened; a win in non-historical is against something that never did. Those are
  different achievements, and the set has to say so or the historical ones mean nothing.
- **Historical mode needs a history to follow** - which countries did what, when. That is
  content, like the routes: a data set per campaign, not code. **Do not invent it**; when it is
  time it is researched the same way the routes are, with sources.

**In the state:** `historical`, false by default, saved with everything else. **Nothing reads
it yet.**

## 10. The 1936 world is a modern map — and a country is a grouping

**His decision, 05:55: "Don't use a modern map on a ww2 campaign."** So the modern political map
is **not acceptable** for the 1936 campaign. The fix is the one below and only that one: **the
4,132 provinces and their internal borders stay exactly as they are** (they are real, and
`map.bin` is not touched), **the countries are regrouped** into whoever held that ground in 1936.
A separate lane is researching the country table - every modern country to its 1936 owner, plus
the dozen places where a 1936 border cuts through a modern one (Alsace, the Sudetenland, eastern
Poland, East Prussia, Memel, the Saar).

**The open decision, and it is his to make: colonies.** Once the colonies sit inside their
metropole (British India inside Britain, French Indochina inside France), **the playable country
count falls from 175 to roughly 60.** Whether that is what he wants - a 1936 world of about sixty
playable states - or whether the colonies stand alone as their own entries, has not been answered.
It changes the feel of the map more than any other single decision in this section, and nothing
should be built on the grouping until it is answered.

**The finding, counted from `data/world.json` (the base map):** 175 countries, **4,132 provinces,
17,908 total value** — and **79 of the 175 entries did not exist as sovereign states in 1936**, while **three
of the biggest 1936 actors do not exist at all**: the USSR, Czechoslovakia and Yugoslavia. The
errors run both ways. This is a fact about the campaign data, not a bug in the engine.

**In the game itself the same three numbers are {{countries}} countries, {{provinces}} provinces and
{{value}} total value**, measured from the shipped build when this page is published - the base map's
{{base_countries}} and {{base_provinces}} above describe the map the 1936 layer was regrouped from, not
the thing you play.

**The rule, decided 05:40: a country is a grouping over provinces, defined by the campaign, not
a fact about the map.**
- **The provinces are the units and they are correct.** `map.bin` is not touched, borders are
  not repainted, nothing is reshaped.
- **The 1936 campaign groups the same provinces into the countries that existed in 1936.**
- **That is the worked example of "a campaign is a data set":** same provinces, same geometry,
  different country list. A second campaign is a different grouping over the same provinces,
  which is why nine campaigns are a data job and not nine forks.

**Counted groupings, for the day it is built** (provinces and total value, counted out of
`world.json`):

- **USSR** - Russia, Kazakhstan, Uzbekistan, Turkmenistan, Kyrgyzstan, Tajikistan, Georgia,
  Armenia, Azerbaijan, Ukraine, Belarus: 267 provinces, value 1,430.
- **Czechoslovakia** - Czechia, Slovakia: 22 provinces, value 138.
- **Yugoslavia** - Serbia, Croatia, Slovenia, Bosnia, Montenegro, Kosovo, North Macedonia:
  province and value counts are the ones the caveat below is about.
- **British India** - India, Pakistan, Bangladesh, Myanmar: 65 provinces, value 479.
- **French Indochina** - Vietnam, Laos, Cambodia: 104 provinces, value 474.
- **Dutch East Indies** - Indonesia: 33 provinces, value 245.
- **Italian Libya** - Libya: 22 provinces, value 157.
- **Palestine mandate** - Israel, Palestine: 8 provinces, value 26.

**Correction, 05:41 — the "scattered ids" alarm was wrong, and the reason is worth keeping.**
A bounding box made Slovenia look like it held provinces across the whole map. It does not:
**190 of Slovenia's 193 provinces are real Slovenian municipalities** (Piran, Šalovci, Lendava,
Kranjska Gora) **inside Slovenia's own box, x 537.6-545.6, y 119.9-123.6**, worth 192 in total.
The same is true of Azerbaijan and the United Kingdom. **The outliers were 2-3 provinces per
country sitting at exactly (0, 0)** — placeholders with no coordinates.

**What is actually there:** 22 provinces map-wide at exactly (0, 0), every one of them value 1,
including unnamed islands (Paracel Islands, Tokelau, Annobón). **Harmless, and not a bucket.**

**What is actually worth knowing for the regrouping: province granularity is wildly uneven.**
Slovenia has 190 provinces worth 192 in total; Croatia 21; Czechia 14; Egypt 27 worth 113. **So
a country's weight is its value, not its province count** — grouping or balancing by province
count would misjudge almost every country on the map.

**Nothing is genuinely unassignable.** Every ambiguous entry has a 1936 owner: Taiwan was
Japanese, Greenland Danish, Puerto Rico and the Falklands British and American, New Caledonia
French, Cyprus British, Spanish Sahara Spanish, Kosovo Yugoslav. **The work is a mapping, not a
judgement call per province.**


**Where the map comes from, and what checks it.** **OpenHistoricalMap is the ship-from source and
CShapes is the cross-check.** 1936: **{{verified}} provinces verified**, {{straddles}} straddling a
border, {{no_geometry}} with no geometry, and **{{both}} of the {{provinces}} shipped provinces confirmed by both datasets** - so
"verified against a boundary source" means a second dataset answered, not a person squinting at a map. 1914: 63 of 63
on a control test where CShapes failed 6 of 50. **OHM wins because it answers in the language of the
country as it was** - Österreich-Ungarn, Российская империя, دولتْ علیّه عثمانیّه - and **a checker
that read "fail" until it read the script would have thrown away a perfect result.**

## 11. Routes data — researched, in `docs/ROUTES.md`, not implemented

**The route content is a separate file, `docs/ROUTES.md` (239 KB), because it would make this
bible unreadable. The bible references it; it is the source of truth for the 1936 country list
as well as the routes.**

- **Coverage: 77 countries, 227 routes, 296 named people.** Every sovereign actor of 1936 that
  could be sourced, from the great powers to the microstates. Colonies, dependencies and puppet
  states are listed at the end and get no country entry.
- **Structure: campaign -> country -> routes**, one fenced yaml block per country, so another
  era slots in under its own `## CAMPAIGN` heading without a reformat. **Routes belong to a
  campaign, not to a country** - §7.
- **The four ids the regrouping has to create are exactly the four that do not exist on the
  map:** `SOVIET_UNION`, `CZECHOSLOVAKIA`, `PALESTINE`, `YUGOSLAVIA`. This file is the source of
  truth for the country list as well as for the routes.
- **Every source is Wikipedia** (297 source lines, one not on wikipedia.org). That is checkable
  and it is acceptable for a game, but **it is a single point of failure: the evidence is one
  encyclopedia's summary of each life, not a primary record.**
- **The file states its own rule and it is the right one:** nobody leads a route unless they
  were alive in 1936 and could plausibly hold that position by the time the route is achieved.
  **Checked at 05:43: no person in the file died before 1936, and all 17 born in 1906 or later
  carry the reason they still qualify** (Nasser and Sadat as eighteen-year-old cadets, Otto von
  Habsburg at twenty-four, Ghazi as a reigning king). Where nobody passes, the route carries a
  `people_gap:` line instead of a name - 18 of those. **An empty field is honest; a wrong name
  is not.**
- **Not written: the colonial routes.** British India, the Dutch East Indies, French Indochina,
  Algeria, Tunisia, Morocco and the African colonies were possessions, and their independence
  movements belong on the coloniser's entry. That is the next research piece.
- **Nothing is implemented.** `routes` in the state stays empty; no conditions, no flags, no UI.

## 12. Open questions and work not done

- **Peace is a negotiation, and it currently costs the player nothing to abandon a war.** The enemy
  decides on who is ahead, so a winner is refused and a loser is taken - that is the right shape, and
  it means you cannot bank a conquest and walk away, and cannot be trapped in a war you are losing.
  **The gap is on the other side: suing for peace spends nothing beyond the ground already lost and
  is remembered by nobody, so starting a war is cheap.** Whether abandoning a war should carry a
  standing cost is his call and is not decided here.
- **The milestone is `0.0.1.0`: the main solo game playable.** His words, 05:57: *"start updating
  the game now till we reach our goal 0.0.1.0 where the main solo game starts to be playable"*.
  Five things, in this order, and nothing else until they are done:
  1. **The 1936 map** - the country regrouping in §10, applied against the province ids once the
     research lane's table lands. Nothing else on this list is worth much on a modern map.
  2. **A campaign that ends** - win and lose conditions, so a game has a result instead of
     running until the player stops. **Designed in §2.10 and waiting on his word:** three ways to
     lose (conquest, collapse on will, capitulation after losing the capital), three results at
     the end (victory, survival, defeat) and a result screen that says which and why. The
     numbers in it are open on purpose. This is the biggest thing missing.
  3. **The screen holding** - cards, labels and bars all reading the state. Mostly done; the
     country card and the map names are in the build.
  4. **Save and load through the menu, checked properly** - with a check that can fail, proven by
     making it fail. The `snapshot()` bug meant no save check in this build could have caught a
     bad restore until it was found.
  5. **The AI** - it attacks, it takes ground, and it reacts to what the player does rather than
     only to what it was given at the start.
  **Not in `0.0.1.0`:** multiplayer, Founding, achievements, any campaign other than 1936, and
  the routes. Those stay designed. They are not to be built because they are more interesting
  than win conditions.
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
  `apply_command`. **The card and the bars now read one object**: every number they show is a
  property view over `state`, so what the save writes and what the screen shows cannot drift -
  which is exactly the bug that had the country card frozen at 27 / 113 while the bars said 19
  and 49. `snapshot()` returns a deep copy, not the live dictionary, so a snapshot handed out
  is still a snapshot after the next action. A month is 240 ticks, and 240 x (1/240) does not land on 1.0 in binary, so the
  income and army fractions are banked with a tolerance - without it the player's army arrives
  a month late and the AI's edge opens a month early, which moves the whole squeeze.
  (This was caught by re-measuring: the tick refactor moved the warning from 4 months to 1 and
  the attack from 8 to 4 until the tolerance was added.) — `apply_command(cmd)` in
  `scripts/campaign.gd` consumes `recruit`, `fortify`, `attack`, `ai_take` and `speed`, each
  carrying the game time it was issued at, and no button handler writes state any more. **The
  fixed tick and the single snapshot are not done**: the clock is a per-frame accumulator and
  the attack roll is seeded from the date rather than from a generator held in the state.
- **An instrument that cannot report the fault it is pointed at has happened three times in this
  build, and each one is worth remembering by name.**
  - **The apron artefact (0.026):** a measurement that read the instrument rather than the thing.
  - **The tick rounding:** a month is 240 ticks and 240 x (1/240) does not land on 1.0 in binary,
    so the fractions were banked with a tolerance; without it the warning moved from 4 months to
    1 and the attack from 8 to 4.
  - **`snapshot()` returned the live state dictionary.** Anything holding a "snapshot" was
    holding the running campaign, so the next action changed it and restoring it restored
    nothing. **Every save and load check written against it was checking something that could
    not fail.** `snap_check` happened to call `.duplicate(true)` on the result, which is the only
    reason it kept passing; the check written for the country card did not duplicate and caught
    the bug. `snapshot()` returns a deep copy now, and `snap_check` proves both directions: the
    snapshot does not change when the state does, and the comparison does report a difference
    when there is one.
- **Leader and party are state fields and they are empty** until there is 1936 data for them:
  the data's leader is the modern officeholder (171 of 175 countries) and it has no party for
  any country. See 2.2.
- **The picker's National Spirit slots are empty**, and there is no ideology or government data.
- **Nothing has been verified by the playtester since the three defects** were fixed, and no
  build has the clock in it.
- **A month at 1x is 60 seconds.** If that reads as slow in the hand, the number to change is
  `MONTH_SECONDS`; the rule itself does not depend on it.

## 13. Founding — designed, not built

**He specced this on 1 January 2027, after the real-time build went out. Working name
`Founding`. Recorded here as a mode; nothing is built from it, and there are no numbers in it
because none have been decided.**

The other modes start you as a country that exists. **Founding starts you as a country that
did not.** You take ground from states that already hold it, and the whole mode is the price
of that.

### 13.1 The claim clock
- You take **ten provinces in total**, from countries that already hold them.
- **Three at most from any one country**, across however many countries the ten come from.
- **One at most from a country that holds three provinces or fewer.**
- **Never a country's last province.** No donor is ever erased at the start, so **every claimant
  is a state that still exists, with an army still in the field** - which is what makes a claim
  something to answer rather than a ghost.
- **A one-province state cannot be taken from at all**, and a two-province state gives at most
  one. That is deliberate: **the map can never lose a country before the campaign begins.**
- **The ten can come from as few as four countries or as many as ten**, and **every country you
  take from becomes a claimant.** So spreading the pick is a real trade - a better shape for
  your borders, at the cost of more states holding a claim on you from the first day.
- **Those countries do not declare war.** They hold a **claim**, and they treat your ground as
  their territory until they lift it.
- A claim ends one of three ways:
  1. **They lift it** — relations above a threshold, held over time. *First guess, not a decision:
     **standing 25 held for twelve months, per claimant, and it resets the month it drops below.***
  2. **You buy it** — concessions that cost something permanent.
  3. **You fight them** — the claim becomes conquest, and everyone remembers you did it that
     way.
- **The mode's centre is that the quick way to secure your borders is the way to lose your
  seat at the table.** The claim clock is the pressure; recognition is the prize.

### 13.1a Where you come from - Rebellion or Out of nowhere
**Both keep every claim.** The difference is what you start with and what is already happening
to you.

- **Rebellion** - you broke away from a state that is now trying to take you back. **You start
  at war with your parent, not merely claimed by it**, and its allies can join. In exchange the
  **Army ministry starts half built**, you have militia that can actually fight, and some of the
  old administration came with you.
- **Out of nowhere** - nobody is shooting at you; every claimant holds a claim and nothing more.
  In exchange **all six institutions start at zero, there is no army at all, and there is no
  administration past the capital.**

**Neither is easier. They fail differently, and that is the point** - one is a war you are
already in with a state to spend, the other is a peace you have to survive while you build one.

### 13.1b The selection screen prices the choice - designed, not built
**The screen has to price the pick before he commits**, or ten provinces is a guess and the
difficulty is discovered twenty minutes in. On every province clicked it should show:

- **how many claimants that province creates** - one per country you take from, so the count is
  a running total as the pick grows;
- **which organisations that position unlocks or locks out**, since 13.5 is decided by where the
  ten provinces are;
- **what share of that country is being taken**, because one of three provinces is a different
  act from one of forty.

Nothing of this is built. It is written here so the picker is designed with the mode rather than
after it.

### 13.2 The recognition cascade
Three states, and you start in the worst.

- **Unrecognised** — no treaties, no alliances, and trade only through middlemen, at a markup.
- **Recognised** — the normal game.
- **Recognised as a terrorist organisation** — what early aggression earns you. It **cascades**:
  once two or three countries say it, the rest follow. **A terrorist "state" can be attacked by
  anyone with no penalty and can join nothing.**

### 13.2a The diplomacy screen — built
**Standing is the currency, and gold is how you buy it.** The screen exists in the shipped build:
a country search, a panel for the country you picked, and one action that matters to a founded
state, **GIFT**. Its own line, printed by the build, is:

> "%d gold in hand. A gift of %d gold raises standing, and standing is what makes a country
> recognise you."

- **One gift per country per month.** The button is enabled only when you can afford it and that
  country has not already had your gift this month; the build's own check asserts both ("the gift
  costs its price and buys its standing", "one gift per country per month").
- **What standing buys, in the build's own numbers:** an alliance needs **40** standing, an ally
  answers a call at **25**, and a concession buys **15** standing once a year.
- **What standing feeds:** recognition. **Eight recognitions** lifts the claims on the ground you
  founded on; with fewer, the clock lifts them at **24 months**. A founded country starts
  unrecognised, and an unrecognised state trades at **0.6**.
- **The one gap, stated rather than filled:** the gift's price and the standing a gift buys are
  format slots in the shipped text, not printed numbers, so this section does not state them. They
  are set in the code. If they are to appear here, either the build prints them or they are recorded
  as design choices with his word behind them - a number in this document that nobody can check
  against the build is exactly the fault this file exists to avoid.

### 13.3 The exclusive system — state-building
Six institutions, **each starting at nothing** - **except where the origin in 13.1a says
otherwise, and the one exception is Rebellion, whose Army ministry starts half built.** Read
13.1a as the only thing that can change a starting institution; with no exception, all six start
at nothing. Each has a cost to build and an upkeep once
built. **You cannot afford six early, so the first years of every campaign are choosing which
three.** What each one's absence costs you:

- **Treasury** - no taxation without it.
- **Central bank** - no currency.
- **Army ministry** - no standing army, only militias that cannot leave your provinces.
- **Civil service** - no administration past your capital.
- **Foreign ministry** - no recognition process at all.
- **Judiciary** - no legitimacy, and claims get re-litigated.

### 13.4 Focus trees, flag, leader
**These three are small decisions waiting on the rest of the mode, not systems of the weight of
13.1 to 13.3.** They are written down so they are not lost, and each one is a choice that gets
made once the claim clock, the recognition cascade and the institutions exist to hang them on -
a tree is only a character if the state behind it has something to spend. Nothing here is
sized, costed or sequenced yet.

- **Focus trees are ideology-based, not historical**, because you have no history. Socialist is
  land and industry; nationalist is the nation and the border; liberal is the constitution and
  the vote. **The tree is your country's character, not its events.**
- **Flag editor** from parts.
- **The leader is either fictional, or a real person alive at the campaign date who held no
  office**, characterised by what they actually were.

### 13.5 Organisations are geography-gated
**Where you put your ten provinces decides which doors exist.** NATO needs Europe or North
America; the African Union needs Africa; the Arab League needs Arab states; the UN needs
recognition first.

### 13.6 Open questions
- **The claim threshold and the clock**: how long "held over time" is, and what relations are
  measured against. Nothing decided.
- **What a concession costs** and whether any of them can be taken back.
- **The cascade rule**: whether two or three is the trigger, whether a great power's
  recognition outweighs several small ones, and whether a terrorist designation can ever be
  lifted.
- **The six institutions' costs and upkeeps**, and whether upkeep scales with ground held.
- **Whether the ten provinces can be taken from anywhere, must be contiguous, or must be
  within one region. This one is load-bearing, not cosmetic:** if a player may scatter ten
  provinces across four continents, they can collect every organisation the geography gate is
  meant to ration (NATO, the African Union, the Arab League) in the first years, and the gate
  that 13.5 rests on stops being a gate. The answer decides whether the mode is "a new country"
  or "a new empire", and it has to be decided before any of 13.5 is built.
- **Whether an untouchable one-province state leaves holes a player cannot found next to** -
  the rule that keeps the map from losing a country before the campaign begins also puts a
  one-province state inside a region where a new country cannot take ground. Whether that is a
  harmless detail or a map a player keeps bumping into has not been played.
- **What the 1936 map does with a state that never existed**: the map colours provinces by
  owner, so a founded country needs a colour and a name that the data does not hold.
- **How Founding interacts with the campaign and historical modes**, which start you as an
  existing country.
### 13.7 The capital tap, and the order things are decided in

**The capital tap defines the country: the province tapped plus the nine nearest by adjacency.** So
**the first gesture decides who you are seceding from, which ten provinces you owe, and what route
you can run** - which is why it is one gesture rather than a form. **The ladder out of the founding
state is four rungs, and each rung is a situation, not a number.**

**The claim clock is the world's patience rather than the player's** (§13.1 has the standing and the
reset); it stops on recognition, not on losing ground. **And the flag and the name come after the claim**, because a flag with no country
under it is decoration.

## 14. What went wrong, and why it looked right

**Every entry below was found by a test that could go red, or by a number that was impossible. None
of them errored.**

- **A revenger archetype issued zero orders in ten years** while its distribution test passed - the
  test measured what it was dealt, not what it did with it.
- **A tempo cap let the great powers take every slot** and starved a hundred countries: a global
  budget spent by whoever is fastest is not a cap on anyone in particular.
- **A warning was overwritten by its own attack** in the same month, because one band carries one
  line.
- **Twenty-one annex rows sat on the annexer**, so the effect would have moved the wrong country's
  ground.
- **Two provinces are called Călărași**, one Moldovan and one Romanian, and a name-to-id conversion
  moves the wrong one of them. **This is the odd one out: the six above it are instruments that lied, and
  this is a case with no instrument at all.**
- **A harness's copy of the game's own rank rule disagreed with the game**, so it tested a rule the
  game did not use.
- **A border-index test went red on a correct index** because the test double-counted.

**The point of the section: every one of these looked like success.** A passing test, a plausible
number, a log with no errors - and the game was wrong underneath it. **The instrument is the first
suspect, not the last.** The Călărași row is the argument for building an instrument; the six above it
are the argument for not trusting one blindly.

**And the rule that came out of tonight: the number that matters gets read from the artifact at the
moment it is needed, not carried in a message.** The country count went wrong twice that way - one stale
copy of the world file reached two lanes and a wrong count reached a third, all from the same pre-patch
copy - and the fix was not a correction, it was reading the count off the shipped file instead of off the
message that carried it. **A count that is absent is honest; a count that is stale looks like a fact.**
