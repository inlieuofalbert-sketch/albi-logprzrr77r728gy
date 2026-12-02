You are a senior game designer and a blunt playtest analyst who knows roguelites, tower defense and the Steam indie market. Below is a complete snapshot of my game as it stands on December 1, 2026: what is built, the exact numbers, what playtests showed, and what is still open. Please analyze it deeply and honestly. Don't just praise it; I need to know what's weak, what's risky and what to do next. Questions are at the end.

---

# 1. The pitch

**Albie Must Eat** is a PC roguelite tower defense made in Godot 4.7 for Steam.

- **Hero:** Albie, a rooted carnivorous monster plant clawing his way up from the sewers toward the city above.
- **Tagline:** "Start as a seed. End as an infestation."
- **Store line:** "You don't build an army. You grow one. And every soldier is you."
- **Tone:** gross-cute, darkly funny. A deadpan "System" voice (LitRPG style) comments on mutations ("Your previous meal has been classified as an appetizer."). Little to no humans.
- **Pillars:** 1) You are the monster. 2) Your territory is your body. 3) Everything is food.
- **Albie's look:** a toothy head on a thorny stalk, a pink petal ruff, slit-pupil amber eyes on stalks, thorned vine arms tipped with glowing blooms, roots in sewer muck. He is a hive mind: every defender plant ("bud") is part of him.
- **Full game (planned):** one run = one climb through 5 layers (Sewer Tunnels → Steam Vaults → Ghost Line → Live Line → Foundations → Surface ending), 7–10 minutes per layer, ~40–50 minutes per run. Hand-made map sections shuffled per run; random nests, enemy mixes and offers; no procedural maps. Death = Albie "regrows" and a fresh run starts ("Germination attempt #N").

# 2. Where the project is

- **Team:** one person (me, Will) plus an AI coding assistant that writes the code and playtests through screenshots and keyboard input.
- **December goal:** a "fun test", not a demo: a playable 7–10 minute **layer 1 only**, with placeholder art and no sound yet. In late December it goes to 5–10 fresh genre fans. Week 4 ends with a written **go / iterate / pivot** decision. Polish comes only after "go".
- **Realistic Steam target:** Next Fest June 2027.
- **Forbidden in December:** new layers, breeding / nursery UIs, batches of new bud sprites, a story pass, a second currency.
- **Status today:** layer 1 is playable end to end (surges → kill both nests → boss → "Layer cleared in m:ss"). There's a first Windows build for friends. Nobody but the AI has played it yet; my own playtest is next.

# 3. View and presentation

- 2.5D: hand-painted background "plates" of a sewer tunnel, seen by an orthographic camera tilted 40°. Characters are pixel-art sprites standing on the floor.
- **Art direction "look B, light from above":** a dark, grimy sewer; cold pale light shafts falling through ceiling grates (the city above is the goal); muted, color-graded backgrounds; high-contrast characters with dark outlines.
- **Map (layout B, "the feeding chamber"):** two screens wide (~58 m). Albie is rooted exactly in the middle. A vermin nest (a glowing purple breach in the back wall) sits ~15 m to each side. The whole fight fits in about one screen; A/D pans the view and Space recenters.
- **HUD:** Albie's HP and level, a Biomass counter, a surge banner and timer, a hotbar of seeds (F1–F6), two ability slots (Q, E), an event feed, an off-screen "under attack" arrow, a surge report after each surge, a boss HP bar, and "★ N evolutions waiting" during fights.
- **Feel:** hit-stop on Big Bite, shove and knockback, hit flashes, screen shake. No audio yet (AI-generated SFX planned).

# 4. Layer 1 as built: every system and number

## Albie (rooted, can't move)
- **300 HP.** If he dies the run ends.
- **Auto seed spit:** automatic ranged attack, 8 + 2 × level damage per shot. It prefers small vermin.
- **Q Big Bite:** stalk lunge, 3.2 m reach, 70 damage (ignores armor), 4 s cooldown, +3 Biomass on a kill. It shoves nearby vermin back 1.2 m and dazes them briefly. Aim with the mouse.
- **E Tongue Grab:** 14 m range, 5 s cooldown. Yanks one vermin to 1.7 m in front of Albie and stuns it 1.2 s (set-up for a Big Bite). Bosses are too heavy.

