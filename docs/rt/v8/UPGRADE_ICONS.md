# Upgrade icons (catalog 77.53)

Branch `upgrade-icons-v1` on top of `plant-heal-v1`. Build: `builds\albi_upgrade_icons_windows\Play_UpgradeIcons.bat`.
Pack: Drive `Albi_Upgrade_Icons_Godot.zip` + `Albi_Upgrade_Icons_Preview.png`.

- 32 transparent 24 x 24 PNGs in `ui/upgrade_grid/icons/`: 25 redrawn existing upgrade icons plus 7 new ones
  (`vine_capacity`, `digestion_speed`, `attractor`, `spawn_rate`, `upkeep_efficiency`, `graft_cost`, `compost_yield`).
  The importer uses lossless compression with no mipmaps; the grid draws them 1:1 with nearest filtering.
- `icons_atlas.png` (now 192 x 168) and `atlas_regions.json` (+7 regions) are updated. The 22 utility cells (tabs,
  morsels, locked, unaffordable, owned, mage_mana, nature_heal, `digestion_cooldown`, ...) are pixel-identical to before.
- `upgrade_icon_manifest.json` (id -> label, PNG, atlas rect) is kept in `ui/upgrade_grid/`.
- Only the `icon` field of the seven eco tracks changed in `rt_upgrades_v7.json` (through `make_v7_data.py`).
  Costs, ranks, values, prerequisites and tabs are unchanged and equal the pack's copy. Digestion Speed now uses
  `digestion_speed`; the HUD's Digestion Cooldown status keeps `digestion_cooldown`.
- Check: `tools/rt/v8/upgrade_icon_checks.gd`, 8/8:
  - all 32 bindings present, no wrong or unused ones;
  - 32 distinct icons;
  - each drawn 24 x 24, 1:1, nearest;
  - atlas = PNGs;
  - Digestion Speed and Digestion Cooldown are separate;
  - the screenshots cover available, unaffordable, locked and owned tiles.
- Screenshots: one per tab (SHOTS=dir).
