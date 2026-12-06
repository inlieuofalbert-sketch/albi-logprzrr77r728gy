# Live animation cues (catalog 77.50)

Branch `anim-cues-v1` on top of `vermin-size-v1`. Build: `builds\albi_live_cues_windows\Play_LiveCues.bat`.
The seven Drive review packs (code only, staged on the older `redesign_game5ab` scene) were used as animation
references. Each cue is re-implemented in `EcoGame_v7` / `RtSim7` and starts from a real simulation event or state.

| Cue | Driven by | Presentation | Simulation change |
|---|---|---|---|
| Release + regrab | `meal_release` (mouth meal or fetch) | The vine's last drawn leafy path recoils into its soil hole in 0.64 s, with dust at the tip. The socket stretch stays underground. | None. The corpse already stays where the drag left it. A regrab routes to that exact point, release pays 0, and the meal pays once. |
| Digestion idle | Meal finished (chew + swallow + settle done) while `digest_left` > 0 | Two breaths (stretched from the root crown in whole pixels) and a glow down three roots, timed to the *remaining* digestion. No random idle clips play during it. | None. It follows Digestion Speed: 2.5 / 1.6 / 0.9 s (ranks 0 / 2 / 4) leave 2.15 / 1.25 / 0.53 s after the 0.37 s chew + swallow. |
| Graft / Move | `c["graft"]` (from, to, p) | Fold at the origin (0.55 s), a soil mound travels an A* floor route to the destination, then unfold (0.86 s). Only the visible end draws, and the supply line switches when the ripple arrives. The "withering / growing" labels are gone. | None. Same dict (id, growth, HP, trait, mutations). Charged once at confirmation (refunded if the move never completes). The destination is reserved while the move runs. |
| Dormancy | `is_dormant(c)`, diffed per plant | Droop (0.73 s), then the muted `stage4_sleep` pose held while unpaid. On payment: root flare + `wake` atlas once (0.85 s), then active idle. After a load, a dormant sprout is shown asleep straight away, with no droop. | None. |
| Compost = Sell | `composted` (the sim has already removed the plant and paid) | The sprout crumbles into mulch, a nutrient pulse runs back to Albi, and "+N" shows when it arrives. | `why_not_sell` / `sell` route to compost. One HUD button, "K COMPOST / SELL +N", and the second press confirms "SURE? +N MORSELS". The payout happens in the transaction, so replaying or skipping the clip can't change it. |
| Rat detects Albi | `notice` with why == "lure" (the step into `attraction_radius()`, which includes Attractor) | Facing pose: pause, two sniffs (1 px nose bob + scent ticks), then a pivot through the in-between 8D directions to face Albi. | New `e["cue"]`: the rat holds for pause 0.20 + sniff 0.64 + pivot 0.25 s (`vermin.detect`, kind `rat` only), then the normal engaged movement takes over. A hit cancels it. |
| Rat / roach entrances | `_spawn2` on bounded floors | Peek: the facing sprite is revealed from its leading edge. First step: walk; the roach is drawn 1 px lower, with dust motes. | New `e["entry"]` (`vermin.entry`). Rat: peek 0.31 s, then a 0.62 s step at x0.7 speed. Roach: peek 0.16 s, then a 0.42 s scuttle at x1.6. It holds still on its legal spot while peeking (so the spot stays occupied), and every move goes through `_legal_move`. Then normal wander/attraction. With every spot busy, arrivals still defer. |

## Checks
- `tools/rt/v8/cue_checks.gd`: 41 checks covering everything above, at gameplay size in the rendered scene.
- `v7_checks`: 52. "Sell is a dependency" is replaced by "Sell routes to Compost".
- Regressions: floors 12, vines 15, vermin size 18, v6a 25, feed_v2 27, v5 43, v5ab 33, v5ab2 35.
- Captures: `tools/rt/v8/record_cues.gd` (MODE=release|digest|graft|dormant|compost|detect|entry).

## Open
- **Graft / Move duration:** the review's travel beat is about 1.5 s, but the sim's move still takes 8 s (`graft.duration`), so the mound crawls for about 6.6 s. Shortening it is a balance call.
- **Breath, droop and fold scaling:** these stretch the sprite like the reviews do. The breath is rounded to whole native pixels; the sprout poses aren't.
- **Peek at the screen edge:** the reveal happens at the legal spawn spot inside the floor, not off-screen (the spots keep the full footprint on the floor).

## 77.51 fix (branch `anim-cues-v2`, build `builds\albi_live_cues_v2_windows\Play_LiveCues2.bat`)
- **"Graft / Move doesn't work":** the move itself worked (sprout and evolved Tank both moved in tests). But with
  `graft.duration` 8 s, the sprout folded away and was invisible for about 6.6 s, while only a dark mound
  (almost invisible on the floor) crawled along. Now: `graft.duration` is 3.0 s (fold 0.55 / travel 1.59 / unfold
  0.86), the mound is soil-brown with a shoot tip, the route leaves a seam with soil specks, and the reserved
  destination keeps a pulsing ring until the sprout unfolds there.
- **"No Needle / Spitter":** Needle Cactus (the old v1 "spitter") is an earned branch that unlocks after any Cactus
  Tank. It used to be hidden from the Evolve tray until then. Now it is always listed for a grown sprout, locked
  with "Grow a Tank first". After a Tank, the next grown sprout can take it (6 energy).
- cue_checks: 44 (+3 for these).

## 77.52 Nature Heal mends plants (branch `plant-heal-v1`, build `builds\albi_plant_heal_windows\Play_PlantHeal.bat`)
- Before: Nature Heal (H) healed only Albi, and the only plant heal (Water, from Dew Cups) has no button in the v4 dock,
  so a damaged cactus could never heal.
- Now: the same 3 Mage Mana / 6 s cooldown heals Albi **and every hurt plant on the current floor** by 3 HP each
  (clamped). It is refused only when nothing is hurt ("Nothing is hurt."). Each healed plant floats "+N HP" with green
  motes. The dock tooltip counts the hurt plants.
- cue_checks: 48 (+4).
