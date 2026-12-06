# 77.63 Sprout team: idle loops, Move handoff, compost receipt, Albi's reactions

## Packs
These five Drive packs were added on top of the six 77.60 packs. Review scripts are in `tools/rt/v5/*_review`.
- `Albi_Sprout_Idle_Loops_8D_Godot.zip`: `art/sprout_idle_loops_v1`
- `Albi_Evolved_Sprout_Graft_Godot.zip`: `art/evolved_sprout_graft_v1/graft_transfer_visual.gd`
- `Albi_Evolved_Sprout_Compost_Godot.zip`: `art/evolved_sprout_compost_v1/compost_visual.gd`
- `Albi_Evolution_Reactions_Godot.zip`: `art/albi_sprout_reactions_v1/albi_sprout_reaction_visual.gd` and `albi_proud_grin.png`
- `Albi_Team_Combat_Godot.zip`: review only

## Idle
Needle Cactus and Wide Maw idle on the animated 8-direction loops. A loop restarts on frame 0 whenever another clip ends. Frame 0 equals both the evolution's last frame and the attack pack's neutral pose, pixel for pixel, in every facing, so the handoffs don't jump.

## Move (graft)
This applies to the Needle and Wide Maw; other species keep the 77.50 fold/mound/unfold cue.
- **Look:** it follows `graft_transfer_visual.gd`, using its own timing constants and driven by the sim's transfer progress. The destination grows in (34–78%) while the origin is still drawn. Then the origin withers (48–93%).
- **Ground:** a root pulse runs along the accepted floor route, with dirt at each end.
- **Attacks:** both ends make committed strikes under the existing graft rules. Each end's strength is (1−p)×0.6 / p×0.6, and an end only fires at ≥ 0.25. So the origin fires up to 58%, the destination from 42%, and both fire in the overlap.
- **Strikes across the Move:** a strike already under way when the Move starts finishes from the origin. 77.60 cancelled it; the origin now stays during the transfer, so it finishes instead. An origin strike that hasn't released by the end of the Move is dropped, because the origin has withered.
- **Identity:** the plant's id, species, HP and lineage carry over.

## Compost
For the Needle and Wide Maw, `compost_visual.gd` plays: the plant folds into mulch and nutrients run to Albi over 1.9 s. The sim pays the refund at the transaction, as before. The receipt (amber flash at Albi, the "+N" label and Albi's grin) shows once the nutrients arrive, 1.92 s after payment. Other species keep the existing crumble and pulse.

## Albi
`albi_sprout_reaction_visual.gd` draws his reactions; the latest sprout event wins.
- **Evolution:** he watches it (any species), then grins on its first confirmed hit. For the Needle and Wide Maw that's a `strike_hit`, which means the bite landed or the needle arrived.
- **Move:** he looks from the old spot to the new one and nods as it completes.
- **Compost:** he grins at the receipt.

His body stays rooted. A reaction only shows while his body is free. His own bite, feed clips, fight pose and a fresh hit always come first, and his bite still comes from the existing combat event.

## Sim additions (`RtSim7`)
- `strike_src` holds the origin end's strike.
- Events: `strike_start` and its effects carry `end` and `power`.
- A new `strike_hit` event fires when a committed strike actually lands. That's the melee contact, or the needle's arrival through the existing shot logic.

## Verified (Linux, Godot 4.7.2, xvfb, 960×540)
`sprout_team_checks` passes 24/24 with 0 script errors:
- Idle loops in all 8 facings. Evolution end = idle frame 0 and attack neutral = loop frame 0, 0.0% of pixels differ. In play, the handoff lands on idle frame 0.
- A Move during a wave, for both plants:
  - Needle: origin 2 strikes, destination 2, effects 5.
  - Wide Maw: origin 1, destination 2, effects 4.
  - Every strike applies once. There's an overlap, then the origin withers. The same plant comes out the other side.
- Compost on each plant: paid once at the transaction, then one receipt 1.93 s later.
- Albi's reactions: evolution → first hit, Move → nod, compost → grin.
- A shared fight: Albi bit his rat 5 times while the Needle and Wide Maw hit their own rats. A reaction took his body while he was busy on 0 frames.

Captures are in `docs/rt/v8/sprout_team_captures/`. Nothing was run on Windows.
