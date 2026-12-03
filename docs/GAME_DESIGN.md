# Albie Must Eat — Game Design (one page)

Summary of **Locked_Decisions_v1** (claude.ai Project "Godot 4 Game", 2026-12-01). If this page and that doc disagree, **that doc wins**.

## New direction under review (Will, 12/2): not in Locked_Decisions yet
Will's locks for the redesign. The rest of this page still describes the real-time build until the AI review is done and he confirms.
- Pixel art, Godot 4, Steam and/or iOS + Android.
- The units are plants. The core theme is a flesh-eating plant that must be fed (Albie, an original character).
- A farming sim plus a combat mode. Tower defense isn't working; leaning toward **hexagonal turn-based tactics** (Final Fantasy Tactics, but hexes).
- **Floors become gardens:** a cleared floor turns into a private garden where you grow and sustain 1–3 **mother plants**. Each floor has unique resources that suit certain plants. The long-term goal is to conquer as many floors as possible, for more space and plant variety.
- A **random, gambling-style hook** is central: it's what brings players back.
- Open questions for the review: the combat format, camera angles, which RNG mechanics, roguelite vs. persistent floors, and the platform and business model. Prompt: `docs/prompts/2026-12-02_gameplay_reevaluation_all_ais.md`.
- Working roles (Will, 12/2): ChatGPT is lead designer and art director, and all ChatGPT brainstorming goes in the pinned **GODDOT** chat. Claude builds under it; Will approves.

## Identity
- **Title:** Albie Must Eat (trademark check needed before the Steam page)
- **Tagline:** Start as a seed. End as an infestation.
- **Store line:** You don't build an army. You grow one. And every soldier is you.
- **Tone:** gross-cute, darkly funny. A deadpan LitRPG "System" speaks rarely. Little to no humans.
- **Pillars:**
  1. You are the monster.
  2. Your territory is your body.
  3. Everything is food.

## Albie
- **Who he is:** a carnivorous monster plant, he/him, and a hive mind. Every defender plant ("bud") is part of him; mutations can grow extra heads.
- **Look:** a toothy head on a thorny stalk, a pink petal ruff, slit-pupil amber eyes on stalks, thorned vine arms tipped with glowing blooms, roots in sewer muck. No pot; never coming out of a pipe.
- **Rooted:** he auto-spits seeds.
- **Abilities:** **Big Bite** (stalk lunge, bonus Biomass on a kill) and **Tongue Grab** (yank prey or a nest core into reach).
  - As built (12/1): **Q** Big Bite (3.2 m reach, 70 damage that ignores armour, 4 s cooldown, +3 Biomass on a kill). **E** Tongue Grab (10 m range, pulls the prey 1.7 m in front of Albie and stuns it 1.2 s, 7 s cooldown; bosses are too heavy).
  - Aim with the mouse; with nothing under the cursor it takes the nearest in reach. Cooldowns only, no SP. Numbers in `data/abilities.json`.
  - **Nest cores (built 12/1, option b):** only with **Borrowed Tongue**. A nest at 20% HP or less shows "✦ core loose (E)". Aim Tongue Grab at it with a bud within 10 m of the nest: the core is torn out and rolls to Albie (about 2 s), then waits 15 s. Big Bite eats it before anything else in reach: the nest collapses with its normal rewards (+40 Biomass, +60 XP, its ground) plus +15 Biomass. Too slow and it rolls back. Aiming at a nest that isn't ready says why ("The core holds until the nest is at 20%" / "No bud within 10 m of the nest"). Ordinary nest-killing stays for everyone. Numbers in `data/abilities.json` "nest_core".

## Structure: roguelite
- **One run = one climb:** Sewer Tunnels → Steam Vaults → Ghost Line → Live Line → Foundations → Surface (ending). 7–10 minutes per layer.
- **Shuffling:** hand-made tunnel sections in shuffled order, with random nests, enemy mixes and offers. **No procedural maps.**
- **Death:** regrow ("Germination attempt #N.") → a fresh run from layer 1.
- **Between runs:** the **Seed Archive**. Milestone unlocks add options, not power. No second currency. Built after December.

## Core loop (layer 1 demo)
- **Buds:** start with Cactus Brute (blocker), Needle Spitter (shooter) and Acid Vat (area damage). Flesh Eater and Blood Drinker show up as mid-run seed offers.
  - Buds are planted only on connected creep; Creep Blooms extend the creep.
  - Buds can be moved free **between surges only**; uprooting refunds 50%.
  - As built (12/1): hotbar F1 Cactus Brute · F2 Needle Spitter · F3 Acid Vat · F4 / F5 "?" until found · F6 Creep Bloom. After surges 1 and 3 a random missing seed turns up ("New seed: …" in the report). Move is greyed out during surges. Numbers in `data/seeds.json`.
