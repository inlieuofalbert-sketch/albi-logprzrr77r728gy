I'm a solo developer making a game with an AI coding assistant, and I need a deep, research-backed design review. Please use web search and cite your sources.

PART 1: WHAT THE GAME IS TODAY

Albie Must Eat (working title)
- Albie is a rooted, carnivorous monster plant clawing his way up from the sewers to the city above, floor by floor: sewers, steam vaults, ghost subway, live subway, foundations, surface.
- Tagline: "Start as a seed. End as an infestation." Store line: "You don't build an army. You grow one. And every soldier is you."
- Pillars: 1) You are the monster. 2) Your territory is your body. 3) Everything is food.
- Tone: gross-cute and darkly funny, with a deadpan LitRPG "System" voice ("Your previous meal has been classified as an appetizer.").
- Albie is a hive mind: every plant you grow is part of him.

What's built (Godot 4.7; one floor playable; placeholder pixel art; no sound yet):
- A real-time tower defense in a side-on, slightly tilted 2.5D sewer chamber.
- Albie can't move. He has an automatic seed spit and two manual abilities: Big Bite (a lunge) and Tongue Grab (yank one enemy into reach).
- You spend one currency (Biomass, being renamed Morsels) to plant defender plants on his root territory ("creep"): a blocker, a shooter, a splash vat that kills nests, a creep spreader, and two plants offered mid-run.
- Rats rush Albie, armored roaches eat plants, and gnats eat the creep spreaders. Destroying two nests brings out a Rat King boss. A floor takes 7–9 minutes.
- Level-ups offer 1 of 3 random mutations. Nothing carries over between runs.
- The problems: the plants feel like flat turrets, one formation solves every run, losses don't matter, the start is too easy, the auto-attack does half the work, luck is thin, and the screen is text-heavy. Tower defense isn't working.

Research so far (challenge it if you disagree):
- Earlier AI reviews agreed that the core loop is the problem, not the numbers.
- Turn-based tactics on a hex grid fits the pillars (a decision every turn, cheap animation, territory spreading hex by hex). But the sales proof for hex-grid pixel-art games is thinner than for auto-battlers and survivor-likes. Songs of Conquest (2.5D pixel art, battles on a hex grid, 500k+ copies) is one proof point.
- Slotbound (2026, a slot-machine summoning roguelite) proved that luck sells. But in one sample, more than half of its negative English reviews blamed RNG for dead runs.

PART 2: LOCKED DECISIONS (design within these)
1. Pixel art.
2. Built in Godot 4.
3. Platforms: Steam, or iOS and Android, or both. Tell me which to launch on first and what each one needs.
4. The units are plants. You grow your army; you don't recruit it.
5. Core theme: a flesh-eating plant that must be fed, in the spirit of Audrey II from Little Shop of Horrors. Our version is Albie, an original character. Keep every design original; don't copy that character.
6. Two halves: a farming simulator, plus a second mode for combat. I'm leaning toward hexagonal turn-based tactics (like Final Fantasy Tactics, but on hexes) because tower defense isn't working.
7. Floors become gardens: clearing a floor turns it into your private garden, where you grow and sustain 1–3 mother plants.
8. Each floor has unique resources that suit certain types of plants.
9. The long-term goal is to conquer as many floors as possible, for more space and more variety of plants.
10. A random, gambling-style hook (RNG) is what keeps players coming back. It must be central, not a side feature.

PART 3: WHAT I WANT YOU TO EXPLORE

A. Evidence. Study at least 25 successful, profitable games on Steam, iOS and Google Play. At least 10 should be pixel art. Favor solo developers and small teams, and hits from 2023–2026 plus evergreen hits. Cover:
- farming sims, and games that pair a farm or base with combat (for example Stardew Valley, Cult of the Lamb, Dave the Diver, Atomicrops, Moonlighter)
- games where the units are plants (for example Plants vs. Zombies)
- turn-based tactics, especially on hex grids
- creature collecting and breeding
- luck and gambling roguelites (for example Balatro, Luck be a Landlord, Slotbound)
- top mobile hits with strong retention
For each: platforms, a profit signal (sales, a revenue estimate, or review count), team size, art style, the core loop in one line, the mechanic that keeps players coming back, and what my game could borrow. Mark any number you couldn't verify.

B. The best gameplay format. Re-evaluate how the farming half and the combat half should work together.
- Compare at least 4 combat formats (hex turn-based tactics, tower defense, an auto-battler with a prep phase, a survivor-like, a deckbuilder, or anything better). Judge each on fit with the pillars, fit with farming, decisions per minute, pixel-art cost for a solo developer, mobile fit, and proof from profitable games.
- Design the dual loop: what you do on the farm, what you do in a fight, how each feeds the other, and what a 30-second, 5-minute and 30-minute session looks like.
- Roguelite or persistent? Do floors stay conquered forever, or does each expedition reset? How do the gardens and the runs coexist?
- The mother plants: what they are, what sustaining one means (feeding them, since everything is food), what they produce (seeds, clones, buffs), and what happens if one is neglected or attacked.
- Floor resources: how unique resources push players to grow different plants on different floors, and why that makes them want the next floor.
- Albie's role: is he the hero in fights, the first mother plant, or both?

C. Camera angles. Compare side-on tilted 2.5D (what I have now), isometric (like Final Fantasy Tactics), top-down (like Stardew Valley) and 3/4 top-down, for both the fights and the garden. Judge each on:
- how readable a hex grid is
- the pixel-art workload (facing directions, tile shapes, height)
- how good the gardens look
- phone screens (portrait or landscape)
- Godot support
Pick one camera for fights and one for the garden, or one for both.

D. RNG and gambling mechanics. This is the hook, so go deep.
- Compare: breeding rolls with unknown traits, seed packs you crack open, mutation rolls, slot-machine reveals, random floor layouts, random events, loot from cleared floors, critical hits, risk-and-reward gambles (double or nothing), and rarity tiers.
- What makes randomness exciting instead of unfair: control over the odds, pity timers, showing the odds, and never letting one bad roll kill a run.
- Pick the 2–3 RNG mechanics that should define the game, and explain how they tie into farming, combat and the mother plants.
- Recommend a business model per platform (premium vs. free-to-play), and explain the store rules on paid random rewards, so the gambling hook doesn't backfire.

E. Retention: "one more run" hooks, daily or offline growth in the garden, collection goals, and long-term goals.

PART 4: WHAT TO DELIVER
1. A 5-line executive summary.
2. Tables for the evidence and for every comparison.
3. Your recommended design: the core loop, the combat format, the camera, the 2–3 defining RNG mechanics, the mother-plant and floor-garden system, and the platform plan.
4. What the first 30 minutes feel like for a new player.
5. Tiers of change: minimal (what to change in the current build), moderate, and drastic.
6. A 2-week prototype plan in Godot for one developer plus an AI coding assistant, and what to measure with 5–10 fresh players.
7. The decisions you recommend I lock now, and up to 5 open questions only I can answer.

Be blunt. If any of my locked decisions is a mistake, say so and explain why.
