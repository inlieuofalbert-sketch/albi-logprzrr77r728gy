Following up on your last answer (tower defense vs. turn-based, and "choose a hunt, then fight it live"). This is a bigger research round on Albie Must Eat. Please think hard and USE WEB SEARCH for the research part. My developer (Claude, who builds and playtests the game) wrote the current-build details below, so they match the real game. The two attached screenshots are the current build: a mid-surge view (surge 3) and the Rat King fight.

WHAT I NEED
I'm keeping the lore and the concept. But the GAMEPLAY still feels weak, even after several tuning passes and the ideas we've discussed. I based a lot of the design on Slotbound, and now I'm not sure that was right. Research the most successful games on Steam, Google Play and the iOS App Store that are relevant to mine, work out WHY their gameplay works, then propose gameplay changes for my game, from minimal tweaks to drastic redesigns, that keep the lore and concept. Settle the format question with evidence: real-time tower defense, turn-based, "choose a hunt then fight live", an autobattler, or something else.

THE CONCEPT (keeping this)
- Albie Must Eat: a PC roguelite (Steam first, Godot 4.7, solo dev plus an AI coding assistant).
- Albie is a rooted carnivorous monster plant clawing his way up from the sewers to the city above: sewers, then steam vaults, ghost subway, live subway, foundations, surface.
- Tagline: "Start as a seed. End as an infestation." Store line: "You don't build an army. You grow one. And every soldier is you."
- Pillars: 1) You are the monster. 2) Your territory is your body. 3) Everything is food.
- Tone: gross-cute, darkly funny, with a deadpan LitRPG "System" voice ("Your previous meal has been classified as an appetizer.").
- Albie is a hive mind: every defender plant ("bud") is part of him. Breeding plants is a roll: you pick the parents, the seed decides.

CURRENT GAMEPLAY (as built; only layer 1 is playable)
- Albie is rooted in the middle of a two-screen sewer chamber. A vermin nest sits ~15 m to each side.
- He has 300 HP and an automatic seed spit, plus 2 manual abilities: Q Big Bite (lunge, 70 damage, 4 s cooldown, +3 currency on a kill) and E Tongue Grab (yank one vermin into reach, 5 s cooldown).
- One currency, Biomass (being renamed Morsels). Start with 60. Earned from kills, surge rewards, and +40 per nest.
- Buds are planted on his root territory ("creep") with F1–F6:
  - Cactus Brute (25, blocker)
  - Needle Spitter (22, shooter)
  - Acid Vat (28, splash; shoots nests first; the nest-buster)
  - Creep Bloom (12, spreads territory)
  - Flesh Eater and Blood Drinker, offered mid-run
  - Upgrades multiply stats ×1.5 / ×2.2. Buds can be moved between surges.
- Vermin have jobs: rats and runner rats rush Albie, armored roaches eat buds, flying gnats eat Creep Blooms.
- Flow: a 60 s calm, then 3 scripted surges of 3 waves (50–55 s calms between). Spread toward each nest and plant an Acid Vat by it to destroy it (700 HP). Overtime surges while nests live. The boss (the Rat King, 1000 HP) climbs out of the last nest: a 30–40 s fight. A layer takes about 7–9 minutes.
- Level-ups: pick 1 of 3 random mutations (6 in the pool, 3 paths: Devourer / Rootwright / Broodmind), 4–6 picks per layer.
- Death: Albie regrows and a fresh run starts. Nothing carries over yet.
- Placeholder art, no sound.

