# Goddot2 Sewer Kit

Original art for the first sewer floor of the magical city. The blocks use an elevated 2D view with visible top and front faces. Keep these faces upright in the scene and mirror left/right only where the footprint and highlights still make sense.

## Using the assets

- `structure/` contains reusable room and canal modules. Assemble these as individual sprites or use them as the artwork for scene pieces with custom collisions. Check the join and footprint before building an autotiling set.
- `props/` contains separate sewer fixtures. Set each origin at its floor contact point before enabling Y-sort.
- `effects/fire/` contains equal-size transparent frames in playback order. Start at 10 frames per second. Anchor the base of the flame to the brazier or lantern.
- `effects/amber_light_mask.png` is a soft white mask for a Godot 2D light. Tint it warm orange and adjust its scale to reach nearby walls.
- `effects/amber_floor_pool.png` is a horizontal pool for overlays. Place the narrow axis along the floor's depth.
- `effects/ember_core_glow.png` is a compact glow layer for the fixture. `effects/soft_contact_shadow.png` is a separate shadow for the base of freestanding props.
- `atlases/` contains the original generation sheets.

Use nearest filtering for the architecture, props, and flame sprites. Use linear filtering for the soft light and shadow textures. Start with a low ambient light level. Keep the pale flame core crisp and let the orange light fall off along the stone. Flicker the light energy gently so room visibility stays consistent.
