# Albi Must Eat · Needle, Thorn, and Seed effects

The travel atlases are transparent native pixel art. A travel cell is 32 × 24 px with the projectile center at (16, 12). Rows are S, SW, W, NW, N, NE, E, SE, with four travel poses per row. The impact sheet has Needle, Thorn, and Seed rows, eight frames each, in 32 × 32 px cells centered at (16, 16). Use nearest filtering and the region map in atlas_regions.json.

- Needle: fine, pale streak with a small flash and short-lived flecks.
- Thorn: warmer, thicker dart with a distinct chip burst.
- Seed: heavy amber silhouette, broad low impact ring and larger fragments.

Spawn travel art on the existing committed-strike release frame. Spawn impact art at the actual collision position. The comparison GIF is staged at 480 × 270 native and displayed at exact 2× in one B1F room. Its pace, placeholder shooters, and arrival positions illustrate readable effects and are not game balance or an integration build. The ZIP includes no changes to the main project.
