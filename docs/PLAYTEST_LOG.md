# Playtest log

## 2026-12-02: hex test, first checks (Claude, not on the PC)
- Build: `scenes/hex/HexTest.tscn` at the 12/2 commit, Godot 4.7.2 Linux, off-screen with simulated key presses and clicks.
- Played: tongue-pulled Rats x3 and swallowed them (+2 rat meals), grew a root, budded a blank, fed it twice (Brute). Roaches and rats then attacked the Brute as their arrows said. Passing every turn after that lost on turn 11 with one root chewed through.
- Bots (headless): doing nothing loses on turn 7; bite and swallow only loses on turn 13; hunt + feed + plant wins on turn 15 at 10/10 HP, so a careful player may find it easy. Tune in `data/hex_test.json` after Will's first run.
- Not yet checked: a run on Will's PC, and how it feels to a person.

One entry per test session. For outside players, record what they **did** (confusion, boredom, restarts), not just what they said.

---

## 2026-12-01: Claude tests the untested 11/30 build (week 1)
**Build:** `baseline-2026-12-01` (still the Magical Gardener prototype: Will as hero, Grove Heart).
**How:** Godot 4.7.2 editor, F5, embedded game window. One minor surge started with Ctrl+F10 (3 waves, 15 rats + 1 armored roach).

### Works
| Feature | Result |
|---|---|
| Planting from the hotbar (keys 1–6 and clicking slots) | ✅ Ghost + range ring, cost deducted, "(sprouting)" label, unaffordable slots grey out |
| Creep Bloom | ✅ Placed inside creep, creep spreads (message "A Creep Bloom spreads the garden.") |
| Plant menu | ✅ Upgrade (shows cost, greys out when unaffordable), **Move** works, **Uproot** refunds 50% (+13 for a 25-cost cactus) |
| Grove Heart menu | ✅ Mutate / Breed (disabled) / Graft |
| Auto Seed Shot | ✅ Will auto-targets and shoots vermin in range; killed an Armored Roach without input |
| Defenders | ✅ Needle Spitter killed rats ("absorbed flesh: +1 Biomass") |
| Pathfinding | ✅ Rats and roaches reached the garden from **both** sides; none seen stuck. Click-to-walk fine |
| Surge flow | ✅ 3 waves → Surge Report → Collect |
| Errors | ✅ No runtime errors. 13 GDScript **warnings** (shadowed variables, an unused parameter, an integer division) to clean up later |

