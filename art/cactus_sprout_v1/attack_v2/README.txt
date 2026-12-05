ALBI MUST EAT — SPROUT MELEE v2 BODY-BUMP CANDIDATE
Review candidate, December 5, 2026. One right-facing compact body bump. This is an art variant for the existing short-range melee role; no new damage, reach, knockback, taunt or stun rule.
80x56 transparent cells, anchor (61,38), 8-column atlas, locked Palette C, nearest filtering. Frame order 0–16 at 32fps, 531.25ms one-shot. Proposed visual contact frame 8 at 250ms; simulation owns actual hit timing. Return to exact ready pose.
Use sprout_melee_v2.tres animation melee_right. centered=false, offset=(-61,-38), or equivalent anchor placement. Adapt resource paths on import. Previous v1 remains preserved and is included for comparison only.
PROVENANCE
Initial PixelLab attack 5ee62a5a-de40-4d54-b875-bc0d99a407a6 was REJECTED: left muzzle and unwanted flash (2 units).
PixelLab contact-pose edit 841367a1-4824-486d-b642-324459a80a13 (10 units) preserves short nubs and leads with the shoulder/cheek.
PixelLab motion into contact: 5ce7857f-9a7f-469e-8aec-1e8b8d842fd2 (1 unit).
REJECTED PixelLab recovery (stray flower effects): f84d7e9d-b346-46f7-b0b5-538cc81c9669 (1 unit).
Total 14 generation units this pass. Raw sources retained; rejected_muzzle_raw.png is not production.
Postprocess: use clean into-contact frames 0–8, then reverse 7–0 for controlled recovery; generated recovery is rejected, nearest locked-palette cleanup, binary alpha, reference basal leaf strip y>=34 and exact ready endpoints restored. No alternative generator.
The Godot comparison uses static B1F v6 context and existing v1 art. No live enemies, hit detection or combat simulation. Main game untouched. Review the candidate before replacing v1; don't expand directions until readability is accepted. See validation.json/final_validation.json for actual checks.