- **Enemy jobs:** rats rush Albie · roaches chew buds · gnats fly over blockers to hit Creep Blooms.
- **Nests:** must be reached by expanding; destroying one claims its ground.
  - **Layout B, the feeding chamber (12/1 evening, the default):** two copies of the nest plate (~58 m). Albie roots exactly between the two painted breaches, **~15 m from each**, so the fight fits in about one screen. One Creep Bloom plus an Acid Vat reaches a nest (40 Biomass). `data/layout.json` switches back to the old eight-screen tunnel (nests 35 m / 52 m, separate lair).
  - Surges climb out of the nests only. Destroying a nest pays +40 Biomass and +60 XP and leaves an 8 m patch of Albie's creep.
  - **A dead nest takes its share of each wave with it:** the survivor sends 62.5% of the scripted wave (its half +25%), applied per wave, so killing a nest mid-surge shrinks the next wave.
  - **Overtime is capped:** 125% then 150% of the last scripted surge with both nests alive; 75% then 87.5% with one. If a nest survives surge 3, Albie gets one +20 Biomass "second wind".
  - **The Rat King climbs out of the last nest killed** (the breach shakes for ~3 s first; pauses with level-up picks). No lair screen on layout B. **His entrance roar** dazes every bud within 7 m of the breach for 6 s (no attacks, no taunting) and takes 35% of their max HP, so the fight happens at Albie, not at the breach.
  - Nests 700 HP, Creep Blooms 100 HP. **The Rat King (12/1 finale pass):** 1000 HP, bites Albie for 12 every 1.8 s, calls 2 rats every 14 s, goes berserk (×1.25 speed / attack rate) at half HP. Aim: a 30–40 s fight that a healthy Albie with two buds wins and a worn-down Albie loses. Both HP values are also in `assets/environment/plates/b1f_chamber.json`.
  - With no nests left, the end-of-surge report is a single feed line, so nothing covers the boss fight.
  - **The Acid Vat is the nest-buster** (12/1 pass 3): it shoots a nest in range before anything else, except vermin within 2.5 m of it (self-defence: roaches chewing it, rats filing past). Plant it ~3 m from a nest and the nest falls in about one surge; guarding it is the challenge.
  - **Runner rats** (12/1): small, fast, fragile rats that dodge past Cactus Brutes and go straight for Albie, a few per wave (0/1/1, 1/1/2, 1/2/2), so Albie feels pressure during surges, not just from the boss.
  - Bud stat overrides live in `data/buds.json` (12/1: Acid Vat 170 HP, `nest_first`, `nest_first_guard` 2.5 m).
  - Numbers live in `data/vermin.json` and `data/creep.json`.
- **Waves:** 3 escalating surges, then the **Rat King**.
- **Mutations (as built 12/1):** each level-up pauses the game and offers 3 of the 6 demo mutations (the first offer one per path); pick with a click or 1/2/3. Every kill gives 5 XP; levels cost 60, 100, 140, 180… XP (aim: ~4 picks per layer). All in `data/mutations.json`.
- **Economy:** **Biomass only** (spent on buds, blooms and upgrades). XP from kills (bud kills count) → level-ups → mutations.
- **Pacing:**
  - 0–2 min: first meal
  - 2–4: mutation 1 + roaches
  - 4–6: mutation 2 + nests and gnats
  - 6–8: mutation 3 + mixed surge
  - 8–10: mutation 4 + Rat King

## Mutations (see Mutation_System_v1)
- **Paths:** Devourer (how I eat) · Rootwright (how I grow) · Broodmind (how I think). Lureweaver is parked.
- **Demo pool:** Second Helping, Bone Spitter, Seeking Roots, Bramble Border, Shared Reflex, Borrowed Tongue. The Broodmind ones work with any bud.
- **Offers:** pick 1 of 3; the first offer is one per path; no repeats. Level-ups during a surge or the boss fight **wait for the next break** (a gold "★ N evolutions waiting" line), then the game pauses for the picks one after another (decided 12/1, playtest problem 32).

