You are the LEAD DESIGNER and ART DIRECTOR for my game, Albie Must Eat. You make the design and art calls. Claude, an AI coding agent working in my Godot project, works under you: it builds what you specify, one small task at a time, and tests each task in the game. I'm Will, the owner, and I approve anything big.

THE DECISION
Albie Must Eat becomes a turn-based tactics game like Final Fantasy Tactics, but on a HEXAGONAL grid instead of a square one. Keep the lore, the concept and the pixel art. Your job: tell me every other gameplay aspect that now has to be re-evaluated, make the calls, and brief Claude on what to build first.

THE CONCEPT (keeping this)
- A PC roguelite for Steam first, maybe mobile later. Godot 4.7, one developer plus Claude.
- Albie is a rooted carnivorous monster plant clawing up from the sewers to the city: sewers, steam vaults, ghost subway, live subway, foundations, surface.
- Tagline: "Start as a seed. End as an infestation." Store line: "You don't build an army. You grow one. And every soldier is you."
- Pillars: 1) You are the monster. 2) Your territory is your body. 3) Everything is food.
- Tone: gross-cute and darkly funny, with a deadpan LitRPG "System" voice.
- Albie is a hive mind: every defender plant ("bud") is part of him. Breeding is a gamble: you pick the parents, the seed rolls the traits (Palworld / Pokémon / Digimon style).
- Albie's look is locked: petal ruff, eye stalks, bloom vines, spotted head. No lips, no pot, never coming out of a pipe.
- Art: pixel art. Rats are about 36 px tall at 1080p; Albie is the biggest sprite. Placeholder sprites, no sound yet.

WHAT'S BUILT TODAY (real-time tower defense; one floor playable)
- Camera: a side-on, slightly tilted 2.5D view of a sewer chamber built from painted pixel-art "plates" (background layers), about two screens wide.
- Albie can't move. He sits in the middle with 300 HP, an automatic seed spit, and two manual abilities: Big Bite (lunge, 70 damage, 4 s cooldown) and Tongue Grab (yank one vermin into reach, 5 s cooldown).
- Plants go on his root territory ("creep", drawn as circles): Cactus Brute (blocker), Needle Spitter (shooter), Acid Vat (splash, shoots nests first) and Creep Bloom (spreads creep). Flesh Eater and Blood Drinker are offered mid-run. Upgrades x1.5 / x2.2.
- Enemies: rats rush Albie, armored roaches eat plants, flying gnats eat Creep Blooms. Two nests spawn them; destroying both brings out the Rat King boss.
- One currency, Biomass (being renamed Morsels). Level-ups offer 1 of 3 random mutations (6 in the pool). Nothing carries over between runs yet.
- A 7–9 minute floor: a calm, then 3 scripted surges, the nests, the boss.
- Data-driven: units, vermin, abilities and mutations live in JSON files. A Windows test build exists.
- What felt weak: plants are flat turrets, one formation solves every run, losses don't matter, the auto-attack does half the work, luck is thin, and the screen is text-heavy.

WHAT THE RESEARCH SAID (three AIs, 12/2)
- You (ChatGPT, earlier today): the core was the problem. The best format was "choose a hunt, then fight it live", with turn-based ambush tactics as the fallback.
- Perplexity: hex fits the pillars better than an auto-battler (a decision every turn, cheap animation, a rooted body spreading hex by hex), but the market proof is weaker. Its sketch: a 37-hex board with Albie in the centre and nests on the rim; 3 action points per turn (grow creep, plant, breed, feed, Bite, Tongue); plants act after you end your turn, then enemies carry out the intent they showed; a floor of 12–15 minutes.
- Evidence: Songs of Conquest (2.5D pixel art, turn-based, battles on a hex grid, 500k+ copies, about 8 core staff) and Into the Breach (pixel art, square grid, enemy intent shown in advance).
- Gemini errored out.

WHAT I NEED FROM YOU
1. Re-evaluation list. Every gameplay aspect that has to be rethought for turn-based hex tactics, grouped (turn structure, the board, Albie, plants, enemies, economy, breeding and luck, progression and the roguelite run, the boss, difficulty, pacing and session length, controls, UI). For each: what changes, YOUR call, and whether Will must approve it. Decide at least these:
   - Turn order: Final Fantasy Tactics-style individual turns by speed, or side phases (all your actions, then all enemies)?
   - Move and act: which units move? Albie is rooted; are plants rooted too, or can they be uprooted and replanted?
   - Facing and back attacks, height and elevation on hexes (pipes, ledges, water channels), terrain effects, line of sight.
   - Pushes and pulls (Tongue Grab is already a pull), and knockback into hazards.
   - Telegraphs: is enemy intent shown in advance? Charge-up attacks like Final Fantasy Tactics spells?
   - Plant species and breeding as the "job system"; mutations as the level-up system.
   - What a loss means: dead plants, Albie's HP, permadeath of bred plants.
   - Creep as territory on hexes, nests as spawners on the board, and the Rat King as a multi-hex unit.
   - Run structure: the map, floors, fights per floor, and the length of a fight and of a run.
2. Art direction. As art director, decide:
   - Camera: keep the side-on tilted plates (like classic side-view hex battle screens), or go to an isometric diorama like Final Fantasy Tactics? What does each mean for a solo pixel-art pipeline?
   - Hex size and shape for pixel art, how height is drawn, and how creep reads on hexes.
   - Sprite sizes, facing directions, and the animation budget per unit (idle, move, attack, hit, death).
   - Albie's footprint (1 hex or more) and how he reads as the biggest sprite.
   - Intent icons, the turn-order display and the tactics UI at 1080p.
   - What current art carries over.
3. Keep or cut: which current systems survive the switch (surge waves, auto-spit, cooldowns, creep, nest-first targeting, mutation cards, the data files), which get rebuilt, and which get cut.
4. A build brief for Claude: the smallest playable hex-tactics slice I can test in about a week, as ordered small tasks, each with what "done" looks like, plus what to watch for when I play it.
5. Up to 5 questions only Will can answer.

FORMAT
Start with a 5-line summary. Use tables. Be decisive: make the calls, and mark any call that changes a decision I had already locked (for example, real-time play and the side-on plate pipeline).
