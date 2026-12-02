I'm a solo developer making a PC game, and I need a deep research report. Please use Google Search and cite your sources.

PURPOSE
Research and establish DIFFERENT GAMEPLAY for my game by studying successful, PROFITABLE games on Steam and the App Store (Google Play too). I'm keeping the lore and the concept, but the gameplay feels weak. The game is made in PIXEL ART, so take that into account throughout: favor evidence from pixel-art games, and judge every gameplay idea by how well it suits pixel art (readable at small sprite sizes, a small animation budget, swarms of small sprites, clear UI).

MY NEW DIRECTION (research this hardest)
I'm leaning toward TURN-BASED play on a HEXAGONAL grid instead of a square one. Test this idea against the evidence, and if it holds up, design it. If it's a mistake, tell me bluntly why.

THE CONCEPT (keeping this)
- Title: Albie Must Eat. A PC roguelite for Steam first, maybe mobile later. Godot 4.7; one developer plus an AI coding assistant.
- Albie is a rooted carnivorous monster plant clawing his way up from the sewers to the city above: sewers, steam vaults, ghost subway, live subway, foundations, surface.
- Tagline: "Start as a seed. End as an infestation." Store line: "You don't build an army. You grow one. And every soldier is you."
- Pillars: 1) You are the monster. 2) Your territory is your body. 3) Everything is food.
- Tone: gross-cute and darkly funny, with a deadpan LitRPG "System" voice ("Your previous meal has been classified as an appetizer.").
- Albie is a hive mind: every defender plant ("bud") is part of him. Breeding plants is a roll: you pick the parents, the seed decides the traits.
- Art: pixel art. A side-on, slightly tilted (2.5D) view of a dark pixel-art sewer with cold light shafts. Pixel-art sprites: rats are about 36 px tall at 1080p; Albie is the biggest sprite on screen. Placeholder sprites and no sound yet.

CURRENT GAMEPLAY (real-time; only the first floor is playable)
- Albie can't move. He sits in the middle of a two-screen sewer chamber, with a vermin nest about 15 m to each side.
- He has 300 HP, an automatic seed spit, and 2 manual abilities: Q Big Bite (lunge, 70 damage, 4 s cooldown, +3 currency on a kill) and E Tongue Grab (yank one vermin into reach, 5 s cooldown).
- One currency, Biomass (being renamed Morsels). Start with 60. Earned from kills, surge rewards, and +40 per nest destroyed.
- Defender plants are planted on his root territory ("creep") with hotkeys:
  - Cactus Brute (cost 25): blocker
  - Needle Spitter (22): shooter
  - Acid Vat (28): splash damage; shoots nests first
  - Creep Bloom (12): spreads the territory
  - Flesh Eater and Blood Drinker: offered mid-run
  - Upgrades multiply stats x1.5 / x2.2; plants can be moved between surges.
- Enemies have jobs: rats rush Albie, armored roaches eat plants, flying gnats eat Creep Blooms.
- Flow: a 60 s calm, then 3 scripted surges of 3 waves. You spread toward each nest and plant an Acid Vat by it to destroy it. When the last nest dies, a boss (the Rat King) climbs out: a 30–40 s fight. A floor takes 7–9 minutes.
- Level-ups: pick 1 of 3 random mutations (6 in the pool). Death: a fresh run; nothing carries over yet.

WHAT FEELS WEAK
- Something core is missing: the system itself, not the numbers.
- The plants feel like flat turrets, losses don't matter, and the start is too easy.
- One formation (a Creep Bloom plus an Acid Vat at each nest) solves every run, and every run asks the same question.
- The automatic attack does about half the work, so the manual abilities feel like "press when ready".
- Luck is thin (only the mutation cards). I want luck and gambling to be part of the identity.
- The screen is text-heavy, and the nests sit at the screen edges.

IDEAS ALREADY ON THE TABLE (critique them too)
- Breeding: pick 2 parents, get a clue, then a reveal. Hybrids roll traits, and the number of traits is unknown, Palworld / Pokémon / Digimon style. Examples: Cactus Brute x Acid Vat = Blister Brute (acid when bitten); Needle Spitter x Acid Vat = Blowpipe (tags an enemy that bursts when it dies).
- Young hybrids mature by being fed: you give up your own meal to feed them.
- A Mother Tree that clones a favorite plant. Cleared floors become gardens that keep feeding you.
- "The Menu": a between-runs page of foods, species and crosses to chase.
- Choosing your dinner: before each fight, pick which prey to lure (for example, dangerous armored roaches vs. a gnat swarm carrying rare pollen).
- I based much of the design on Slotbound (2026, a slot-machine summoning defense roguelite) and I'm now unsure that was right.

THE RESEARCH I WANT
1. At least 25 successful, profitable games from Steam, the App Store and Google Play, with at least 10 of them pixel art. Prioritize 2023–2026 hits plus evergreen hits, and successes by solo developers or small teams. For each:
   - platforms
   - a profit signal (reported sales or revenue, an estimate, grossing rank, or review count as a proxy)
   - team size
   - art style
   - its core loop in one line
   - the single mechanic that makes it addictive
   - what my game could borrow
2. Cover these areas:
   - turn-based tactics and strategy, especially on hex grids
   - tower defense and roguelite TD
   - creature collecting and breeding
   - "you are the monster / you spread" games
   - auto-battlers and survivor-likes
   - luck / gambling roguelites
   - top mobile roguelites
   - Slotbound itself: what works and what doesn't
3. Turn-based on a hex grid:
   - Which profitable games are turn-based on a hex grid (or on any grid), and what made them work? Favor pixel art and small teams.
   - Hex vs. square: readability, movement and range, adjacency (6 neighbours instead of 4 or 8), pathing, and drawing hex tiles in pixel art.
   - How turn-based hits keep every turn interesting: enemy intent shown in advance, pushes and knockback, few units, short battles.
   - How to keep luck and gambling (breeding reveals, mutation rolls) in a turn-based game without making losses feel unfair.
   - How my side-on, slightly tilted 2.5D camera can show a hex floor grid clearly (classic side-view hex battle screens did this).
4. Pixel art: what gameplay formats have been most profitable in pixel art and why? Which formats are risky for a solo developer working in pixel art?
5. Patterns: what the hits have in common that my game lacks (decision density, build variety, risk and reward, the gambling "reveal", meta-progression and "one more run" hooks, session length, readability, streamability, price point).

THEN PROPOSE GAMEPLAY (keeping the lore and concept)
- Design the turn-based hex version in detail:
  - board size and shape
  - what happens in one turn: the player's actions and what they cost
  - Albie stays rooted: Big Bite and Tongue Grab as turn actions
  - how plants are placed, how they act, and how the root territory spreads hex by hex
  - 4–6 enemy types, each with the intent it shows before acting
  - breeding and its reveal
  - the nests and the Rat King boss
  - how long a turn, a fight and a floor take, and how a run is structured
- Settle the format question with evidence: turn-based on a hex grid vs. real-time tower defense (what I have now), an auto-battler with a prep phase, and "choose a hunt then fight it live".
- Give 2–3 alternative core loops in case turn-based hex is the wrong call. For each: the 60-second loop, the effort for a solo developer in pixel art, the risks, proof from profitable games, and the fit for Steam vs. mobile.
- Finally: pick ONE recommendation, give a 2-week prototype plan, and say what to measure with 5–10 fresh players.

FORMAT
Start with a 5-line executive summary. Use tables for the research. Be blunt, and tell me if my current core is the problem.
