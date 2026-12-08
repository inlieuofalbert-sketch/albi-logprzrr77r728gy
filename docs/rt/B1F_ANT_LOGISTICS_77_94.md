# B1F ant logistics + fruit upkeep (77.94)

Rules: `scripts/rt/v12/rt_sim_ants.gd` (RtSimAnts), numbers: `data/rt_ants_v12.json`. UI: Feeding Routes → Ant logistics panel.

## Balance values used for the test (all provisional)

| Value | Test setting |
|---|---|
| Ant upkeep | 2 Morsels per ant every 20 s (1 porter + 1 medic = bill 4) |
| Fruiting Gardens unlock | 12 Morsels, once |
| Fruit Flower | 6 Morsels to plant, 4 HP, grows in 3 s, ripens every 7 s, fruit worth 4 upkeep credit |
| Fruit Flower placement | within 26 native px of a grown, live root road |
| Medic | speed 120 ground/s, heals 2 HP/s, repairs 2.5 road HP/s; dying < 35% HP, critical road < 45% HP |
| Root road | 10 HP; gnawing enemies 1 HP per 1.2 s; Reconnect 3 Morsels |
| Leaves | one every 40 s at Leafy Roots 0 (then 22 / 14 / 9 / 6 s); ranks cost 10 / 18 / 30 / 45; value = base x (1 + 0.5 x rank); bases: ivy 1, heart 2, oak 1.5, willow 0.5; at most 6 on the floor |
| Test flower budget | 80% of Morsels earmarked, Lock on for the Lock test |
| Medic focus | 0.8 (Harvest-leaning) for the direct-order test |

## Walkthrough result (docs/rt/B1F_ANTS_WALKTHROUGH_77_94.txt)

- Lock on (38 of 48 earmarked): a 14-Morsel Root Node is refused ("Needs 14 Morsels"), nothing spent.
- One road-side spot marked; Auto-plant plants the Fruit Flower there from the budget (38 -> 32).
- The medic harvests and delivers fruit; the first ant bill is 4: fruit covers 4, Morsels 0 (4 without fruit).
- The road is hit to 3/10 HP while the medic carries fruit 45: interrupted, dropped where it stood, road repaired to full, fruit 45 picked up again and credited once.
- A direct order on a Sprout overrides the Harvest-leaning slider (job: heal).
- Headless: `tools/rt/v12/ants_checks.gd` (21 ok) also covers: fruit refused off-road, porter delivery in parallel, severed road needs Reconnect, Auto-plant ignores unmarked ground, leaf types and Leafy Roots.