## Luck (decided 12/1, mostly not built yet)
- **Breeding is a roll, not a choice:** you pick the two parents; the seed decides what sprouts and which traits it gets. No picking traits, ever. This settles the open question in Plant_Development_v2 (visible odds vs predictable) and retires the old Root Nursery "choose up to 4 traits" templates.
- **Breeding itself stays parked** until after the week-4 go decision (December's forbidden list).
- **Luck in the run today is thin:** only the 3 mutation cards per level-up are a felt roll (the 2-seed pool and spawn entrances barely count). Bud traits are fixed per species.
- **Ideas to talk through with Will** (parking lot): seedling quirks rolled on sprout, seed pods from nests, Big Bite crits, paid mutation rerolls, random run events.

## Art and audio
- **Look B, "light from above":** dark, grimy sewer; cold shafts through ceiling grates (overlay layer); muted backgrounds; high-contrast characters.
- **Tools:**
  - Albie sprites: PixelLab
  - plates and concepts: ChatGPT
  - Steam capsule: AI-made and polished by Will
  - audio: AI-generated
- **Every asset** goes in `docs/ASSET_LICENSES.md`, with an honest Steam AI disclosure.

## Revised direction (Will, 12/2 evening): recorded in the Google Doc catalog
Will's later choices replace parts of the section above: Albie goes **down** from sewers under a growing town, as a mage's familiar; clones are **blanks** shaped by what they are fed; root lines; packs with counts; hunts, then a wave; a lost wave wilts the floor; clean takes (swallow whole) for better drops; leyline hexes and mutations; a player-steered town later. Full list and the critiques: "Will's macro design decisions" in the Design catalog. First test built: `scenes/hex/HexTest.tscn` (fight + feeding). Nothing here is in Locked_Decisions yet.

## Hive direction (Will, 12/2 late evening): not yet in the Google Doc catalog
Will's choices after the 17:12 catalog save. Nothing here is locked.
- **Albie is a small, cute cactus in a pot** in the mage's room upstairs, a mascot meant to sell as a plush (with a round root-pattern quilt). He replaces the monster-plant look. He grows through **evolution stages** (seedling, bud, bloom, crown, elder; five proposed) and stays cute.
- **The hive:** Albie is the heart; his offspring are fierce monster plants (Ripper, Melter, Bloodthorn, Crusher, Choker, Spore Puffer as concepts). Cute parent, monstrous children.
- **On the board:** a root heart on the centre hex, with Albie reacting in a corner window. The mage is never fully shown.
- **Energy:** the heart makes energy each turn and the plants share it.
- **The heart's own move:** a grabbing root that absorbs a small pack or hands it alive to a plant. Each plant type reacts differently to live prey. The mage's spells come later.
- **Roots come from feeding** and the player places them; the floor is won when roots cover it.
- First test built: the hive version of `scenes/hex/HexTest.tscn` (see `CHANGELOG.md`).
- **Twin pots (ChatGPT's proposal, 12/2 19:00; Claude also recommended it; Will pasted the agreement, treat as his pick unless he says otherwise):** the Familiar Pot upstairs and a Leyline Pot in the sewer are linked by magic, with no roots between them. The pots share one familiar signature, so spells the mage casts on Albie also reach the hive. The mage is unaware of the hive. The taproot runs from the Leyline Pot down into conquered floors. Where the pots came from is unexplained for now. The mage's room is a presentation layer, not a second game. The board's root heart would be redrawn as the Leyline Pot; rules unchanged.
- **Leyline clone (Will, 19:03):** the pot upstairs connects Albie to the leyline, and the leyline grows a clone of him in the pot below, just as cute. Original and clone are one mind.
- **Roguelike reset (Will, 19:03; model B confirmed 19:06):** if the clone is wiped out in a major wave, the hive, roots, plants, resources and mastered floors are lost. Kept: discovered plants, research, unlocked abilities, and the original Albie's growth stage. Growth unlocks new things to do; it does not raise base stats. For the prototype only plant discoveries persist.
- **Pipes are the player's choices (Will, 19:03; rules confirmed 19:06):** safe pipes sustain you and dangerous pipes develop you; every opened pipe advances the tide and the player can call the major wave early; no scripted ordinary spawns. Major waves stay as checkpoints.
- **Deeper clones (Will, 19:08, idea):** the clone on each floor is less cute and more deadly the deeper it is, and a clone remains on every floor. Open: whether losing a deep clone ends the run or falls back a floor.

## After the 77-decision lock (Will, 12/2 20:53)
The lock itself is in the Google Doc catalog under "77-decision design lock". Will's answers and clarifications for the Phase 1 build:
- Early wave: same size as a full wave plus a bonus; the bonus rewards giving up preparation time and must not be farmable.
- Plants are active or dormant with mana upkeep; spare mana pays for abilities.
- **Nutrition is the building material for all physical growth, roots included. Mana powers maintenance and abilities.**
- Mastery: coverage threshold, one major wave, root to the exit.
- Any Albie death resets the one-floor prototype. The vital-clone versus recoverable-colony distinction still applies to the multi-floor game.
- **Evolution ranks are renamed Sprout, Bloom, Crown, Apex** (were Rookie, Champion, Ultimate, Mega). The 3, 2, 1 branching is unchanged. Open naming clash: "Bloom" and "Crown" are also proposed upstairs growth stages (decision 35), and "Bloom" is also the proposed cultivation branch of the cactus line.
- **Production sprites: PixelLab AI on 256 x 256 canvases.** ChatGPT continues with concept art, UI, menus and visual assets.
- The older real-time tower defense build stays intact.

