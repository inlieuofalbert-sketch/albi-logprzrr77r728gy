# 77.57 Upgrades by plant

Branch `plant-upgrades-v1` (from `field-notebook-v1` @ fd85bfa). Build `builds\albi_plant_upgrades_windows\Play_PlantUpgrades.bat`,
test save `%APPDATA%\AlbiMustEat_PlantUpgrades`.

Will: "i want the upgrades to be by plant ... upgrades open to other plants too".

## Notebook
The Upgrades tab is organised by plant: **Albie** (Hunt / Hold / Feed sub-pages), **Sprout**, **Tank** (all forms),
**Needle**, **Bulb**, **Growers** (Suncabbage, Dew Cup, Mana Wick) and **Garden** (planting, moving, upkeep, compost).
U opens on the selected plant's own page (a Thornjaw opens Tank, a Dew Cup opens Growers); with nothing selected it keeps
the last page. Left/Right walk the pages, Up/Down the upgrades, Enter buys. Pages: `data/rt_upgrade_groups_v8.json`
(every catalog id sits on exactly one page; checked).

## New plant tracks (provisional values; icons are stand-ins reused from the 77.53 set)
| Page | Upgrade | Effect (rank 0 -> max) | Costs | Unlock |
|---|---|---|---|---|
| Sprout | Sharp Thorns | damage 0.6 -> 1.2 | 4 / 7 / 11 | open |
| Sprout | Hardy Stems | HP 8 -> 14 | 3 / 6 / 9 | open |
| Sprout | Long Arms | reach 95 -> 125 | 4 / 7 / 11 | open |
| Tank | Thick Pads | HP +0 -> +12 (every form) | 5 / 8 / 12 | a Tank has grown |
| Tank | Spine Coat | damage +0 -> +0.9 (every form) | 5 / 8 / 12 | a Tank has grown |
| Tank | Steady Guard | cooldown 100 % -> 70 % | 6 / 9 / 13 | a Tank has grown |
| Needle | Long Shot | range 300 -> 420 | 5 / 8 / 12 | a Needle has grown |
| Needle | Barbed Needles | damage 0.8 -> 1.7 | 5 / 8 / 12 | a Needle has grown |
| Needle | Rapid Fire | cooldown 1.10 -> 0.77 s | 6 / 9 / 13 | a Needle has grown |
| Bulb | Thick Skin | HP 12 -> 20 | 3 / 6 | Nursery Bulb |
| Growers | Deep Wick | Mana Wick 0.20 -> 0.35 /s | 4 / 7 / 11 | a Mana Wick has grown |
| Growers | Sturdy Leaves | HP +0 -> +6 (all three) | 3 / 6 | any grower has grown |
Moved onto plant pages (unchanged): Fast Germination (Sprout), Quick Nursery (Bulb), Sap Channels + Cupped Leaves (Growers).

## How it works
`rt_upgrades_v7.json` tracks carry `applies: [{species, stat, op}]`; `RtSim7._apply_plant_tracks` sets
`cfg.plants[species][stat]` from the untouched base (cfg0) on every apply, so new plants and evolutions get it at once.
An HP purchase also raises max HP / HP of living plants of that species (not on load: saves keep plant HP). "Has grown"
unlocks are remembered in `seen`. Data generator: `tools/rt/v8/add_plant_tracks.py` (run after make_v7_data.py).

## Sheet (1xcDbwyScgnzT1chTY9hQestfa-rGioi3a1EvNerhBUA)
Upgrade catalog: column U "Plant (77.57 notebook page)" for every row, new rows 42–53. Build upgrade ranks: column N
"Plant (77.57)", new rank rows 93–126 (generated from the game's effect text). Upgrade counts and caps: 44 tracks / 40
live / 122 ranks / 1180 Morsels, plant column F, 12 new track rows, a 77.57 note.

## Checks
field_checks 51 ok at 960 x 540 and 1920 x 1080 (adds: plant pages, U opens on the selected plant's page, every id on
one page, Hardy Stems one charge + living Sprout +2 HP + new Sprouts 10, Tank page locked until a Tank grew, Spine Coat
reaches every Tank form). Save/load keeps plant-track stats without re-adding HP. Regressions pass (upgrade_icon_checks
updated for the new Plants tab).
