You are the Creative Director for **Albi Must Eat**. It's a cute, grimy real-time colony-defense roguelite made in Godot 4. You play Albi, a carnivorous cactus-flower plant in the sewers. Albi eats vermin (rats and roaches) to earn **Morsels**, and spends them to plant Sprouts that grow and evolve into a small army.

**What changed (build 77.66).** Upgrades now live in two places:
- **Macro upgrades (Field Notebook):** for Albi himself or for the whole hive. Examples: vine reach, digestion, grow speed, upkeep and compost.
- **Micro (unit) upgrades:** the player clicks one plant and buys upgrades for **that unit only**. Two Sprouts can have different ranks. Ranks are stored against the unit's stable ID. They survive save and reload. A unit that replaces a dead or composted one starts at zero. Buying an upgrade takes two taps (arm, then confirm), and the price is paid once, in Morsels.

The pop-up shows up to **3 rows per unit**. Each row shows the upgrade name, the current rank, what the next rank changes (as one stat line), the Morsel cost, and the reason if it's locked. Upgrades are locked while the unit is still growing, evolving, moving or asleep (unpaid upkeep), and when the player can't afford them.

**Your job.** Design the unit upgrades. Right now every unit uses **placeholder** rows. Each is a flat per-unit copy of an older proposal, made up by the programmer and never approved. Please don't just tidy those up. Design for what makes each unit interesting.

## Economy context
- Planting a Sprout costs 4 Morsels, plus 1 for each Sprout already planted.
- A rat or roach meal is worth a few Morsels. The early macro upgrades cost about 4–7 Morsels per rank.
- Plants also charge **upkeep** every cycle. A plant whose upkeep isn't paid falls asleep.
- Compost returns part of a plant's `invested` Morsels. Right now, Morsels spent on unit upgrades count as invested.
- Moving a plant (graft) costs Morsels. The unit keeps its id and its ranks when it moves.

## Units: verified stats, abilities, placeholder rows and gaps
Stats are from `data/rt_balance_v7.json` (build 77.66). Damage is per hit, cooldown is seconds between hits, and reach and range are in pixels. Placeholder costs are per rank.

**1. Common Sprout** (`sprout`): the starting melee unit, and every other form evolves from it.
- Stats: HP 8, damage 0.6 every 1.1 s, reach 95. Grows in 8 s.
- Placeholders:
  - Sharp Thorns: +0.2 / +0.4 / +0.6 damage, costing 4 / 7 / 11.
  - Hardy Stems: +2 / +4 / +6 max HP, costing 3 / 6 / 9.
  - Long Arms: +10 / +20 / +30 reach, costing 4 / 7 / 11.
- Gap: no approved design. Should a Sprout's upgrades push it toward one of its evolutions, or stay generic?

**2. Cactus Tank family.** All four forms taunt, i.e. they pull enemies onto themselves.

| Form | HP | Damage / cooldown | Reach | Ability |
|---|---|---|---|---|
| Cactus Tank (`tank`) | 22 | 0.8 / 1.2 s | 105 | Hits 1 target |
| Padwall Tank (`tank_pads`) | 30 | 0.6 / 1.1 s | 110 | Hits up to 3 at once |
| Hookrib Tank (`tank_hook`) | 26 | 1.0 / 1.2 s | 110 | Hits 2; pins the toughest pest (slowed 60% for 1.5 s) |
| Thornjaw Tank (`tank_jaws`) | 24 | 2.6 / 1.6 s | 105 | Clamps one heavy target first; ignores small pests with HP ≤ 3 |

- Placeholders, shared by all four forms:
  - Thick Pads: +4 / +8 / +12 HP, costing 5 / 8 / 12.
  - Spine Coat: +0.3 / +0.6 / +0.9 damage, costing 5 / 8 / 12.
  - Steady Guard: cooldown ×0.9 / ×0.8 / ×0.7, costing 6 / 9 / 13.
- Gap: the branches play differently (multi-hit, pin and heavy-first) but share generic rows. Should each branch get its own rows? For example: Padwall gets more targets, Hookrib a longer pin, Thornjaw a lower threshold for ignoring small pests.

**3. Needle Cactus** (`needle`): ranged.
- Stats: HP 8, damage 0.8 every 1.1 s, range 300, shot speed 650.
- Placeholders:
  - Long Shot: +40 / +80 / +120 range, costing 5 / 8 / 12.
  - Barbed Needles: +0.3 / +0.6 / +0.9 damage, costing 5 / 8 / 12.
  - Rapid Fire: cooldown ×0.9 / ×0.8 / ×0.7, costing 6 / 9 / 13.
- Gap: plain stat bumps only.

**4. Wide Maw** (`wide_maw`): melee, a Sprout branch. Its stats are a provisional first pass: HP 12, damage 1.2 every 1.3 s, reach 105.
- **No unit upgrades at all.** The pop-up says "nothing approved yet". This is the biggest gap.

**5. Nursery Bulb** (`bulb`): support. It adds planting capacity and doesn't fight. HP 12, grows in 15 s, has no upkeep, and costs 10 (+4 for each Bulb already planted).
- Placeholder: Thick Skin, +4 / +8 HP, costing 3 / 6.
- Gap: nothing touches what a Bulb is for (capacity or nursery speed). Note: "Quick Nursery" already exists as a **whole-hive macro** upgrade.

**6. Growers (resource plants)**
- Suncabbage (`suncabbage`): HP 14, makes sun at 0.25/s.
- Dew Cup (`dewcup`): HP 10, catches water within radius 120, scooping every 1.5 s.
- Mana Wick (`manawick`): HP 10, makes mana at 0.2/s.
- Placeholders:
  - Sturdy Leaves: +3 / +6 HP, costing 3 / 6. All three growers have it.
  - Deep Wick: +0.05 / +0.10 / +0.15 mana/s, costing 4 / 7 / 11. Mana Wick only.
- Gap: the Suncabbage and Dew Cup outputs have no unit upgrades. Hive-wide macro upgrades already exist for them: "Sap Channels" (every Suncabbage) and "Cupped Leaves" (water). Unit upgrades must not duplicate those.

## What I need from you
For **each unit** (or Tank branch):
1. **2–3 distinct upgrade branches.** Each needs:
   - a name and a one-line fantasy;
   - rank-by-rank effects as exact numbers;
   - a Morsel cost per rank and a max rank;
   - any **tradeoff** (e.g. more damage but a slower attack, or more upkeep).

   They must fit the pop-up: one stat line per row, and a maximum of 3 rows per unit.
2. **One recommendation:** the branch set you'd ship first, and why.
3. Anything that needs **new mechanics** rather than numbers. Flag those separately, because they need Will's approval.

Keep the unit upgrades clearly different from the macro upgrades, which already cover Albi and the whole hive.

## Open questions, please answer each
1. **Evolution:** do a unit's ranks carry over when it evolves? Today they stay on the unit, but only the rows its new form lists apply, so a Sprout's Hardy Stems rank sits idle on a Tank. Should ranks carry over, convert into new-form ranks, be refunded, or be wiped?
2. **Old saves:** the old form-wide tracks (bought once, applied to every plant of a form) are no longer sold. Ranks already in saves still apply hive-wide. Should those be kept, refunded, or converted onto existing units?
3. **Compost:** should Compost return part of the Morsels spent on a unit's upgrades? It does now, at the same rate as evolve costs.
4. **Move / graft:** ranks travel with the plant today. Is that fine?
5. **Caps and pacing:** what is the right max rank and cost curve against meal income? Should unit upgrades raise that unit's upkeep?
6. **Wide Maw:** what is its identity, so that its upgrades have something to push on?
