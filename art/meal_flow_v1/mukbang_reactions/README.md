# Albi Must Eat · Mukbang reactions

Two transparent sprite atlases for the fixed 50° camera and native nearest-neighbor rendering.

- **Cheek-puff chew:** 14 poses. Albi chomps, puffs both cheeks, shifts the food side to side, and gradually deflates before returning to idle.
- **Bad-meal side-eye:** 10 poses, timed around a held glance. Use this after a failed or undesirable meal interaction.
- **Seconds peek:** 10 poses. Albi looks up and perks up for another serving.
- **Crunch! and Seconds?:** separate 48×16 pixel-art pop-ups. Use Crunch on an occasional confirmed bite and Seconds after a satisfying meal.

The 40×40 full-replacement reaction cels use the original Albi body art. The cell aligns to original 80×56 body coordinates at (41,5), or use the local planted anchor (20,34). Play one after the compatible feeding beat, then resume idle. Keep the planted anchor fixed. The atlas JSON provides frame regions and suggested timing; the demo timing is staged. Gameplay chooses the reactions and controls their frequency. The previews show the three beats side by side at exact 2×.