## Economy
- **One currency, Biomass.** Start a run with 60.
- **Income:** kills (flesh absorbed), +3 per Big Bite kill, surge rewards, +40 per nest destroyed, and a one-time +20 "second wind" if a nest survives surge 3.
- **XP:** 5 per kill (bud kills count). Levels cost 60, 100, 140, 180… XP. Each level-up offers 3 mutations. About 4–6 picks per layer in practice.

## Buds (defender plants; numbers are at the base stage)
Buds are planted only on Albie's "creep" (his territory, a patch of roots around him). Upgrades raise a bud to Mature (×1.5 stats) and Evolved (×2.2). Moving buds is free, but only between surges; uprooting refunds 50%.

| Bud | Cost | HP | Attack | Role |
|---|---|---|---|---|
| Cactus Brute | 25 | 200 | 8 melee (1.6 m) / 1.0 s | Blocker: taunts vermin |
| Needle Spitter | 22 | 70 | 10 ranged (7 m) / 1.2 s, hits flyers | Shooter |
| Acid Vat | 28 | 170 | 9 splash (2 m) at 6 m / 1.8 s | Nest-buster (see below) |
| Flesh Eater (found mid-run) | 24 | 120 | 14 melee / 1.1 s, +4 Biomass per kill | Brawler / economy |
| Blood Drinker (found mid-run) | 26 | 90 | 5 at 4 m, +1 Biomass per hit, heals nearby buds | Support |
| Creep Bloom | 12 | 100 | none | Spreads creep 8 m, so you can plant further out |

- **Acid Vat details:** acid halves armor and does double damage to nests. It always shoots a nest in range first, except vermin within 2.5 m of itself (self-defense). Planted ~3 m from a nest, the vat kills it in about one surge. It's the main way nests die, so guarding it is the push's challenge.
- **Starting seeds:** Cactus Brute, Needle Spitter, Acid Vat. After surges 1 and 3, a random missing seed (Flesh Eater or Blood Drinker) is offered.

## Enemies ("vermin") and their jobs
| Vermin | HP | Speed | Damage | Job |
|---|---|---|---|---|
| Mutant Rat | 30 | 3.6 | 4 / 0.8 s | Rush Albie (blockers stop them) |
| Runner Rat | 18 | 5.4 | 4 / 0.7 s | Rush Albie, **ignore blockers** |
| Armored Roach | 60, 50% armor | 2.2 | 6 / 1.0 s | Hunt the nearest bud anywhere |
| Sewer Gnat | 18, flying | 4.0 | 3 / 0.7 s | Fly over everything to Creep Blooms, then buds, then Albie |

Vermin hit Albie at 80% damage.

## Nests
- 700 HP, 25% armor.
- They must be reached by spreading creep (a Creep Bloom plus an Acid Vat ≈ 40 Biomass reaches one).
- Destroying a nest pays +40 Biomass and +60 XP and turns its ground into Albie's creep.
- **Surges only come out of nests.** When one nest dies, each later wave is 62.5% of its scripted size (its half + 25%).

## Surge timeline (scripted)
- **0:00–1:00:** calm (plant your first buds). 15 s warning before each surge; waves 18 s apart; vermin trickle out 0.35 s apart.
- **Surge 1 (3 waves):** 5 rats → 7 rats + 1 runner → 9 rats + 1 runner. Then a 50 s calm.
- **Surge 2:** 7 rats + 1 runner → 7 rats + 2 roaches + 1 runner → 9 rats + 3 roaches + 2 runners. Then a 55 s calm.
- **Surge 3:** 8 rats + 1 gnat + 1 runner → 8 rats + 2 roaches + 2 gnats + 2 runners → 10 rats + 3 roaches + 3 gnats + 2 runners.
- **Overtime:** if nests remain, a surge every 40 s at 125% then 150% of surge 3 (both nests alive), or 75% then 87.5% (one nest left). Capped, so "staying put starves you" but isn't infinite.

