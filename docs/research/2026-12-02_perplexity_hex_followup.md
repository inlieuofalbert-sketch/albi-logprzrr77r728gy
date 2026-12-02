# Perplexity follow-up: turn-based on a hex grid (2026-12-02)

Source: Perplexity (signed out, default model, about 25 s), a follow-up in the same thread as `2026-12-02_perplexity_market_research.md`, after Will's direction (08:47): "turn-based, but instead of a square, it's hexagonal." The question is at the bottom.

Copied from the page (converted to Markdown by script, so citation chips shown as text, like "itch+1", were dropped). Figures and links are Perplexity's own; rows and lines marked † are from its background knowledge, unverified. Spot-check: the Wildfrost row's "187k–927k copies" links to a Slotbound article, and the itch.io sentence links to a Wildfrost page, so treat those two as unsourced.

---

## Verdict

Turn-based hex is a better fit for Albie than the auto-battler, with two conditions. Keep the board small, and keep the turn count low. It gives you a decision every turn, and it needs less real-time animation. The "you are the monster" pillar also fits a rooted body that spreads one hex at a time. The costs are real:

- I found no pixel-art, hex, turn-based game that is a verified commercial hit. The evidence is for square-grid tactics and turn-based roguelites.
- Turn-based fights look less spectacular to streamers than swarms do.
- You have to write enemy AI that stays fair.

## 1. Profitable turn-based grid games

Most of the evidence I found is square-grid. Hex hits are mostly large strategy games (†, from my background knowledge, not searched).

