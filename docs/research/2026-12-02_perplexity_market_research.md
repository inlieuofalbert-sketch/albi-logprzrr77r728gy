# Perplexity market research and gameplay redesign (2026-12-02)

Source: Perplexity (signed out, default search model, about 28 s), answering `docs/prompts/2026-12-02_research_gemini_perplexity.md` (no screenshots: the browser pane can't attach files). Copied verbatim. Figures and links are Perplexity's own; rows marked † are from its background knowledge, unverified. Spot-check: the Backpack Hero row's link points to Luck be a Landlord's Gamalytic page, so treat that row's numbers as unsourced.

---

## Executive summary

1. Your core is part of the problem. A stationary Albie behind placed turrets, with auto-attack doing half the work, is the weakest version of a tower defense (TD) loop. The "you are the monster" pillar isn't in the loop.
2. The hits I found share one trait. Between fights the player makes dense, build-defining choices, and a random reveal puts a little gamble on each one. Examples are Slotbound, Luck be a Landlord, Backpack Battles, Ball x Pit and Balatro.
3. Slotbound proves the market for luck plus pixel art plus a small team, but it doesn't prove your design. Its biggest English complaint is too much RNG, which is a warning for your reveal.
4. Keep breeding, but make it the main decision loop on a grid that is Albie's body. Cut "pick parents, get a clue, reveal" down to a single, fast reveal.
5. Recommended: a "Body Garden" auto-battler. You grow, breed and arrange plants on Albie's body in a prep phase. A short wave then plays out, and Albie's Bite and Tongue act as live rescue tools. I give a 2-week prototype plan at the end.

Caveat: I ran two rounds of searches. Rows marked † come from my background knowledge, not sources I checked this session. Treat those as unverified.

## Evidence table

| Game | Platforms | Profit signal | Team / art | Core loop and hook | What Albie could borrow |
|---|---|---|---|---|---|
| Slotbound | Steam | $1.33M gross in week 1, 200k+ copies in about 6 days  [dev](https://dev.ua/en/news/sloty-na-vaibkodi-krutiatsia-hroshi-v-steam-mutiatsia-1795681587) | Solo first-timer, pixel graphics  [steamdb](https://steamdb.info/app/4459590/info/) | Spin a 3x3 slot to summon units, absorb weaker units into stronger ones, then auto-battle waves  [slotbound](https://slotbound.net/). Hook: the desperate jackpot spin  [store.steampowered](https://store.steampowered.com/app/4459590/Slotbound/). | The reveal and absorb-to-upgrade. Avoid the RNG frustration. |
| Luck be a Landlord | Steam, mobile† | About 822k copies, about $4.7M est.  [gamalytic](https://gamalytic.com/game/1404850) | Solo†, pixel | Slot-machine deckbuilder. Hook: symbol synergies that snowball. | Adjacency synergies, where a plant's value depends on its neighbours. |
| Backpack Hero | Steam | About 603k copies, about $7.9M est.  [gamalytic](https://gamalytic.com/game/1404850) | Solo†, pixel | Inventory-grid roguelite. Hook: spatial packing puzzle. | Plants on a grid as spatial puzzle pieces. |
| Backpack Battles | Steam | 640k units in the first month  [newsletter.gamediscover](https://newsletter.gamediscover.co/p/how-backpack-battles-sold-650k-copies) | 2 people  [wnhub](https://wnhub.io/news/finance/item-43464), pixel-style | Build a bag, then auto-fight. Hook: shop rolls plus recipes. | The prep-phase-then-auto-fight format and combine recipes. |
| Vampire Survivors | Steam, mobile | About 6.5M copies, about $26M est.  [raijin](https://raijin.gg/app/1794680/Vampire_Survivors); mobile $2.3M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Started solo  [reddit](https://www.reddit.com/r/ItsAllAboutGames/comments/1s4mbcg/this_is_how_games_are_born_vampire_survivors_was/), pixel | Move while weapons auto-fire into swarms. Hook: the screen fills with your build. | Swarms of tiny sprites and evolutions. |
| Brotato | Steam, mobile | 3.7M units, $12.7M  [app.sensortower](https://app.sensortower.com/vgi/game/brotato); mobile $2.8M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Solo (Blobfish), pixel-style | Arena survivor with shop and item stacking. Hook: build stacking. | Short runs and a shop between waves. |
| Ball x Pit | Steam, console, mobile | 2M copies  [icon-era](https://icon-era.com/statistics/roguelike-sales/); 300k in 5 days  [pcgamer](https://www.pcgamer.com/games/roguelike/ball-bouncing-city-building-off-the-wall-roguelike-ball-x-pit-is-a-huge-hit-selling-300-000-copies-in-just-its-first-five-days-on-sale/) | Small team, pixel | Ball-breaker plus base building. Hook: fusing balls. | Fusion as the headline mechanic. |
| Balatro | Steam, mobile | 7M+ units  [icon-era](https://icon-era.com/statistics/roguelike-sales/); mobile $22.2M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Solo†, 2D | Poker deckbuilder. Hook: multiplicative joker combos. | Multipliers and clear scoring feedback. |
| Slay the Spire 2 | Steam | 7.1M copies in 4 months  [icon-era](https://icon-era.com/statistics/roguelike-sales/) | Small studio†, not pixel | Deckbuilder with branching map. | Visible upcoming choices. |
| Slay the Spire (1) | Mobile | $12.5M mobile  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Not pixel | Deckbuilder. | Same as above. |
| CloverPit | Steam | Over 1.7M copies  [icon-era](https://icon-era.com/statistics/roguelike-sales/) | Small team†, low-fi 3D | Slot-machine roguelite. | Proof that luck and gambling is a selling identity. |
| Mewgenics | Steam | 1.8M copies  [icon-era](https://icon-era.com/statistics/roguelike-sales/) | Small team†, hand-drawn 2D | Cat breeding and tactics. | Breeding as the long-term hook. |
| Hades | Steam, console | 9M+ copies  [icon-era](https://icon-era.com/statistics/roguelike-sales/) | Studio, not pixel | Action roguelite. | Meta-progression with story. |
| Peglin | Steam, mobile | Mobile $1.1M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Small team†, pixel | Pachinko-style orb roguelite. | A physics "luck you can aim" feel. |
| Dead Cells | Steam, mobile | Mobile $6.1M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Studio, pixel | Action roguelite. | Evergreen; readable at small sprite size. |
| Kingdom Two Crowns | Steam, mobile | Mobile $2M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Small team†, pixel | Coin-driven side-scrolling kingdom builder. | Side-on lanes and a single currency. |
| Survivor.io | iOS, Google Play | $75M and 37M downloads in 2 months  [mobilegamer](https://mobilegamer.biz/two-months-in-survivor-io-passes-75m-from-37m-downloads/) | Habby, not pixel | Mobile survivor-like. | Mobile benchmark for the survivor format. |
| Archero | iOS, Google Play | Mobile earner, but I only saw a $100k–$500k one-month US iOS estimate  [app.sensortower](https://app.sensortower.com/overview/1453651052?country=US) | Habby, not pixel | Move-and-shoot roguelite. | Benchmark only. |
| Soul Knight | Mobile | Listed among top mobile roguelites  [mobilegamereport](https://www.mobilegamereport.com/articles/mobile-roguelite-tier-list); no revenue verified | Pixel | Manual-aim shooter. | Short sessions on mobile. |
| Dome Keeper† | Steam | Not verified | Small team, pixel | Dig for resources, then defend the dome. | A mine-then-defend rhythm. |
| Rogue Tower† | Steam | Not verified | Solo, pixel-style | Roguelite TD. | Build variety in TD. |
| Rush Royale† | Mobile | Not verified | Studio, not pixel | PvP merge-TD. | Merge on a grid. |
| Palworld† | Steam | Not verified | Studio, 3D | Creature collecting. | Trait inheritance. |
| Pokémon and Digimon† | Console | Not verified | Studio, not pixel | Collect and breed. | Not directly relevant here. |
| Stardew Valley† | Steam, mobile | Not verified | Solo, pixel | Farm loop. | The garden-as-meta idea. |
| Dredge† | Steam, mobile | Mobile $1.9M  [mobilegamer](https://mobilegamer.biz/the-indie-games-quietly-making-millions-on-mobile/) | Small team, 3D | Fish and sell by day, dread by night. | Catch-and-sell rhythm. |

## What the data says

**Which formats pay in pixel art.** The pixel-art hits I found are mostly survivor-likes (Vampire Survivors, Brotato) and auto-battler or "build then watch" games (Slotbound, Backpack Battles, Backpack Hero, Luck be a Landlord). Ball x Pit is a fusion twist on a ball-breaker. My explanation, which is inference, not sourced:

- Few animation frames carry the whole game.
- Numbers and icons give the feedback.
- Swarms of small sprites are cheap to draw and look impressive.

Roguelike Steam gross revenue was about $400M in 2025, up 80%. The category is healthy. [icon-era](https://icon-era.com/statistics/roguelike-sales/)

**Risks for a solo pixel developer.** Avoid these:

- Full-body character animation with many directions.
- Large readable bosses with many attack states.
- Real-time TD with many enemy types, each needing walk, attack and death animation.
- Anything where the screen can't be read.

Your Albie is the largest sprite, and the game has many enemy and plant types. Your current design is closer to this risky end than the winners are.

**Patterns your game lacks.**

- **Decision density.** Hits give a choice every 5–20 seconds. You mostly give one formation puzzle, and it has one answer.
- **Build variety.** Winners have synergy systems (Backpack, Landlord, Balatro). You have turrets and x1.5 or x2.2 upgrades.
- **Gamble on the reveal.** You only have mutation cards.
- **Meta-progression.** Nothing carries over yet.
- **Session length.** Slotbound runs 30 waves. Your 7–9 minute floor is fine, but it needs a hook for another run. [cixgaming](https://cixgaming.com/articles/slotbound-first-look/)

## Slotbound: what works and what doesn't

**Works:**

- A fast summon, absorb and promote loop. [slotbound](https://slotbound.net/)
- A demo whose feedback validated the game. [invenglobal](https://www.invenglobal.com/articles/29038/slotbound-sold-200000-copies-made-solo-by-first-time-developer)
- Strong response from China, where about half of the reviews come from. [invenglobal](https://www.invenglobal.com/articles/29038/slotbound-sold-200000-copies-made-solo-by-first-time-developer)

**Doesn't work:**

- Review scores split by language. English is 92% positive, but Simplified Chinese is 75%. [cixgaming](https://cixgaming.com/articles/slotbound-first-look/)
- 13 of 23 negative English reviews mention luck or RNG, and players say runs end because the spins never gave them a strong unit. [cixgaming](https://cixgaming.com/articles/slotbound-first-look/)
- Complaints about low drop rates for Legendary and Prism units. [invenglobal](https://www.invenglobal.com/articles/29038/slotbound-sold-200000-copies-made-solo-by-first-time-developer)
- Clones appeared quickly after launch. [invenglobal](https://www.invenglobal.com/articles/29038/slotbound-sold-200000-copies-made-solo-by-first-time-developer)
- It was AI-assisted, and the developer says so openly. [tweaktown](https://www.tweaktown.com/news/114914/this-vibe-coded-indie-game-from-a-first-time-solo-developer-has-raked-in-over-dollars1-million-on-steam/index.html)

Basing your design on it wasn't wrong, but copying a slot machine isn't the lesson. The lesson is to put chance on the reveal while the player keeps control, by letting them influence the odds. You pick the parents, so your premise already does this.

## Format verdict

- **Real-time TD:** This is where your current weakness lies. Turrets have no personality, and every enemy needs animation.
- **Fully turn-based:** It's cheap in animation, but it drops Albie's live Bite and Tongue.
- **"Choose a hunt, then fight it live":** This is a good idea, but only as a short prep step. The risk is that the hunt becomes a second game.
- **Auto-battler with a prep phase:** The evidence is strongest here. Slotbound, Backpack Battles and Backpack Hero all use it, and it's cheap in pixel art.

My pick: a prep phase plus a short auto-fight, with Albie's two abilities as the live part.

## Proposals

### Tier 1: minimal (about 2 weeks)

| Change | Proof |
|---|---|
| Plants hatch with 1–2 random traits (the reveal), with the player choosing which seed to plant | Slotbound reveal  [slotbound](https://slotbound.net/); Backpack Battles shop rolls  [newsletter.gamediscover](https://newsletter.gamediscover.co/p/how-backpack-battles-sold-650k-copies) |
| Adjacency bonuses between plants | Luck be a Landlord synergies  [gamalytic](https://gamalytic.com/game/1404850) |
| A "gross-cute" loot reveal on each nest kill | Balatro-style feedback  [icon-era](https://icon-era.com/statistics/roguelike-sales/) |
| Two or three nest layouts, so one formation no longer solves every run | Brotato variety  [app.sensortower](https://app.sensortower.com/vgi/game/brotato) |
| Make losses matter: a dead plant leaves a "scar" that costs Morsels to heal | Ball x Pit base stakes  [pcgamer](https://www.pcgamer.com/games/roguelike/ball-bouncing-city-building-off-the-wall-roguelike-ball-x-pit-is-a-huge-hit-selling-300-000-copies-in-just-its-first-five-days-on-sale/) |
| Bite becomes the main damage tool, and the auto-spit is reduced | Vampire Survivors-style active build  [raijin](https://raijin.gg/app/1794680/Vampire_Survivors) |
| Harder start: begin with fewer Morsels and one plant | Brotato-style difficulty curve  [app.sensortower](https://app.sensortower.com/vgi/game/brotato) |
| Move nests inward, away from the screen edges, and cut text for icons | Readability fix; no source needed |

### Tier 2: moderate (about 1 month)

- **Rework 1: breeding.** Make it the main economy. Parents merge into a hybrid with random traits, and feeding grows it.
- **Rework 2: choose your dinner.** A 20–30 second hunt before each surge decides which plants and traits you can get.

Proof: Ball x Pit's fusion  and Mewgenics breeding. [icon-era](https://icon-era.com/statistics/roguelike-sales/)

### Tier 3: drastic (four distinct loops)

| Loop | 60-second loop | Keep | Solo pixel effort | Risk | Proof | Steam vs mobile |
|---|---|---|---|---|---|---|
| A. Body Garden auto-battler (recommended) | Grow, breed and place plants on a grid. A wave auto-plays. Bite and Tongue rescue it. | Everything | Low to medium | Auto-battle readability | Slotbound, Backpack Battles  [slotbound](https://slotbound.net/) | Both |
| B. Albie survivor-like | Albie stays rooted. Plants are orbiting weapons that auto-fire at swarms. | Rooted body, eating | Medium | Albie can't move, so the survivor-like gets less dynamic | Vampire Survivors, Brotato  [raijin](https://raijin.gg/app/1794680/Vampire_Survivors) | Both, strongest on mobile |
| C. Seed deckbuilder | Draw seed cards, breed by combining them, fight in a lane. | Breeding | Medium | UI-heavy | Balatro, Slay the Spire  [icon-era](https://icon-era.com/statistics/roguelike-sales/) | Both |
| D. Slot-machine luck garden | Spin the garden to plant and mutate. | Luck identity | Low | Close to a clone of Slotbound | Slotbound, Luck be a Landlord  [cixgaming](https://cixgaming.com/articles/slotbound-first-look/) | Steam first |

I'd skip a real-time territory strategy. It needs many unit types and a lot of animation, and I found no pixel-art solo evidence for it.

## Recommendation: Body Garden

**2-week prototype plan:**

1. **Days 1–3.** Build a 6x4 grid for Albie's body. Place plants by hand and have them auto-fight in a lane.
2. **Days 4–6.** Add the breeding reveal: 2 parents give 1 hybrid with 1–2 random traits.
3. **Days 7–9.** Add adjacency bonuses and 3–4 plant types.
4. **Days 10–12.** Add Bite and Tongue as live rescue tools, with a cooldown cost that makes each use a choice.
5. **Days 13–14.** Add 3 nest layouts, a harder start, and placeholder System-voice lines.

**Measure with 5–10 fresh players:**

- Do they start another run without being asked?
- How many distinct builds do they try in 3 runs?
- Does the reveal moment get a visible reaction?
- Do deaths feel unfair or fair?
- How long until the first confusing moment?
- Can they read the screen without explanation?
- Which plant do they name or remember?
- Where do they use Bite and Tongue, and is it a choice?