## The boss: the Rat King
- He climbs out of the **last nest destroyed** (the breach shakes for ~3 s).
- **Entrance roar:** every bud within 7 m of the breach is dazed for 6 s and loses 35% of its max HP, so the fight happens at Albie, not at the breach.
- **Stats:** 1000 HP, 15% armor. Bites Albie for 12 every 1.8 s. Calls 2 rats every 14 s. Goes berserk at half HP (×1.25 speed and attack rate). Too heavy for Tongue Grab.
- Killing him: "Layer cleared in m:ss!"

## Mutations (6 in the demo pool, 3 paths; pick 1 of 3 per level-up, no repeats)
- **Devourer ("How do I eat?"):**
  - **Second Helping:** a Big Bite kill lets you bite again right away (once).
  - **Bone Spitter:** Big Bite kills spray 5 bone shards (18 damage) at nearby vermin.
- **Rootwright ("How do I grow?"):**
  - **Seeking Roots:** new Creep Blooms send one long runner outward instead of spreading evenly.
  - **Bramble Border:** the first ground vermin to cross into each creep patch each wave gets tangled for 2 s.
- **Broodmind ("How do I think?"):**
  - **Shared Reflex:** Big Bite makes every bud within 7 m of the target strike once.
  - **Borrowed Tongue:** Tongue Grab can fire from any bud. Also: aim it at a nest at ≤20% HP (with a bud within 10 m) to tear out the nest's **core**. The core rolls to Albie and waits 15 s; Big Bite it and the nest collapses (+15 bonus Biomass). Too slow and it rolls back.

Level-ups earned mid-fight wait for the next break, then the game pauses for the picks one after another.

## A typical run, as the AI plays it
1. Plant a Cactus Brute and a Needle Spitter next to Albie. Hold surge 1 with Big Bite.
2. After surge 1, plant a Creep Bloom toward one nest and an Acid Vat by it.
3. That nest falls during surge 2 or 3.
4. Replant the home buds roaches ate. Push to the second nest the same way.
5. The second nest falls, often in overtime. The Rat King comes out and the boss fight happens at Albie.

# 5. Playtest data so far (all AI playtests via screenshots and keyboard; reactions are slow, so take the difficulty with a grain of salt)

- **Before the map change** (long 8-screen tunnel): runs took 8.5–11 minutes; the walking distances dragged.
- **Feeding chamber, early passes:** Albie was far too safe (never below ~246/300). Added runner rats; the first counts took Albie to 73/300 by surge 2, so they were halved. Those are now fine: lowest ~247 in a clean run.
- **The forward Acid Vat died to roaches every push** (roaches hunt the nearest bud). Fixed partly with 170 HP and Tongue Grab pulling roaches off it. Before nest-first targeting, the vat shot vermin instead of the nest, so nests only lost HP between waves and runs dragged past 10:30.
- **Pure nest-first vat:** Albie died in surge 2 twice. The vat's splash at the nest mouth had been quietly thinning half of every wave; without it the home buds melted and a bud-less Albie dies in ~20 s. A 2.5 m self-defense rule fixed it.
- **With nests at 550 HP and a 500 HP boss:** the layer cleared in **6:12**, but the second half was easy (Albie ≥297/300 after the first nest fell) and the boss died in seconds.
- **Boss tuning:** at 1200 HP, 3 rats per call and ×1.4 berserk, he killed a Lv 6 Albie twice. At 1000 HP, 2 rats, ×1.25: a healthy Albie with two fresh buds wins in **31–38 s**, ending at 146/300 and 84/300. A worn-down Albie (117 HP, one bud) lost. Damage share in one win: Albie's auto spit 535, buds 255, Big Bite 210.
- **One natural run with 700 HP nests took ~12 minutes:** the AI's second push failed twice (one vat planted outside the creep, the next eaten). The second nest sat at 448/700 through three overtime surges, Albie dropped to 28/300, and he lost to the boss. A failed push snowballs: overtime waves keep chipping you while replacement buds get eaten.
- **Nest cores** work in debug tests, but in real play the Acid Vat takes a nest from 20% to dead in ~15–20 s anyway, so cores may rarely matter.
- **Level-ups pausing mid-wave** felt jarring; now they wait for the break (a clear win).