| Game | Grid | Profit signal | Team / art | Why it worked |
|---|---|---|---|---|
| Into the Breach | Square, 8x8† | Estimates conflict: 551k paid units  [sensortower](https://app.sensortower.com/vgi/game/into-the-breach), 1.3M copies  [gamalytic](https://gamalytic.com/game/590380), and a $14.1M gross estimate  [steam-revenue-calculator](https://steam-revenue-calculator.com/app/590380/into-the-breach). Another source says $5.5M  [games-stats](https://games-stats.com/steam/game/into-the-breach/). | Small studio (Subset Games), pixel graphics  [gamalytic](https://gamalytic.com/game/590380) | Enemy intent is shown in advance, so the puzzle is positioning†. |
| Wildfrost | Lane-based† | About 380k copies and about $4.5M gross, per an estimate  [coilr](https://coilr.org/game/1811990/sales). Another estimate says 187k–927k copies  [cixgaming](https://cixgaming.com/articles/slotbound-first-look/). | Small team†, hand-drawn | A card-battler with short fights and a clear intent display†. |
| Hoplite† | Hex | Not verified | Solo, minimalist | A tiny hex roguelike where each move is a puzzle. |
| Civilization and Against the Storm† | Hex | Not verified | Large and small studios, not pixel | Proof that hex is readable, but not proof for pixel-art roguelites. |

An itch.io search for hex plus roguelike turned up many small projects, but no sales data. Hex roguelites are a niche with few commercial signals. That is a risk and an opening. [markan](https://markan.games/games/1811990-wildfrost/)

## 2. Hex vs square

| Factor | Hex | Square |
|---|---|---|
| Distance and range | Uniform. Every neighbour is one step away. | Diagonals are ambiguous. |
| Adjacency synergies | 6 neighbours give richer combos. | 4 are simple but limited; 8 inflate the count. |
| Pathing | Clean and symmetrical. | Needs diagonal rules. |
| Pixel-art drawing | Harder. Hex edges don't line up on a pixel grid, and tiles tile less simply. | Easier. |
| Readability in tilted views | Squashed hexes can get muddy. | Easier to read. |

Isometric pixel art uses a 2:1 line pattern, about 26.57°, with tiles repeated from one base tile. One pixel-art guide calls that view poor for direct-input platformers but great for turn-based strategy. For your tilted floor:

- Use flat-top hexes squashed at about 2:1, for example 64x32 px.
- Draw one base tile, and put the outline in the tile edge.
- Mark creep hexes with a clearly different colour, not just texture.
- Keep light from one direction. [itch](https://itch.io/games/tag-hex-based/tag-roguelike)

## 3. Keeping turns tense

From my background knowledge, not searched this session:

- Show every enemy's next action as an arrow or icon.
- Keep unit counts low, with a few big threats instead of a swarm.
- Use pushes and pulls, so positioning is the puzzle.
- Keep fights short.

Your Tongue Grab is already a pull, so it fits.

**Making the gamble feel fair.** Slotbound's lesson is that RNG hurts when it decides whether a run is viable. So:

- Do the breeding reveal in the prep phase, never mid-danger.
- Show the odds and a clue before the reveal.
- Never consume the parents entirely. Return a cutting, or compost for Morsels.
- Add a pity rule: after two weak results, the next one is guaranteed to be good.
- Let the player influence the odds, for example by feeding a parent first.

## 4. Redesign: Body Garden, turn-based hex

**Board.** A radius-3 hex board of 37 hexes. Albie is in the centre, covering the middle hex. Nests sit on the outer ring, not at the screen edges. Creep starts as Albie's hex plus the 6 around him.

**One turn** (3 Action Points, AP):

| Action | AP | Cost or effect |
|---|---|---|
| Grow | 1 | Spread creep to an adjacent hex for 2 Morsels. |
| Plant | 1 | Place a plant on creep for its Morsel cost. |
| Breed | 2 | Pick 2 adjacent plants, then clue, then reveal. |
| Feed | 1 | Give your own Morsels to a young hybrid. |
| Big Bite | 1 | Lunge up to 2 hexes in a line for 3 damage. Kill gives +1 Morsel. 2-turn cooldown. |
| Tongue Grab | 1 | Pull one enemy up to 3 hexes toward Albie. 3-turn cooldown. |

After you end your turn, plants act automatically, then enemies carry out the intent they showed, then new intents appear.

**Enemies (6, each with a visible intent):**

- **Rat:** moves 1 hex toward Albie and bites for 1.
- **Roach:** armored; walks to the nearest plant and eats it. Armor blocks the first hit.
- **Gnat:** flies over plants and targets Creep Blooms.
- **Bloat Beetle:** shows a 1-turn fuse, then explodes on adjacent hexes. Pull it away or kill it first.
- **Rot Leech:** poisons a creep hex, which stops working until cleaned.
- **Pup:** a weak rat spawned by nests every second turn.

**Plants.** Keep your existing five, with hybrids from breeding. Each affects its neighbours in some way, so placement matters.

**Nests and the Rat King.** Nests sit on the rim, and an Acid Vat next to one destroys it. The Rat King appears after the last nest as a 3-hex boss, with an intent that telegraphs a charge. It's a puzzle fight of about 6 turns.

**Timing.** A turn takes 20–40 seconds. A fight lasts 10–14 turns, or about 5–6 minutes. A floor is 2 fights plus a boss, about 12–15 minutes. That's longer than your current 7–9 minutes, so cut to 1 fight plus a boss if you want to stay near 8.

## 5. Blunt comparison and plan

|  | Turn-based hex | Auto-battler grid |
|---|---|---|
| Decision density | Higher | Lower |
| Tension per turn | Higher | Lower |
| Animation cost | Low | Low |
| Streamability and spectacle | Weaker | Stronger |
| Evidence of profit | Square grid only | Strong, e.g. Slotbound |
| Solo AI and balance burden | Higher | Lower |
| Mobile fit | Excellent | Good |

My honest take: the auto-battler has better direct proof of sales. Turn-based hex has the better game for your pillars, but a riskier market case. Choose turn-based hex only if you accept that risk. If you want the safer option, build the auto-battler.

**2-week prototype plan:**

1. **Days 1–2.** Godot hex board (TileMapLayer supports hex tiles†), placeholder tiles, creep spreading.
2. **Days 3–4.** Turn loop with AP, plants that act at end of turn, Rat and Roach with intent arrows.
3. **Days 5–6.** Bite and Tongue as turn actions.
4. **Days 7–9.** Breeding reveal with clue, pity rule, and cuttings.
5. **Days 10–11.** Gnat, Bloat Beetle, Rot Leech, nests on the rim.
6. **Days 12–14.** Rat King, then a playtest with 5–10 players.

**What to measure:**

- Time per turn, and whether it grows over a fight.
- Whether players can say what each enemy will do next.
- Whether they feel a loss was their mistake or the game's.
- Whether the breeding reveal gets a reaction.
- Whether they start another run unprompted.
- Whether the six-neighbour synergies are readable without explanation.

---

## The follow-up question sent

Follow-up. I'm now leaning toward TURN-BASED play on a HEXAGONAL grid instead of a square one. Albie stays rooted in the middle, his root territory spreads hex by hex, plants sit on hexes, and enemies advance each turn. Use web search and the same pixel-art and profitability lens:

1. Which profitable games are turn-based on a hex grid (or any grid), and what made them work? Favor pixel art, solo developers and small teams, with profit signals.
2. Hex vs. square: readability, movement and range, adjacency synergies (6 neighbours instead of 4 or 8), pathing, and drawing hex tiles in pixel art. How do side-on, tilted cameras show a hex floor clearly?
3. How do turn-based hits keep every turn tense (enemy intent shown in advance, pushes, few units, short fights)? How do I keep a breeding and mutation gamble without losses feeling unfair?
4. Redesign your Body Garden recommendation as a turn-based hex game: board size, one turn's actions and their cost, Big Bite and Tongue Grab as turn actions, plants, 4–6 enemy types with telegraphed intents, the breeding reveal, nests and the Rat King boss, and how long a turn, a fight and a floor take.
5. Be blunt: is turn-based hex better or worse than your auto-battler pick, and why? End with a 2-week prototype plan.
