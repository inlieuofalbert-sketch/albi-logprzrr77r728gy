You are the Creative Director for **Albi Must Eat**, a cute, grimy, real-time colony-defense roguelite in Godot 4. You play Albi, a carnivorous cactus-flower plant in the sewers. He eats rats and roaches for **Morsels** and spends them to plant Sprouts that grow and evolve.

**Where things stand (build 77.67, progression pilot).** We've piloted crosspaths, so each upgrade pair works like this:
- Both paths can be bought up to a support cap.
- One extra confirmation picks the **primary** path; from then on the rival stops at its cap but keeps its ranks.
- A second confirmation at a later rank grants a **specialization**.

The two scopes:
- **Unit:** per plant, in its click pop-up. Cap 8, primary choice at rank 9, specialization at rank 15. Cheap price curve.
- **Albi/hive:** in the Field Notebook. Cap 12, primary choice at rank 13, specialization at rank 25.

A specialization that has no effect isn't really a choice. Several paths in the Director tabs also rely on mechanics the live units don't have. Below is each one: what the unit really does today, what we used as a stand-in, and the exact decision still needed.

## Mechanics that exist in the live build (use these freely)
- **Plant stats:** HP, damage per hit, seconds between hits, reach (melee), range (Needle) and targets per hit.
  - Hookrib pins its target: 60% slower for 1.5 s.
  - Thornjaw picks heavy targets first and ignores small pests with 3 HP or less.
  - All Tank forms **taunt**: enemies prefer them.
- **Growth:** in the pilot, a Sproutling is a Seed, then Sprout, then Young at 90 s (fights at half damage), then Mature at 150 s. Upkeep, evolution and production all start at maturity.
- **Upkeep:** every awake, grown, non-Bulb plant pays each 30 s. The n-th one pays n, times Lean Roots, rounded up. A plant that isn't paid falls asleep.
- **Dodge (pilot):** rat 5%, roach 20% (Evasive), drain rat 12%, drain beetle 3%. There's one roll per attack at release, and the hit floor is 50%. Accuracy removes a share of dodge: up to 80% × (1 − e^(−rank/9)).
- **Albi only:** Bristle Rind returns damage when he's hit, once per landed hit and never recursively. Thicken Rind blocks flat damage per hit. **Plants have neither.**
- **Resources:**
  - Suncabbage makes Sun (0.25/s on lit tiles).
  - Dew Cup catches drips or scoops the puddle every 1.5 s from one shared water budget.
  - Mana Wick makes Dungeon Energy (0.2/s) only on a deposit (B2F). It is **not** Albi's Mage Mana.
- **Capacity:** 3 plants, plus 2 per mature Nursery Bulb.

## Decisions needed

1. **Common Sprout: Briar Scout (damage and reach) and Anchor Stem (HP).**
   - The stand-in specializations are placeholders: +10% damage and +15% max HP.
   - "Sturdiness" from the brief has no mechanic: plants have no armor or damage reduction.
   - Decide whether each specialization is a number on a live stat or a new mechanic, and if new, exactly what.
2. **Needle Cactus: Pin Cushion (damage and fire rate).**
   - The specialization has no effect yet.
   - Deadeye's +30% landed damage against Evasive mobs (+50% from rank 25) is built.
   - What does Pin Cushion get at 15, and at 25?
3. **Albi: Hunter's Focus and Root Network (notebook).**
   - Neither has a rank-25 specialization.
   - Root Network only widens creep. The brief's "hive upkeep efficiency" part would mean a second upkeep multiplier, and the Director ruled that out.
   - Give Root Network a support identity built on what exists (creep, connection, Heartbud), and give both a rank-25 effect.
4. **Cactus Tank: Pad Brace (guard) and Spine Screen (retaliation).**
   - Plants have no guard, armor or retaliation.
   - Choose: add a plant version of Thicken Rind or Bristle Rind, or redesign both paths on live stats (HP, damage, cooldown, taunt, targets).
5. **Padwall (Bulwark and Bristle Wall), Hookrib (Long Hook and Hard Lock), Thornjaw (Rending Jaw and Snap Guard).**
   - These need armor, retaliation, "durability while holding" and "guard uptime", none of which exist.
   - Tanks also use plain melee, so they have **no windup** for Snap Guard to shorten.
   - Same decision as item 4.
6. **Wide Maw: Carrion Reach (longer corpse pickup).**
   - The Wide Maw is a plain melee biter. **It never picks up corpses:** only Albi's vines do.
   - Either give the Wide Maw a corpse-collecting role (a new mechanic), or pick a different identity for its paths.
7. **Nursery Bulb: Deep Pantry (+1 capacity) and Lean Bed (−1 on one sprout's upkeep charge).**
   - Deep Pantry uses live capacity.
   - Lean Bed is a new upkeep rule. Confirm its exact stacking with Lean Roots and with several Bulbs, and what happens to capacity when a Bulb dies.
8. **Dew Cup: Deep Cup ("higher scoop yield").**
   - Today a scoop moves a fixed amount, and only the interval and catch radius are stats.
   - Decide whether yield per scoop becomes a stat.

## Constraints
- No digestion-time upgrades.
- No new crowd-control statuses in the pilot.
- Prices use the Cheap curve for unit paths: rank r costs ⌈3 × (1 + (r−1)/10)^1.5⌉, so rank 15 costs 109 Morsels in total.
- Measured B1F income in the pilot is about 60–77 Morsels by minute 5 and 220–460 by the time the floor is cleared, so a first specialization lands late on B1F at best.

## What we need back
For each item:
- your choice, with any new mechanic described exactly (trigger, number, cap, what it never does);
- rank-15 and rank-25 effects;
- one sentence on the floor pressure that makes each path the right pick.

Also say which paths should wait for a later rollout.