WHAT FEELS WEAK (my playtests plus my developer's notes)
- It feels like something core is missing; the system itself, not the numbers.
- The plants feel like flat turrets. Losses don't matter. The start is too easy (60 Biomass buys exactly the obvious opening).
- One formation (a Creep Bloom plus an Acid Vat at each nest) solves every run. Every run asks the same question: "kill two nests, then the boss."
- Albie's auto-spit does about half the work, so Q and E feel like "press when ready", not skill.
- Luck is thin (only the 3 mutation cards). I want luck and gambling to be part of the identity.
- The UI is text-heavy, the nests sit at the screen edges so you constantly pan, and there's no audio.

IDEAS ALREADY ON THE TABLE (from earlier rounds; critique them too)
- "Release Scent": you start each surge yourself; no passive gains while you prepare.
- Breeding: 2 parents, then a clue, then a reveal. Hybrids roll traits, and the count is unknown, Palworld / Pokémon / Digimon style. Examples:
  - Cactus Brute × Acid Vat = Blister Brute (acid retaliation when bitten)
  - Needle Spitter × Acid Vat = Blowpipe (tags a vermin; it bursts when it dies)
- Hybrids start as juveniles and mature by being fed ("Feed me" toggle: Big Bite meals go to the plant instead of to currency). Pollen is saved when a plant takes root, so dead plants can still be parents.
- A Mother Tree that clones a favorite plant. Cleared floors become gardens that keep being fed by leftover vermin and empower later floors.
- "The Menu": a between-runs page of tastes, species and crosses to chase, so every run has a goal ("I need a roach for the plant I'm breeding").
- The boss ending: Albie's roots devour the Rat King.
- Your latest idea: Albie chooses what comes to dinner. Before each surge, pick between offers (lure the armored roaches, or lure a gnat swarm carrying pollen), then a short live hunt, then breed at the break.

THE RESEARCH I WANT (use web search, include current data)
1. At least 25 successful games across Steam, Google Play and iOS. Prioritize 2023–2026 hits, plus evergreen long-term hits. For each:
   - platform(s)
   - a success signal (review score/count, sales, downloads or grossing rank if known)
   - its core loop in one line
   - the single mechanic that makes it addictive
   - what Albie could borrow
2. Start with Slotbound: what it is, how well it did, what makes it fun, and where it falls flat. I borrowed from it and want to know what to keep and what to drop. Then cover these categories:
   - tower defense and roguelite TD (e.g. Bloons TD 6, Kingdom Rush, Plants vs. Zombies, Thronefall, Rogue Tower, Isle of Arrows, Ball x Pit, The Tower: Idle Tower Defense, Rush Royale, Arknights)
   - breeding / creature collecting, especially breeding roguelikes (e.g. Mewgenics, Palworld, Cassette Beasts, Slime Rancher, Monster Sanctuary)
   - "you are the monster / you spread" games (e.g. Plague Inc., Carrion, Creeper World, Legend of Keepers, Dungeon Keeper-likes, Spore)
   - survivor-likes and auto-battlers (e.g. Vampire Survivors, Brotato, Super Auto Pets, Backpack Battles)
   - luck / gambling roguelites (e.g. Balatro, Luck be a Landlord, Peglin)
   - garden / farm / base loops tied to runs (e.g. Cult of the Lamb, Dome Keeper, Against the Storm)
   - top mobile hits in TD, merge, idle and roguelite action (e.g. Archero, Survivor.io)

   Verify these, drop any that don't fit, and add better ones I've missed.
3. Patterns: what the hits have in common that my game lacks. Consider decision density, build variety, risk and reward, the gambling "reveal" moment, meta-progression and "one more run" hooks, session length, readability, and streamability.

THEN PROPOSE GAMEPLAY CHANGES IN 3 TIERS (keeping the lore and concept)
- Tier 1, minimal (about 2 weeks, current build): 6–8 changes, each with the game that proves it works.
- Tier 2, moderate (about a month): rework 1–2 core systems.
- Tier 3, drastic: at least 4 genuinely different core gameplay loops that keep Albie, the sewer-to-surface climb, eating, his plants and breeding. Examples to spark ideas (don't limit yourself):
  - a survivor-like where Albie's buds are his weapons
  - a grid merge-and-breed TD
  - a deckbuilder of seeds
  - a slot-machine / luck garden
  - a real-time territory-spread strategy where creep is your health
  - an auto-battler of plant creatures

  For each: the 60-second loop, what we keep from the current build, the effort for a solo dev with an AI coder, the risks, which successful games prove it, and its Steam vs. mobile fit.
- Finally: pick ONE recommendation and give a 2-week prototype plan, with what to measure in a playtest of 5–10 fresh players.

CONSTRAINTS
- Solo developer plus an AI coding assistant, Godot 4.7, placeholder art for now.
- December fun test (one playable floor), then a go / iterate / pivot decision. Steam first; mobile maybe later.
- Keep: Albie, the lore and tone, the climb from sewer to surface, eating as the core verb, plants as part of Albie, and breeding as a roll.

FORMAT
Start with a 5-line executive summary. Use tables for the research and tiers. Be blunt; tell me if my current core is the problem.
