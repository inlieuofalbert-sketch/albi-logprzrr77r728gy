# B1F rat and roach variants

Each species has the original look and three cosmetic alternatives. Rats get a stockier Rustback, a lean Slate, and a smaller Dustcoat. Roaches get a broader Amber Shell, a slimmer Soot Shell, and a reddish Copper Shell.

Copy `art` into the Godot project. Use `vermin_appearance.gd` to choose a stable appearance index at spawn from a cosmetic seed. Reuse that index for every pose during the enemy's lifetime. Keep the baseline appearance for existing saves that lack an index, or derive it from a stable saved seed. The suggested distribution is half baseline, with the other half split across the three alternatives.

Apply the profile tint and `visual_scale(profile, facing)` to the sprite around its existing floor or grip anchor. Use nearest-neighbor filtering. Keep the visual identity through walk, hurt, attack, dodge, collapse and rootvine pickup as supported by the existing art. Since the profile changes presentation, use the current collision, stats and rewards. Preserve the gameplay random seed stream.

The staged B1F review shows the rats across the top and roaches across the bottom. Within each row the original is first, followed by the three variants in the order described above. It uses the V5AB redesign scene. Copy `tools` into the project root and use an existing output folder.

```text
godot --path <project> --resolution 960x540 --script res://tools/rt/v5/vermin_variants_review/vermin_variants_capture.gd -- res://tools/rt/v5/vermin_variants_review/vermin_variants_view.gd <output-folder> 80 0
```
