ALBI MUST EAT - ROACH v1
New PixelLab motion over the existing rust-brown roach reference. Keep vermin unpleasant and plants cute.

Two transparent prey-only loops: walk (left in preview) and restrained struggle (right). Each 24 frames at 60 fps, 400 ms. Raw PixelLab output has input plus 24 generated frames; omit the duplicate pinned endpoint for playback. No roots, enemy props or baked scenery in the PNGs.
Cell 80x56; eight-column atlases. Install files under res://art/albi_roach_v1/ for supplied .tres paths. Nearest-neighbor filtering, no mipmaps, integer 2x at 960x540. Match walk phase to simulation distance. Struggle is for a living captured roach only; do not apply it to a corpse.
Provisional shell-center pivot (40,34); foot/contact guide (40,42). These are placement guides, not verified per-frame grip tracks. Review before root integration.
Preview is a motion comparison on the existing junction map, with Albi's existing idle frame. Left: walk in place; right: restrained struggle without a visible grip. Enlarged panels below show the same frames. This is not an implemented capture scene or an approach-to-feed handoff.
PixelLab generated both motions. Reference sprite, map and Albi were reused. Local processing adds transparent padding, packs atlases, creates SpriteFrames text, and composites previews. No new Albi, roots or environment generated. No game files or rules changed. Not tested in Godot.
Review candidate: check six-leg readability, shell/grip stability and loop seam at gameplay size. No roach-specific root fit or swallow animation included yet.
Cost 2 subscription generations. Jobs and specifications are in manifest.json. Original assets preserved.
