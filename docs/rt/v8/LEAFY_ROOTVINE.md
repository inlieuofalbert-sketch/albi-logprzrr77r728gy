# Leafy rootvine + live multi-vine feeding (catalog 77.48)

Branch `rootvine-leafy-v1`, built on `floors-b123-v1` (eco v1 + floors). Scene `scenes/rt/v7/EcoGame_v7.tscn`.
Reference: `docs/art/reference/rootvine_leafy/Albi_Three_Vine_Readability_Godot_Review.zip` (renderer `three_vine_view.gd`). The three review GIFs are over the Drive connector's 10 MB download limit, so I couldn't view them here; the pack's renderer source was the visual reference.

## Presentation (eco_game7.gd, view only)
- **Underground start:** the socket → staging-grip stretch is underground. Each vine surfaces at its route's staging grip, marked by a small soil hole. Nothing is drawn while the tip is still below ground.
- **Bends:** the A* route is a staircase of grid corners. The drawn vine follows a smoothed copy of the whole route plus the pack's sine bends, both keyed to the distance along the route. A bend never moves as the tip grows or retracts (checked).
- **Tip:** bends fade out over the last 9–12 px, so the tip lands exactly on the sim's route tip, i.e. on the corpse.
- **Floor edge:** near the floor's edge the bends shrink smoothly with distance to the walkable polygon.
- **Leaves:** as in the pack, at fixed spacing from the surfacing point. A leaf unfurls by how far it sits behind the tip.
- **Curl:** the tip's two-hook curl is open while reaching. It closes on the corpse over the grab (`grip_time`, 0.25 s) and holds through the drag and the park, with distance-driven dust while dragging.
- **Handoff:** at the feeding position the existing species- and socket-specific close-up (bite, chew, swallow; v5 or Polite Little Diner on rat-left) takes over. The close-up prey frame 28 is pixel-identical to the ground sprite the vine dragged, on all 6 routes, so the corpse doesn't snap.

## Gameplay (RtSim7, all live)
- **Vine count:** 1 vine at the start, Vine Capacity 2 then 3 (hard cap, one per socket: left, front, right). Snatch Range rank 5 reaches any corpse with a legal route on the current floor.
- **Simultaneous pulls:** every vine is a live sim state, either the mouth meal or a fetch. Vines reach, grab and drag at the same time, each on its own corpse. The claim is a flag on the corpse, so two vines can never share one.
- **Waiting:** extra vines park their corpse at their own feeding position while the mouth is busy or digesting. Parked corpses go to the mouth one at a time.
- **Promotion:** a promoted parked corpse now starts at the same handoff frame as a dragged one (28, or PLD's 17). It used to start at frame 0, which added a 0.47 s hold.
- **No sprite swap:** a fetch keeps the corpse's predicted socket sprite at the claim.
- **Unchanged rules:** release (X), regrab, interruption (a bite freezes every vine) and the single payout at the mouth's prey-clear tick.

## Checks (Linux, xvfb/llvmpipe; not run on Windows)
`tools/rt/v8/vine_checks.gd`: 15/15.
- Stable bends; surfacing, tip and route deviation (≤ 8.8 px); underground start; retraction along the same bends; leaves unfurling.
- Tip exactly on the corpse for every vine through grab, drag and hold (0.0000 px off).
- No corpse jump above the drag step (0.53 px per tick at 32 px/s), including grab, park and promotion.
- Three simultaneous drags, each on its own corpse; mouth order one at a time; rat, rat and roach each paid once.
- Two vines and one corpse: exactly one claim.
- Release mid-drag, then regrab, with one payout.
- An interruption freezes every vine.
- Two corpses wait during a meal and digestion, then advance one at a time.
- No corpse snap at the mouth handoff, for both dragged and promoted corpses.

Captures (gameplay size, 960×540): `Three_vines_gameplay.mp4` and stills `vines1_*.png`, `vines2_*.png`, `vines3_*.png`.

## Gaps
- The close-ups' own authored short vine (the rear layer, about 140 px) appears at the handoff while the leafy vine is gone. It's a plain vine, not a leafy one, so the style changes at the mouth. Fixing it needs leafy close-up art (not generated).
- Albi's body switches from the feed-runtime idle to the close-up body pose at the handoff. That was already the case in v5.
- Ground sprites for corpses come from the 6 authored routes. A corpse dragged to the front socket uses the front route's ground sprite and position, as before.