# 6. Known problems and open questions

1. **Run length:** with the latest numbers, an untested estimate is ~7–8 minutes. Not measured with a clean run.
2. **Decision density:** between surges you plant and move buds. During surges the player mostly presses Q (Big Bite) every 4 s and E (Tongue Grab) every 5 s at whatever is near. Is that enough to do?
3. **Auto-spit does most of the killing:** in a normal surge it kills most rats before they reach 10 m, so Tongue Grab often has no target. In the boss fight the auto spit did ~53% of the damage.
4. **Luck is thin:** the only felt roll is the 3 mutation cards per level-up. Seed offers (2 possible buds) and spawns barely count. I want luck and gambling to be part of the identity. **Decided:** breeding (later) is a roll, never a pick; you pick the parents, the seed decides.
5. **Turtling vs pushing:** staying home is safe until overtime. Pushing is where the risk is (exposed vat, gnats eating blooms).
6. **The snowball after a failed push** (see playtests).
7. **The creep (territory) readability:** it should always be visible as Albie's body; the visible area and the plantable area must match.
8. **Placeholder art and no sound:** the December test will be judged on feel without audio.
9. **Meta-progression (parked):** the locked plan is a "Seed Archive" (between-run unlocks that add options, not power, earned by milestones). A previous ChatGPT review suggested adding a small "Recycled Nutrients" bonus: up to +12 starting Biomass from the last failed run, non-cumulative, behind an on/off switch. Not built; I haven't decided.
10. **Parked luck ideas:**
    - seedling quirks rolled when a bud sprouts (common / rare / very rare / duds)
    - seed pods dropped by nests and tough vermin (jackpot / rare seed / dud)
    - Big Bite crits
    - paying Biomass to reroll mutation cards
    - random run events (flood, golden rat, sinkhole)
    - a 4th mutation path (Lureweaver)
    - cursed "maladaptation" mutations
11. **Full-game structure later:** 5 layers, more bosses, hybrid / apex mutations, extra heads on Albie as visible mutations.

# 7. What I want from you

Please answer in these sections, with priorities and concrete numbers where you can:

1. **Verdict on the core loop.** Using the numbers above, will this be fun for 7–10 minutes? Where are the dead moments, and where are the real decisions? Be specific: by minute, by surge.
2. **Balance read.** Sanity-check the numbers: Albie's HP vs incoming damage, bud costs vs income, nest HP vs vat damage, the boss stats, the XP curve, the overtime pressure. What looks off, and what would you change first (exact values)?
3. **The rooted hero.** Is "a hero who can't move, plus two active abilities" enough agency? How would you raise skill expression without letting Albie walk?
4. **The push.** How should pushing toward nests feel, and how do I make a failed push recoverable without making turtling safe?
5. **Luck.** Which 1–2 small RNG additions would add the most excitement for December (one week of work, no new art), and which should wait? Rank the parked luck ideas.
6. **Meta-progression.** Options-only Seed Archive vs adding Recycled Nutrients: what should the December test use, given its goal is to judge the core loop?
7. **Top 5 changes for the next 3 weeks,** ranked by impact ÷ effort, for a solo dev with an AI coder. For each: what, why, and how I'll know it worked.
8. **The friends test.** What exactly should I watch for and ask 5–10 fresh genre fans? Give me a short survey (5–8 questions) plus the 5 signals that should decide go / iterate / pivot.
9. **Steam angle.** What's the hook in the first 30 seconds of a trailer or GIF, and which comparable games will players compare this to (and how is it different)?
10. **Biggest risk.** If this project fails, what's the most likely reason, and what would you do this month to reduce it?

Be blunt and practical. Short sections, no fluff. If something in my design contradicts itself, point it out.