### Problems found (ranked)
1. **The creep (Albie's territory) is invisible in normal play.** It only shows while placing a plant. This breaks pillar 2 ("your territory is your body"): it should always be visible, subtly.
2. **The visible creep is bigger than the plantable area.** Clicking just inside the visible edge is refused ("Plant inside the glowing garden zone"). The patch is drawn at about 2.3× the creep radius; art and rules must match.
3. **Root severing makes plants go "inactive" in confusing ways.** A vermin bit the Creep Bloom's root, and a Cactus Brute standing right next to the Heart went dark and stopped fighting. The fix lives in "Garden Edit, tool 3". This old network system should be cut or made obvious (scope freeze).
4. **Vermin are hard to see.** Rats are tiny at game scale (36 px at 1080p) and blend into the floor. They need a bigger size, an outline or a contrast boost (also an art-direction-B rule).
5. **The ghost of a ground plant is hard to see** over the vines (only the ring reads). It needs a stronger tint or an outline.
6. **Old systems still show up:** Nature currency, Nature in upgrade costs, F7–F9 spells, and a Surge Report listing graft parts, materials and "Garden Edit". These come out in the scope freeze / Biomass-only work.
7. Grove Heart menu panel has empty space under its buttons (layout).
8. Placement mode ends after each plant. Consider keeping the seed selected (TD convention) or Shift to repeat.

### Not checked yet
- Seams across the whole B1F and B2F (the section played looked clean).
- Heart pulse reduction (looks calm, not measured).
- Floor travel / boss after these changes (tested before 11/30).

---

## 2026-12-01 (later): Claude tests the scope freeze
**Change:** `data/scope.json` switches off six parked systems (`scripts/data/scope.gd` reads it).

| Check | Result |
|---|---|
| Game starts, no errors | ✅ 0 errors; F7–F9 slots are now empty (spells off) |
| E (Garden Edit Mode), L (Root Nursery) | ✅ Nothing opens |
| Grove Heart menu | ✅ Just "HP · the heart of the garden: keep it alive", no Mutate/Breed/Graft; the empty space is gone too |
| Root severing | ✅ A full surge with a Creep Bloom root: the root stayed green, no "Roots severed" in the report |
| Stairs to B2F (parked) | ⚠️ **Not verified:** Will couldn't walk into the stairwell at all (click-to-move does nothing there; WASD stops at the railing). Travel is parked anyway, but this looks like a **regression from the 11/30 pathfinding / walk-area clamp**; it may be the same thing that blocks vermin on the east side. Logged for the walk-area pass |

New problem to add to the list:
9. **The stairwell on B1F is only passable along a thin strip at its front edge.** The stairwell itself isn't walkable, so click-to-move into it does nothing; with the arrow keys you must hug the front edge to get past. That strip is also where the stairs "exit" triggers.

---

## 2026-12-01 (later): baseline playthrough, new game → Rat King, no debug keys
**Build:** after the scope freeze (commit `c5cb232`). Player: Claude, using mouse/WASD/Tab only.
**Timelapse:** `screenshots/baseline_2026-12-01_timelapse.mp4` on Will's PC (27 screenshots, not a real-time video).

### What happened
| Time | Event |
|---|---|
| 0:00 | Start: 60 Biomass. Planted a Cactus Brute + Needle Spitter by the Heart (13 Biomass left) |
| 0:20–2:00 | Walked east past the stairwell (front-edge strip) to the east nest |
| 2:00–2:25 | Tab → Will shot the east nest (400 HP) for ~45 s, standing still |
| 2:25–3:30 | Walked all the way west (about 40 s of walking) |
| 3:30–4:30 | West nest destroyed → lair opens, Rat King HP bar appears |
| 4:30–5:30 | Walked east to the lair (about 50 s of walking) |
| 5:30–6:15 | **Rat King fight 1:** 500 → 235, Will knocked out, wakes at the Heart |
| 6:15–7:00 | Walked back; **fight 2:** 235 → 32, knocked out again |
| 7:00–7:55 | Walked back; **fight 3:** Rat King dies. **Run over at ~7:55** |

### Findings
- **No surge ever happened.** The first surge is timed at 12:15, longer than the whole run, so the planted defenders never fought. In this build the tower defense and the boss path don't meet at all.
- **About half the run is walking** the long tunnel back and forth (east nest → west nest → east lair, ×3 after knockouts).
- **Killing a nest = ~45 s of standing still** watching auto-shots. This is the passive-play risk, measured.
- **The Rat King is won by attrition:** he doesn't heal, so dying twice and walking back still wins. Death costs only walking time; no tension.
- 7–10 min target: met by accident, for the wrong reasons (walking + attrition, not pressure + choices).
- **For the Albie rework:** rooted hero + nests that must be reached by *spreading* + surges that start early would fix most of this at once (the plan's week-2 items).

---

## 2026-12-01 (later): Biomass-only economy
| Check | Result |
|---|---|
| Resource panel | ✅ Only Biomass shows (Nature and materials hidden). The panel frame is still sized for 3 rows (cosmetic) |
| Planting | ✅ Costs Biomass only; slot tooltips show no Nature |
| Upgrade | ✅ "Upgrade → Mature: 30 Biomass" works; next shows "Evolved: 60 Biomass" |
| Surge Report | ✅ Rewards show "+25 Biomass · +40 XP"; no Nature, materials or graft part lines |
| Errors | ✅ 0 |

New nits:
10. Uproot refunds half of the **planting** cost only (+13), not the upgrade money spent on that bud.
11. The plant menu keeps its old (taller) size when reopened after an upgrade, leaving empty space.

## 2026-12-01 (later): Albie mode (the Heart becomes rooted Albie)
**How:** F5, one minor surge started with Ctrl+F10 (3 waves) and a second one, two seedlings planted next to Albie (Cactus Brute, Needle Spitter), F11 to hurt him on purpose.

| Check | Result |
|---|---|
| Albie on screen | ✅ Placeholder sprite (cut from the concept sheet) stands on the Heart's spot; the old Heart model is hidden |
| Rooted | ✅ He never moves; clicks no longer walk him |
| Camera | ✅ A/D pan along the tunnel; Space snaps back to Albie (first try failed: fixed, see below) |
| Auto seed-spit | ✅ Fires from his mouth and he turns to face the target (lunge pose plays on each spit) |
| HUD | ✅ "Albie Lv 1", HP bar = the Heart's HP (300/300 → 262/300 after F11), Albie portrait |
| Albie menu | ✅ Click him: "Albie · HP 300 / 300 · rooted here: keep him fed and alive" |
| Getting hurt | ✅ Red damage number + recoil pose on each hit (added in this task; the hidden Heart gave no feedback before) |
| Vermin | ✅ Ignore Albie's body and go for buds in range, then the Heart (= Albie) |
| Errors | ✅ 0 errors, 0 warnings |

Fixed during the test:
- Space did not recentre: a quick tap fell between frames and a focused hotbar button can swallow Space. Now caught in `_input`.

New problems:
12. With two seedlings beside him, Albie wiped both minor surges before a single rat touched him. Fine for now; surge pressure gets tuned once enemy jobs exist (rats → Albie).
13. The SP bar is still shown though Albie has no spells yet. Keep it if Big Bite / Tongue Grab use SP; hide it otherwise.
14. The lunge pose plays on every seed spit. It reads as a bite; revisit when Big Bite gets its own animation.
15. Albie can't reach the nests and the Rat King stays in its lair, so a run can't be finished in Albie mode yet. Planned: nests claim ground + Albie spreads to them; the boss comes to Albie.

## 2026-12-01 (later): enemy jobs, nests claim ground, the Rat King comes to Albie
**How:** F5, debug Biomass (Shift+F10), two minor surges (Ctrl+F10), the west nest killed by buds, the east one with Ctrl+N, then the Rat King fight. A second run checked the fixes.

| Check | Result |
|---|---|
| New layout | ✅ West nest one screen west of Albie (~36 m), east nest past the stairs (~52 m), lair right after it; the floor is 8 copies long |
| Spreading | ✅ 4 Creep Blooms (8 m each, 48 Biomass) reached the west nest |
| Killing a nest with buds | ✅ 3 Acid Vats + a Needle Spitter melted it (400 → 0 in ~50 s) once the last vat stood within range |
| Nest bounty + claimed ground | ✅ "+40 Biomass", +60 XP (Albie levelled up), creep now covers the old nest; the next nest's vermin still come |
| Rats → Albie | ✅ Ran past a Needle Spitter and bit Albie |
| Roaches → buds | ✅ Killed the Needle Spitter, then walked off west toward the Acid Vats (nearest buds) |
| Gnats → Creep Blooms | ✅ Flew past rats and buds to the far east bloom and ate it ("Gnats ate a Creep Bloom!") |
| Rat King | ✅ Lair opens when both nests are gone; it marches ~80 m to Albie, stops for a Cactus Brute in its way, calls rats, goes berserk at half HP, and can be killed ("The Sewer Tunnels are Albie's.") |
| Albie down | ✅ At 0 HP he stops spitting; healed (Shift+F11) he fights again |
| Errors | ✅ 0 errors, 0 warnings |

Fixed during the test:
- The Rat King stopped 2.1 m away, out of the Cactus Brute's 1.6 m reach, so blockers never hurt it. Boss reach is now 1.5 m (`data/vermin.json`).
- At 0 HP Albie kept spitting seeds. He now stops while down.
- Level-ups still said "Will reached Lv N!"; now "Albie".

New problems:
16. **Surge pacing:** the first surge comes after 10–15 minutes, longer than the whole layer should last. Needs the 3-surge pacing (next task candidate).
17. ~~**Albie down = stuck**~~ Fixed 12/1 by regrow on death.
18. The first buds landed ~7 m from the nest, just out of range, and nothing told me. A hint when a bud can reach the nest would help (parking lot).
19. With only debug kills (Ctrl+N), the claimed ground links back to the nearest creep however far, drawing a long faint root line along the floor. In normal play the link is short.
20. Test 1: the Rat King (500 HP) killed Albie (300 HP) with only 2 seedlings near him. Boss balance needs the real buds + Big Bite.
21. Buds hanging off a dead Albie show "(inactive)". Expected for now.

## 2026-12-01 (later): surge pacing (no debug keys until surge 4)
**How:** a fresh run with no debug Biomass. I planted a Cactus Brute and a Needle Spitter at the start, an Acid Vat after surge 1, and a Creep Bloom plus a second Needle Spitter after surge 2. I didn't spread toward the nests. Ctrl+F11 skipped the last calm to check overtime.

| Time | What happened |
|---|---|
| 0:00 | "Next surge in 1:00" |
| 0:45 | Warning: "Surge in 0:15: the nests are stirring!" |
| 1:00 → 1:55 | **Surge 1/3**: 12 rats. +25 Biomass |
| 1:55 | Report open: the countdown holds ("held") until Collect |
| 2:50 → 4:10 | **Surge 2/3**: 13 rats, 3 roaches (they chewed the Cactus Brute to 42/200). +30 Biomass |
| 5:05 → 6:05 | **Surge 3/3**: 16 rats, 3 roaches, gnats (the Needle Spitters shot the gnats down before they reached the bloom) |
| ~6:45 | **Surge 4 (overtime)**: 35% bigger; rats and a gnat from both nests |
| — | 0 errors, 0 warnings; report reads "Surge N · 3 waves / Albie held! Every vermin was eaten." |

New problems:
22. **Turtling is too safe through surge 3:** with 5 buds around him and no spreading, Albie never dropped below 294/300. Pressure only comes from overtime growth. Revisit surge sizes once Big Bite and mutations exist (they add power too); the numbers are in `data/surges.json`.
23. Two placements failed next to existing buds and the message said "Plant inside the glowing garden zone" even where the creep showed. The spacing rule may be reporting the wrong reason.

## 2026-12-01 (later): regrow on death
**How:** F5; changed the run first (+50 Biomass, a Cactus Brute, both nests destroyed with Ctrl+N, Albie to Lv 2, the Rat King out); killed Albie with F11. Second death mid-surge (Ctrl+F10, then F11). Then two fresh sessions (F8, F5).

| Check | Result |
|---|---|
| Regrow moment | ✅ The game pauses and fades to dark: "Albie withers." / "Germination attempt #2." (~3 s), then a fresh run fades in |
| Fresh run | ✅ Lv 1, 300/300 HP, 60 Biomass, no buds, both nests back, no Rat King, "Next surge in 1:00" |
| Death mid-surge | ✅ No "overrun" report and no revive; straight to the regrow moment |
| Feed line | ✅ "Germination attempt #3." at the start of the new run |
| Counter persists | ✅ Next session showed #4, the one after #5 (saved in `user://albie_runs.json`) |
| Errors | ✅ 0 errors, 0 warnings |

Notes:
- The soft-lock from problem 17 is gone: a dead Albie always regrows.
- Every launch counts as a new attempt (it's "runs started", not "deaths"). Fine for now; the Seed Archive may want deaths separately.
- The screenshot key (Ctrl+J) doesn't fire during the regrow moment because the game is paused.

## 2026-12-01 (later): Big Bite + Tongue Grab
**How:** F5; Q with nothing near; a surge; then Ctrl+N so the Rat King walked up with its brood.

| Check | Result |
|---|---|
| Ability slots | ✅ Q "Big Bite" and E "Tongue Grab" left of the hotbar; the cooldown shades the slot and counts down (e.g. 3.8) |
| Nothing near | ✅ Q: "Nothing in reach" + a 3.2 m ring at Albie's feet; E: "Nothing in range" + a 10 m ring |
| Tongue Grab | ✅ A pink tongue shoots from his mouth, latches a rat, drags it in front of him; it shows "stunned" |
| Big Bite | ✅ Lunge + spark + small camera shake; killed the grabbed rat: "CHOMP! +3" (Biomass) |
| Rat King | ✅ Tongue: "Too heavy to pull!" (no cooldown spent); bites took it from ~370 to 298 and lower |
| After regrow | ✅ The slots come back with the fresh run |
| Errors | ✅ 0 errors, 0 warnings |

Findings:
24. In a normal surge Albie's automatic seed spit kills most rats before they come within 10 m, so Tongue Grab rarely has a target. The abilities shine on bigger targets (roaches, the Rat King, its brood). Consider a longer tongue, or weaker auto-spit, in the balance pass.
25. Albie alone (no buds) still loses to the Rat King even with Big Bite. Intended: the boss is a bud + bite fight. Recheck once there are real buds and mutations.
26. The "Tongue Grab" slot text is cramped; icons will fix it (parking lot).

## 2026-12-01 (later): the 6 mutations + level-up offers
**How:** F5; Shift+F12 for level-ups; new debug key Ctrl+R (rat at the mouse; Ctrl+Shift+R a roach) to set up each mutation; Ctrl+N for the Rat King; F11 to test the reset on regrow.

| Check | Result |
|---|---|
| Offer screen | ✅ Level-up pauses the game: "[Evolution available] Lv 2: choose what Albie becomes", 3 cards with path, name, one-line text, [1]/[2]/[3]. Click or keys 1–3 |
| First offer | ✅ One per path (Bone Spitter · Bramble Border · Shared Reflex) |
| Later offers | ✅ Drawn from the unpicked ones; no repeats; with nothing left a level-up just levels up |
| Picked list | ✅ "Mutations: …" above the ability slots; the System line in the feed ("[Mutation acquired: …] …") |
| Second Helping | ✅ "CHOMP! +3" then "Second helping!": the bite is ready again at once |
| Bone Spitter | ✅ A bite kill sprays shards (−18) into nearby vermin |
| Shared Reflex | ✅ A purple "!" over the nearby Needle Spitter as it strikes |
| Seeking Roots | ✅ A bloom east of Albie sends creep ~14 m further east (vs 8 m) and less backwards |
| Bramble Border | ✅ A rat walking into the creep: "Entangled!" and stunned |
| Borrowed Tongue | ✅ With nothing near Albie, the tongue fired from a far Needle Spitter and pulled a roach to it; misses show the range ring at Albie and at every bud |
| Regrow | ✅ Mutations clear; the list is empty after "Germination attempt #N." |
| Errors | ✅ 0 errors, 0 warnings |

Findings:
27. The Rat King stops to fight a Cactus Brute just outside Big Bite's 3.2 m reach, so you can't bite it there. Blocker placement matters (good), but it may feel bad: consider a bit more reach in the balance pass.
28. A first Seeking Roots test planted the second bud oddly far away and one placement failed silently (see 23). Placement messages need a look.
29. The mutation list label is small and low-contrast (UI pass).
30. XP: every kill now gives 5 XP (buds too) and levels need 60 / 100 / 140 / 180 XP. That should put the first pick after surge 1 and about 4 picks in the layer. Unverified in a real run yet.

## 2026-12-01 (later): starting buds, seed offers, moving between surges
**How:** F5; tried F4; a Cactus Brute and a surge (no debug XP); opened the cactus menu mid-surge and after; F11 to regrow.

| Check | Result |
|---|---|
| Starting hotbar | ✅ F1 Cactus Brute · F2 Needle Spitter · F3 Acid Vat · F4 / F5 dark with "?" · F6 Creep Bloom |
| Locked seed | ✅ "F4: that seed hasn't turned up yet." (doesn't give away which); tooltip explains seeds turn up after surges |
| Seed offer | ✅ After surge 1: report line "New seed: Blood-Drinker (F5)", feed "[New seed] …", F5 shows its art and cost |
| Moving | ✅ Mid-surge the plant menu shows "Move (after the surge)" greyed; after the surge Move works |
| Regrow | ✅ F4 / F5 back to "?" |
| XP pacing (first natural check) | ✅ The first level-up (and mutation offer) came from kills during surge 1, wave 3 (~1:45) |
| Errors | ✅ 0 errors, 0 warnings |

Note: the seed offer is a free unlock, not a choice (my reading of "random seed offers"). A pick-1-of-2 seed offer would be easy if wanted.

## 2026-12-01 (evening): first natural playthroughs + tuning (Claude, no debug keys unless noted)
**How:** fresh runs, keyboard and mouse only (Q/E bites, planting, blooms), picking mutations as offered. Times are run time (pauses don't count).

### Run 1 (numbers as they were)
| Time | What happened |
|---|---|
| 1:00–2:05 | Surge 1 (12 rats). Albie **300/300** the whole time |
| 1:45 | Lv 2 → Second Helping. Blood-Drinker seed after surge 1 |
| 2:50–4:30 | Surge 2. Albie still 300/300. 2 blooms west |
| 4:15 | Lv 3 → Bone Spitter |
| 5:00 | 2 more blooms + **one Acid Vat melted the west nest (400 HP) alone** in under a minute |
| 5:35 | Lv 4 (nest XP) → Bramble Border |
| 6:25 | Surge 3 over. Albie still 300/300 |
| 6:30 | East push blocked: creep can only cross the **stairwell's front strip**, which sits under the hotbar. Used Ctrl+N for the east nest |
| ~8:00 | Overtime surge ate all 3 buds. **Rat King + its rats killed Albie (300 → 0) in under 20 s**: Albie's seed spit was aiming at the boss in melee while the summoned rats chewed him |

**Changes after run 1:**
- Surges ~60% bigger and the vermin come out in tighter clumps (`spawn_stagger_sec` 0.35).
- Rats 3.2 → 3.6 speed.
- Nest HP 400 → 700.
- Albie's seed spit prefers small vermin over the boss.
- **The stairwell moved to copy 1**, west of the west nest, so the way east is open floor.
- Feed/report: "X was eaten." / "Buds eaten: N" (no more Root Nursery text).

### Run 2 (after those changes)
| Time | What happened | Albie HP |
|---|---|---|
| 1:00–2:10 | Surge 1 (21 rats); the Cactus Brute took real damage | 298 |
| 1:35 | Lv 2 → Bone Spitter. Blood-Drinker seed | |
| 2:10–2:50 | 3 blooms west | |
| 2:50–4:35 | Surge 2 (rats + roaches); the Needle Spitter was eaten, the Cactus Brute nearly | 242 |
| 3:05 / 4:35 | Lv 3 → Second Helping · Lv 4 → Bramble Border | |
| 4:40 | Bloom 4 + an Acid Vat 5 m from the west nest | |
| 5:00–6:55 | Surge 3 (rats, roaches, 9 gnats): **gnats ate every forward bloom, roaches ate the lone vat**; Albie nearly died | **54** |
| 6:20 | Lv 5 → Shared Reflex. Flesh-Eater seed after surge 3 | |
| 7:20 | West nest still 685/700; creep out there gone. Rebuilt 3 buds by Albie | 94 |
| ~8:10 | Overtime surge 4, wave 2; Lv 6 → Borrowed Tongue. Stopped the run here | 103 |

**Read:** surges 1–2 now feel right (a scratch, then real damage to buds). Surge 3 swung too far, mostly because 9 gnats wiped out a 48-Biomass bloom chain in seconds. Mutation pacing is good (picks at 1:35, 3:05, 4:35, 6:20, 8:10). The fail state works: lose the forward line → nests live → overtime grinds you down.

**Changes after run 2 (pass 2):** surge 3 has one gnat fewer per wave (1/2/3); Creep Bloom HP 40 → 70; nest HP 700 → 550.

### New problems
31. ~~Fixed 12/1 (feel pass 1).~~ **The seed key toggles:** pressing 6 again while a bloom is armed cancels it. While chaining blooms I cancelled several times by accident. Consider keeping the seed armed after placing, and not toggling.
32. ~~Fixed 12/1 (picks wait for the break).~~ **A level-up offer pauses the game in the middle of a fight** and swallows the keys pressed meanwhile (expected, but jarring mid-wave). Option: queue offers until the wave ends, or a gentler entrance.
33. ~~Warning added 12/1 (feel pass 1).~~ **A lone forward bud dies:** roaches (job: nearest bud) reach the nest-side Acid Vat first. Intended pressure, but the player isn't told. The fix is play (a Cactus Brute beside it) plus feedback (a "bud under attack" ping).
34. ~~Fixed 12/1 (feel pass 1).~~ Placement refused just outside Albie's creep (5.5 m) more often than expected; the visible creep art reads bigger than the plantable area (same as problem 2).
35. ~~Fixed 12/1.~~ Overtime's "The last vermin scurried back into the nests." shows even when no nests are left (wording).
36. Unverified after pass 2: whether a decent player now clears both nests by ~6–7 min and beats the Rat King by ~9–10. **Will's playtest is the next real data point.**

## 2026-12-01 (evening): feel pass 1 (no sounds yet)
| Check | Result |
|---|---|
| Creep art vs plantable area | ✅ The patch is now drawn at 2× the radius (was 2.3×): a bloom placed right at the visible edge takes (fixes problems 2, 23, 34) |
| Seed key | ✅ Pressing the armed seed's key again keeps it armed (Esc / right click put it away) |
| Bloom chains | ✅ After planting a Creep Bloom the seed stays in hand while you can afford another: two blooms in a row, no re-press |
| Big Bite | ✅ A short hit-stop (longer on a kill); the chomp shoves every vermin within 1.8 m back 1.2 m and dazes them ("stunned") |
| Hit flash | ✅ Vermin flash red when hit (berserk Rat King returns to pink) |
| Off-screen warning | ✅ A roach on a far-east Needle Spitter while looking west: feed "Your Needle Spitter is under attack (east)!" + a pulsing red "! ▶" at the right edge (fixes 33) |
| Overtime wording | ✅ "The last vermin fled into the dark." when no nests are left (fixes 35) |
| Errors | ✅ 0 errors, 0 warnings |

Note: Big Bite does 70 and every normal vermin has 60 HP or less, so the target itself is never knocked back (it dies); the shove matters for the crowd around it.

## 2026-12-01 (evening): look B on the placeholder art
| Check | Result |
|---|---|
| Background grade | ✅ Plates and railings desaturated, darkened and cooled; measured over the play area: saturation 129 → 84, brightness 97 → 85 (the look-B mock is ~75 saturation) |
| Characters stay bright | ✅ Sprites and UI aren't graded; Albie, buds and vermin now stand out from the stone |
| Outlines | ✅ 1 px dark outline on Albie, Cactus Brute, Needle Spitter, Acid Vat, rat and roach; effects (sparks) have none |
| Light shafts | ✅ Cold blue-white, falling from the top of the screen (first try at 9 m ended mid-wall and looked like fog; now 16 m) |
| Ctrl+L | ✅ Turns the grade off and on live |
| Load time | ✅ No visible hitch (outlines use engine blits, not a per-pixel script loop) |
| Errors | ✅ 0 errors, 0 warnings |

Before / after: `docs/art/style_anchor_v1_raw.png` vs `docs/art/style_anchor_v1.png`.

## 2026-12-01 (night): layout B, the feeding chamber (natural run, no debug keys)
Two screens, nests ~15 m either side of Albie, all other numbers unchanged. Times are run time.

| Time | What happened | Albie HP |
|---|---|---|
| 0:30 | Cactus Brute + Needle Spitter beside Albie; both nest breaches sit at the screen edges | 300 |
| 1:00–2:05 | Surge 1 (21 rats from both sides); rats reach Albie more often than on the long map | 252 → 282 |
| 1:30 | Lv 2 → Second Helping. Flesh-Eater seed after surge 1 | |
| 2:30 | **West push: 1 bloom + Acid Vat = 40 Biomass** (the long map needed ~4 blooms + vat) | |
| 3:10 | Lv 3 → Shared Reflex. West nest 253/550 | 300 |
| 3:55 | Roaches ate the lone Acid Vat (and the Needle Spitter); west nest stuck at 251 | |
| 4:30 | Surge 2 over. Lv 4 → Bone Spitter. Vat + Cactus Brute guard rebuilt at the west nest | 246 |
| ~5:30 | **West nest dies** mid-surge 3; the next waves shrink and all come from the east | |
| 6:25 | Lv 5 → Bramble Border | 264 |
| 6:50 | Surge 3 over: 23 vermin (62.5% budget). **Second wind +20 fired.** Blood-Drinker seed. 125 Biomass | 277 |
| 7:15 | East push: 1 bloom + Acid Vat + Cactus Brute + Needle Spitter | |
| 8:00–9:00 | Overtime 1: 29 vermin (75% cap). Roaches ate the east vat and Cactus Brute. Lv 6 → Borrowed Tongue | 252 |
| 9:15 | Rebuilt at the east nest (372/550) | |
| 10:00–10:40 | Overtime 2 (87.5% cap). Used Borrowed Tongue to pull roaches off the vat. Lv 7 → Seeking Roots. East nest 125/550 | 258 |
| ~11:20 | **East nest dies; the Rat King climbs out of it** straight into the forward buds | 300 |
| ~11:40 | The Rat King dies (he was at 86/500 by the time he got to Albie) | 300 |

**Read:**
- **The map works.** Both nests are in view from Albie, panning dropped to quick peeks, and each push costs ~40 Biomass instead of ~80–120. Mutation picks still land about every 1.5 min (1:30, 3:10, 4:30, 6:25, 8:45, 10:40).
- **Runs did NOT come out short** (~11–12 min). ChatGPT's rushing worry didn't happen. The time sink is that **roaches keep eating the lone forward Acid Vat** (3 times this run): the bottleneck is protecting the push, not distance.
- **Albie was never in danger** (lowest 246/300), much safer than run 2 on the long map (54). The danger moved entirely to the buds.
- **The boss entrance is anticlimactic:** he climbs out right into the forward defenses and is nearly dead before reaching Albie.
- Overtime caps, the catch-up grant and the per-wave budget all behaved as designed.

**Debug-key checks after the run:** Ctrl+N → "No nests left: something is coming..." → the breach shakes → the Rat King climbs out (also correctly waiting while a level-up pick is open) → "No nests left: eat the Rat King!" → on his death "Layer cleared in m:ss!". A bud-less Albie still loses to him (#25). 0 errors, 0 warnings.

### New problems
37. ~~Improved 12/1 (pass 3): the vat now shoots roaches chewing it (2.5 m guard); the west vat lived, the east one still died once.~~ **The lone forward Acid Vat dies to roaches every time** (roaches hunt the nearest bud). This sets the run length. Levers: Tongue Grab 14 m / 5 s (pull roaches off it), a tougher or cheaper vat, roaches preferring buds near Albie, or a clearer "guard your vat" lesson.
38. **Albie is too safe on layout B** (never below 246/300). Surge sizes may need to come back up for the chamber, or rats should split less evenly.
39. ~~Fixed 12/1 (entrance roar).~~ **The Rat King gets shredded at the breach by forward buds.**
40. ~~Fixed 12/1.~~ The banner said "Surge in 0:30: the nests are stirring!" after every nest was dead (the clock kept running). Now the clock stops and the banner tracks the boss, then shows "Layer cleared in m:ss!".
41. ~~Fixed 12/1.~~ The boss's climb-out timer kept running during a level-up pick.

## 2026-12-01 (night): tuning pass 1 on the feeding chamber (natural run, no debug keys)
Changes: Tongue Grab 14 m / 5 s (was 10 m / 7 s); vermin hit Albie at ×0.8 (was ×0.5); **the Rat King's entrance roar** dazes buds within 7 m of the breach for 6 s (no attacks, no taunting) and takes 35% of their max HP. Times below are wall-clock (including pick screens); the run clock, which skips pauses, said **8:31**.

| Time | What happened | Albie HP |
|---|---|---|
| 1:30 | Lv 2 → Borrowed Tongue (taken early to test it) | 272 |
| 2:05 | Surge 1 over; Cactus Brute down to 72/200 | 282 |
| 2:35 | West push: 1 bloom + Acid Vat | |
| 3:50 | Surge 2 wave 3: the west vat eaten again; a roach got to the Needle Spitter right beside Albie | 259 |
| 4:30 | Surge 2 over. Vat + Cactus Brute rebuilt at the west nest | 249 |
| ~6:00 | West nest dies during surge 3 | 246 |
| 6:50 | Surge 3 over (23 vermin, second wind +20). 117 Biomass | 268 |
| 7:05 | East push: bloom + vat + Cactus Brute + Needle Spitter | |
| 8:00–9:10 | Overtime 1 (29 vermin): all three east buds eaten | ~245 lowest |
| 9:20 | Rebuilt at the east nest (141/550) | 277 |
| ~9:35 | **East nest dies → the roar dazes 3 buds (−35% HP each) → the Rat King walks to Albie** and fights him there | **79** |
| ~10:10 | The Rat King dies. "Layer cleared in 8:31!" | |

**Read:**
- **The finale works now:** the roar gets the Rat King past the forward buds, and the fight happens at Albie's mouth. Albie fell to 79/300, the first real scare on the chamber.
- **During surges Albie is still safe** (~245 lowest). The ×0.8 barely shows, because the buds and bites kill rats before they arrive. The pressure is on the buds.
- **The forward Acid Vat still dies every time** (problem 37). Tongue Grab at 14 m reaches it from Albie, but this run exposed why that didn't help: see 42.
- **Run length 8:31 of play time:** inside the 7–10 minute target.

### New problems
42. ~~Fixed 12/1.~~ **With Borrowed Tongue, Tongue Grab fired from the bud nearest the target**, so aiming at a roach chewing the Acid Vat yanked it *onto the vat*. Now Albie's own mouth fires whenever the target is in his reach; buds only extend his reach. Checked with debug keys: a rat next to a Cactus Brute 6 m out was pulled to Albie's mouth, stunned.
43. ~~Addressed 12/1 (runner rats).~~ **Albie is too safe during surges on the chamber** (replaces 38): if he should feel threatened before the boss, more rats need to get past the buds (e.g. rats ignore non-taunting buds harder, or a few "runner" rats per wave), not more damage per bite.

## 2026-12-01 (late): tuning pass 2 on the feeding chamber (natural run, stopped at ~10:30)
Changes: **runner rats** (fast, fragile, dodge past Cactus Brutes straight to Albie; reddish rat sprite), first try 0/1/2, 1/2/2, 2/2/3 per wave; **Acid Vat 170 HP** (was 100, via the new `data/buds.json`); **level-up picks wait for the break** (gold "★ N evolutions waiting" line during the fight). Times are wall-clock.

| Time | What happened | Albie HP |
|---|---|---|
| 1:00–2:05 | Surge 1 with runners. Lv 2 and Lv 3 earned mid-surge, **both waited**, then came one after the other in the break | 265 |
| 2:40 | West push: 1 bloom + Acid Vat (170/170) | |
| 3:10–4:10 | Surge 2: two roaches on the vat; **E pulled them off to Albie's mouth one at a time** (the 12/1 fix works), but the vat still died in wave 3. All three buds lost | **73** |
| 4:20 | Spent everything (66) on three Needle Spitters around Albie | 77 |
| ~5:00–6:45 | Surge 3: held; gnats ate the west bloom; second wind +20 | 111 → 75 |
| 7:10 | Re-bloom + vat + Cactus Brute at the west nest (188/550); it died during the next warning | |
| 7:50–9:00 | Overtime 1; Lv 6 and Lv 7 picks waited for the break | 116 |
| 9:25 | East push (Seeking Roots' runner reached the nest): vat + Cactus Brute | |
| 9:40–10:30 | Overtime 2 (41 vermin, 7 runners): vat eaten again; east nest still 409/550. Stopped here | 177 |

**Read:**
- **Picks in the break are a clear win:** no more mid-fight freezes or swallowed keys; picks now arrive with the surge report.
- **Runner rats overshot:** Albie fell to 73/300 by the end of surge 2 (my attention was on pulling roaches off the vat). Pulled back to 0/1/1, 1/1/2, 1/2/2 per wave; **not yet re-tested in a full run**.
- **The forward vat lasts longer but still dies** to 2–3 roaches; E clears one per 5 s. And the vat shoots nearby vermin before the nest, so a nest only loses HP in lulls. **The push is now the main pacing problem** (run went past 10:30 with a nest alive).
- **Debug check:** a bud-less Albie dies in seconds to surge 1 at ×0.8 damage. Fine while you always start with two buds, but harsh.

### New problems
44. ~~Checked 12/1 (pass 3): the halved counts are fine (Albie never below 247 in the run that lived).~~ **Runner rat count first try overshot** (Albie 73/300 after surge 2). Halved; needs a run.
45. ~~Fixed 12/1.~~ `SurgeDirector.phase` is static, so it could survive a regrow if Albie died mid-surge. Now reset when the new run starts. Checked: killed Albie mid-surge with debug keys, and the new run starts calm ("Next surge in 0:55").
46. ~~Fixed 12/1 (pass 3): the vat shoots a nest in range first.~~ **The Acid Vat shoots vermin before the nest**, so nests only lose HP between waves, and every push is a race the vat loses. Options: the vat always targets a nest in range (then it needs a guard), or a "nest-buster" bud whose only target is nests.

## 2026-12-01 (night): tuning pass 3 on the feeding chamber (3 natural runs)
Changes: **the Acid Vat shoots a nest in range first** (`nest_first` in `data/buds.json`), then (after runs 1–2) **a 2.5 m self-defence guard**: vermin that close to the vat are shot first (`nest_first_guard`); **Creep Bloom 100 HP** (was 70). Same opening every run: Cactus Brute + Needle Spitter, then after surge 1 a Creep Bloom west and an Acid Vat ~3 m from the west nest. Times are estimates from the HUD except the final clear time.

**Runs 1–2 (pure nest-first): Albie died in surge 2 both times (~3 min).**
- Run 1: the vat went in late (at the start of surge 2, still sprouting). West nest 424/550, then both home buds eaten and Albie 297 → 25 → dead within ~20 s.
- Run 2: the vat went in during the calm. **West nest 550 → 94 by wave 2 of surge 2** (it works), but both home buds were eaten again and Albie went 256 → dead in ~20 s.

**Run 3 (nest-first + 2.5 m guard): layer cleared in 6:12 of play time.**

| Time | What happened | Albie HP |
|---|---|---|
| 0:00 | Cactus Brute + Needle Spitter | 300 |
| ~1:00–1:25 | Surge 1 held | 251 |
| ~1:35 | West push: Creep Bloom + Acid Vat (40 Biomass) | |
| ~2:15–3:15 | Surge 2: **west nest 62/550 by wave 2, dead before the surge ended**. Both home buds eaten; the vat lived (98/170) | 247 |
| ~3:20 | Replanted Brute + Spitter at home; east push: Creep Bloom + Acid Vat | 270 |
| ~4:10–5:00 | Surge 3 (62.5% waves): east nest 550 → 157; two roaches ate the east vat (one Tongue Grab at ~13 m helped). Second wind +20 | 297 |
| ~5:10 | Second vat + a Cactus Brute at the east nest (53 Biomass) | 300 |
| ~6:00 | Overtime 1: the east nest falls, the Rat King climbs out next to the new vat + Brute and dies within seconds (I didn't see the fight; both survived the roar) | 300 |
| 6:12 | **Layer cleared**, Albie Lv 6 at full HP | 300 |

**Read:**
- **Nest-first fixes the push:** each nest fell within about one surge of its vat going in.
- **Pure nest-first was a trap:** the forward vat's splash at the nest mouth had been quietly thinning the west half of every wave. Without it the two home buds melt in surge 2 and a bud-less Albie dies in ~20 s. The guard brings some of that back (the rats file right past the vat) and lets the vat fight roaches chewing it, while the nest still dropped 550 → 62 in about one surge.
- **Runner rats at the halved counts are fine**; Albie's lowest point in run 3 was 247.
- **Creep Blooms at 100 HP** both lived through surge 3's gnats.
- **New pacing problem:** 6:12 is under the 7–10 minute target, and the back half is easy: after the west nest died Albie never dropped below 297, and the Rat King barely registered. **Shorter calm periods** (planned for this pass) are **dropped**: they would shorten the layer further.
- Placing the vat by a nest needs a pan (A/D) first; fine for a player, slow for me.

### New problems
47. ~~Fixed 12/1 (pass 3, guard).~~ **A pure nest-first vat starves the home base:** everything from that nest walks past it to Albie, the two home buds die in surge 2, and Albie follows (2 runs out of 2).
48. **The layer is short (6:12) and the second half is easy:** Albie ≥297 after the first nest fell; the Rat King died in seconds after climbing out next to a vat + Cactus Brute. Levers: boss HP (500 → 650+), nests 700, or keep him from being shredded at the breach. Needs a watched boss fight.

## 2026-12-01 (late night): finale pass (Rat King + nests)
New tool: when the Rat King dies, the Output panel prints a fight report ("[boss] The Rat King died after N s (reached Albie at N s). Damage by source: ..."). Sources: will = Albie's seed spit, bite = Big Bite, plant = buds.

| Try | Setup | Numbers | Result |
|---|---|---|---|
| 1 (natural) | Boss **1200 HP**, bite 12, 3 rats / 14 s, berserk ×1.4; nests 700 | Albie Lv 6, 264/300, two buds dazed by the roar at the breach | **Albie died** within ~6 s of the King reaching him (King at ~825/1200) |
| 2 (debug: Lv 6, fresh Brute + Spitter, Ctrl+N) | same | King 1200 → ~910 when Albie died; the berserk half plus 3 rats per call took Albie 293 → 0 in ~21 s | **Died**: too hard |
| 3 (same debug setup) | Boss **1000 HP**, 2 rats / 14 s, berserk **×1.25** | Albie ended at 146/300 | **Won in 31.1 s** (reached Albie at 20.8 s; damage: spit 535, buds 255, Big Bite 210) |
| 4 (natural, ~12 min) | same; nests 700 | West nest 700 → 181 in surge 2, dead in surge 3. **My east push failed twice** (one vat planted outside the creep, the next eaten); the east nest sat at 448 through three overtime surges; Albie dropped to 28/300 | The King came out with Albie at 117/300 and **one** Cactus Brute at home: **Albie died** (King at 953/1000) |
| 5 (debug: Lv 1–3, fresh buds, Ctrl+N mid-surge) | same | Albie ended at 84/300 (levelled to 5 during the fight) | **Won in 38.2 s** (reached Albie at 23.1 s); no surge report covered the fight |

**Read:**
- **The Rat King is a real fight now:** 30–40 s when Albie arrives healthy with two buds, and he kills a worn-down Albie (try 4). That's the point of a finale.
- **Nests 700 vs 550 is not settled.** Try 4 dragged mostly because of my own bad east push, not the HP, but it shows how a failed push snowballs: overtime waves keep coming and Albie bleeds out. Keeping 700 for Will's playtest; drop back to 550 if his runs stall past ~10 min.
- **Bug found and fixed:** when the last nest died, the end-of-surge report box opened over the boss fight (it covered Albie and the King in try 4). With no nests left the report is now a single feed line ("Surge N over: +X Biomass, +Y XP"); the rewards were already paid.
- Run length with these numbers is **not measured yet** (no clean full clear). Estimate from pass 3 (6:12) + a ~35 s boss fight + longer nests: roughly 7–8 minutes.

### New problems
49. ~~Fixed 12/1.~~ **The surge report opened over the boss fight** when the last nest died mid-surge.
50. **A failed push snowballs:** each overtime surge chips Albie down and eats the replacement buds, and there's no way back once Biomass runs dry. Not necessarily wrong (it's the "staying put starves you" rule), but watch it in Will's runs.

## 2026-12-01 (late night): nest cores, debug check
Built: Borrowed Tongue can tear the core out of a nest at 20% HP or less (bud within 10 m), the core rolls to Albie, and Big Bite eats it. Checked with the new debug key **Ctrl+Shift+N** (Borrowed Tongue + both nests at 15%):
- The weak nest's label reads "Vermin Nest 105/700 ✦ core loose (E)".
- Tongue Grab aimed at the nest with a Cactus Brute ~3 m from it: "Albie tore the core out of the nest!"; a glowing purple core rolled to Albie's mouth in ~2 s with a countdown ("Nest core: Big Bite it! (Q) 11").
- **Too slow:** after 15 s the core rolled back ("The nest core rolled back home. Too slow!") and the nest stayed at 105/700.
- **Eaten:** Big Bite took the core over a rat in reach: "CORE EATEN! +15", "Albie swallows the nest core! The nest collapses. +15 Biomass", then the normal nest rewards (+40 Biomass, Lv up from the nest XP, "The nest's ground is Albie's now").
- When the bud near the nest had been eaten, Tongue Grab fell back to an ordinary grab (a rat), as intended.
- Not checked: the "No bud within 10 m" / "core holds" hints, and whether a core is worth going for in a natural run (the nest is usually at 20% only seconds before the Acid Vat finishes it anyway).

### New problems
51. **Nest cores may rarely matter:** with the nest-first Acid Vat, a nest goes from 20% to dead in ~15–20 s on its own. The core is a faster finish plus +15 Biomass, and it matters most when the vat has died. Watch in Will's runs; levers: a higher hp_frac (30%) or a bigger bonus.


## 2026-12-02 (evening): hex test, hive rules, bots only
Not played by a person yet. Off-screen run with Linux Godot plus three bots.
- **Passive bot:** loses on turn 8 (heart 12 HP, nothing built).
- **Sleeper bot** (builds four plants, never wakes them): loses on turn 12. Waking plants is required, as intended.
- **Gardener bot** (uses the held pack, feeds seedlings, wakes plants with a target, grabs small packs, spends spare meals on roots near the heart): wins on turn 32, heart 7/12, 49 roots placed, 15 chewed off, 10 packs absorbed, 2 live feeds, 5 plant kills, no plants lost.
- The first numbers were too hard without Albie's bite (the bot died on turn 15 with 13/35 covered). Changed: heart 12 HP, Brute 3 damage, Vat 2 damage, smaller wave, energy grows with roots.

### To watch when Will plays
52. **The bot left 101 energy unspent** over 31 turns. Late on there may be more energy than things to spend it on, which would remove the "who gets power" choice. If so: lower the base, or raise the cap on plants.
53. **32 turns may be long** for one floor, and the last third is mopping up while roots get chewed.
54. **Absorbing beats handing over** for the bot (10 absorbs, 2 live feeds). The boosts may need to be stronger to be worth the meals given up.
55. **Dense roots are hard to read** late in the game, even at 60% opacity.

## 2026-12-02 (night): hex test, pipes version, bots only
Not played by a person yet. Ten seeded games per bot.
| Bot | What it does | Result |
|---|---|---|
| Passive | Never opens a pipe | Loses: the tide fills by turn 13 and the full wave (25 vermin) kills Albie on turn 16 |
| Glutton | Opens every pipe it can, every turn | 0/10. Dead by about turn 6 with up to 94 vermin on the board |
| Timid | Opens low-risk pipes only, one at a time | 10/10, about 20 turns |
| Gardener | Rats first, roaches for Vats, then the big pipes | 8/10, about 21 turns |

### To watch when Will plays
56. **Greed does not clearly pay yet.** The timid bot wins every time and as fast as the bot that takes risks. Either the bot is clumsy with big packs or the numbers favour caution. This is the question the test exists to answer, so watch for it first: is there ever a reason to open a High pipe? Levers: lower the low pipe's food, raise the tide per turn, make later waves grow faster, or require two beaten waves.
57. **Wave vermin worth 1 meal** was added to stop the major wave being the best meal on the board (with full value, the timid bot won in 12 turns). It may feel stingy.
58. **Two-of-a-kind cap** is the only thing that makes roach pipes necessary. If it feels arbitrary, the alternative is prey-specific costs.
59. Earlier notes 52 to 55 (unspent energy, length, absorb beating hand-over, dense roots) still apply.

### Later the same night: two waves to win
Changed after the table above. Ten seeds each: passive loses, glutton 0/10, **timid 0/10**, **gardener 9/10 in about 26 turns** (after teaching the gardener bot not to open risky pipes within 4 steps of a full tide, and to grow a fifth plant). Problem 56 is answered for bots: caution alone no longer wins. Whether a person feels pulled toward the risky pipes is still the open question.
60. **Timid at 0/10 may be too harsh.** A careful player should lose sometimes, not always. If it feels unfair, make the second wave 25% bigger, not 40%.

## 2026-12-02 (late): Phase 1 alignment build, bots only
Not played by a person yet. Ten seeds per bot: passive loses (wave on turn 13), glutton 0/10, **timid 0/10**, **gardener 10/10, about 25 turns**.
- With the first wave numbers (25 vermin) and one wave to master, the low-risk-only bot won every game again. The wave was raised to 34 (rats 10, 9, 8; roaches 7).
- The band is narrow: at 32 vermin the timid bot survives, at 33 it dies; at 36 the gardener bot wins only 4 of 20. The timid bot plays the same game every seed, so its result is one line of play, not a rate.
- No bot called the wave early, so the early bonus is untested by bots.

### To watch in Will's first three runs
61. Does he open a Medium or High pipe while a Low one is available, and why?
62. Does he call the wave early, or say why not? Is +1 nutrition per empty step tempting or ignorable?
63. Is the 34-vermin wave fair on a first run? If he loses to it twice without feeling it was his own doing, lower `tide.wave` in `data/hex_test.json` toward 28.
64. Does he use dormancy on purpose (to free mana for the grabbing root), or leave everything active?
65. Does he hand live prey to a plant, or does Albie always eat it?
66. Does he find the way down without help?
67. Turn time by the second run; run length; whether F1 is needed after run 1.

## 2026-12-02 (23:00): hex v2, bots and off-screen only
Still no human playtest. Rules for v2: gardener 10/10 (about 24 turns), timid 0/10, glutton 0/10 with seedlings at 3 nutrition. At 2, timid won 10/10 once nutrients were split from nutrition. Same narrow band as before.
To watch in v2: does the pipe ticket make him pause before a High pipe; does he read the forecast; does he ever stay after mastery; does the selection model (click, click again) feel slow.

