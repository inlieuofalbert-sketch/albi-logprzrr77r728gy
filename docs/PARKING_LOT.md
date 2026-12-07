# Parking lot

Ideas that are good but **not now**. Add new ideas here instead of building them. Review at each milestone.

| Idea | Why parked | Revisit when |
|---|---|---|
| Seed Archive (between-run unlocks) | Locked design, built after December | The single-layer run is fun |
| Hybrid and apex mutations | Need the core 6 proven first | After December playtests |
| Lureweaver (4th mutation path) | Three paths first | If players want more variety |
| Maladaptations (cursed mutations) | Prove normal mutations are fun first | After launch-scope paths exist |
| Root Eruption, Seed Barrage abilities | Unlocks via the Seed Archive | With the Seed Archive |
| Albie relocating himself (uproot and crawl) | Rooted play first | Only if rooted play still feels static after December |
| Reskinning the buds as Albie-buds | Batches of new bud sprites are forbidden in December | After the slice; the look-B mock is the reference |
| B2F and layers 2–5 (Steam Vaults, Ghost Line, Live Line, Foundations) | One layer first | After the go decision |
| Cistern / Old Under-Sewer layers | Cut from the run start | Maybe as a prologue later |
| Breeding / grafting / Root Nursery / roster / loadout | Old Magical Gardener systems | Possibly as Seed Archive content |
| Garden Edit Mode tools, Hub / Codex tabs | Old systems | Not before launch scope |
| Music | SFX first | After the first sound pass |
| Story pass on Story_Foundation_v4 (to fit runs) | Not needed for the demo | Before layer 2 |
| Creep as a band along the tunnel (not circles), drawn to match the plantable area | Circles work for now; ties into the creep-visibility problems (#1, #2) | Creep visibility fix / look-B repaint |
| Show a bud's reach against the nest (e.g. the nest glows when a placed bud can hit it) | First playtest showed buds landing just out of nest range | Feel pass |
| Ability icons for Big Bite / Tongue Grab (the slots are text for now) | Art pass | With Albie's PixelLab sprite / style anchor |
| Queue level-up offers until the current wave ends (or a softer entrance) instead of pausing mid-fight | Playtest problem 32; the Locked rule says "pause on level-up" | Will's call after he plays |
| **Seedling quirks:** every bud rolls a random quirk when it sprouts (common / rare / very rare, plus duds) | Will wants breeding to be RNG; this tests "random plants" in December without a breeding screen | Talk with Will (12/1) |
| **Seed pods:** nests and tougher vermin drop a pod you crack open (jackpot / rare seed / dud) | More luck per run | Talk with Will |
| Big Bite crits; pay Biomass to reroll mutation cards | More luck per run | Talk with Will |
| Random run events (flood, golden rat, sinkhole…) | Will asked about "event traits" | Talk with Will |
| Remove the old pick-your-traits strain templates (`PlantLab.get_active_template`) | Conflicts with "breeding is a roll" | With the breeding rework |
| **Meta-progression: options vs. permanent power vs. "compost"** (Will 12/1: should first runs fail until you upgrade or get lucky? Idea: "better fertilizer from the dead bodies" of the last run, a capped head start). Changes Locked Decision 19 (Seed Archive = options, not power) | ChatGPT's answer (12/1): keep the Seed Archive, no permanent stat upgrades, add a small **non-cumulative "Recycled Nutrients"** bonus: +1 starting Biomass per 5 kills in the last failed run, max +12 (one Creep Bloom), next run only, behind an on/off flag so the fun test can compare. Later: a rolled "Compost Bloom" gift, "Genetic Memory" (one old mutation guaranteed in the first offer). Run #1 stays winnable | Will's go |
| **Turn-based on a hex grid (Will, 12/2 08:47: "turn-based, but instead of a square, it's hexagonal").** Will's preferred direction for the format question. Fits the rooted hero (Albie is the centre hex), "your territory is your body" (creep spreads hex by hex), and breeding adjacency (6 neighbours). A side-on, tilted camera over a hex floor is the classic side-view hex battle screen, so the sewer plates can stay. Changes Locked Decisions (real-time TD) | Being researched: Gemini (`docs/prompts/2026-12-02_research_gemini_hex.md`) and a Perplexity follow-up | Will's go after the research digest |
| **Call the next surge early** (Will 12/2: "is there a quick wave start"). Players can't yet; only test keys (Ctrl+F11 skip to the warning, Ctrl+F10 surge now, editor only). Idea: during a calm press N or click the surge timer to jump to the 15 s warning, +1 Biomass per 5 s skipped. ~30 min | Offered, Will said "save" | Next build task if Will says go |
| **Albie modes** (Will 12/2 18:03: "maybe he has a passive mode, an battle mode the drainsa resource fixed cost per second or something"). A calm form and a battle form; the battle form costs a fixed amount of a resource while it is on. The hex test is turn-based, so the cost would be per turn. Art prompts for the two forms are in the 12/2 chat | Not in the hex test | Will's decision after the first playtest |
| **The quilt as a game screen** (Claude, 12/2 evening, from Will's root quilt design). The round root pattern could be the floor map (centre is the pot, each ring a floor further down) or the growth screen (each flower an unlock). The plush's quilt would then match a screen in the game. | Idea only. |
| **At most one living Sluiceback at a time** (ChatGPT B3F/B4F design, 12/6). A per-kind cap on arrivals. | Add only if seeds show repeated early double-heavy encounters on B4F | After the B4F playtest |
| **Root Roaches sever creep or steal corpses** (ChatGPT B3F/B4F design, 12/6). | Would make B3F's split-pressure test harder to read | A later floor |
| **The B4F sluice gate opens and redirects enemies** (ChatGPT B3F/B4F design, 12/6). Needs rules for planting legality, movement and corpses in transit | Static floor first | After B4F plays well |
| **Sluiceback windup** (12/6): a visible attack windup that delays its hit. Mobs hit on cooldown today; a delayed hit is a new mechanic | Stand-in art has no windup clip | With the Sluiceback's own 8D pack |
