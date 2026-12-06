"""77.57 Upgrades by plant: adds the plant tracks (tab 'Plants') to data/rt_upgrades_v7.json and writes
data/rt_upgrade_groups_v8.json (the Field Notebook's plant groups). Idempotent; run after make_v7_data.py."""
import json, os
R = os.path.join(os.path.dirname(__file__), '..', '..', '..')
p = os.path.join(R, 'data', 'rt_upgrades_v7.json')
u = json.load(open(p))
TANKS = ["tank", "tank_pads", "tank_hook", "tank_jaws"]
GROW = ["suncabbage", "dewcup", "manawick"]

def tr(label, desc, req, icon, costs, values, fmt, applies, show="base"):
    return dict(label=label, desc=desc, req=req, t={"live": True, "max": len(costs), "costs": costs, "values": values, "fmt": fmt,
                "icon": icon, "why": "", "applies": applies, "show": show, "plant_track": True})

T = {
    "sprout_thorns": tr("Sharp Thorns", "Every Sprout hits harder.", [], "sharpen_bite", [4, 7, 11], [0, 0.2, 0.4, 0.6], "Sprout damage %.1f", [{"species": ["sprout"], "stat": "damage", "op": "add"}]),
    "sprout_hardy": tr("Hardy Stems", "Every Sprout has more HP (grown and new).", [], "thicken_rind", [3, 6, 9], [0, 2, 4, 6], "Sprout HP %d", [{"species": ["sprout"], "stat": "hp", "op": "add"}]),
    "sprout_reach": tr("Long Arms", "Sprouts strike vermin from a little farther away.", [], "long_vine", [4, 7, 11], [0, 10, 20, 30], "Sprout reach %d", [{"species": ["sprout"], "stat": "reach", "op": "add"}]),
    "tank_bulk": tr("Thick Pads", "Every Cactus Tank form has more HP.", ["has_tank"], "deep_core", [5, 8, 12], [0, 4, 8, 12], "Tank HP +%d", [{"species": TANKS, "stat": "hp", "op": "add"}], "bonus"),
    "tank_spines": tr("Spine Coat", "Every Cactus Tank form hits harder.", ["has_tank"], "bristle_rind", [5, 8, 12], [0, 0.3, 0.6, 0.9], "Tank damage +%.1f", [{"species": TANKS, "stat": "damage", "op": "add"}], "bonus"),
    "tank_guard": tr("Steady Guard", "Cactus Tanks strike more often.", ["has_tank"], "flexible_stalk", [6, 9, 13], [1.0, 0.9, 0.8, 0.7], "Tank cooldown %d%%", [{"species": TANKS, "stat": "cooldown", "op": "mul"}], "pct"),
    "needle_range": tr("Long Shot", "Needle Cactus shoots from farther away.", ["has_needle"], "quick_pull", [5, 8, 12], [0, 40, 80, 120], "Needle range %d", [{"species": ["needle"], "stat": "range", "op": "add"}]),
    "needle_barbs": tr("Barbed Needles", "Each needle does more damage.", ["has_needle"], "serrated_teeth", [5, 8, 12], [0, 0.3, 0.6, 0.9], "Needle damage %.1f", [{"species": ["needle"], "stat": "damage", "op": "add"}]),
    "needle_rate": tr("Rapid Fire", "Needle Cactus shoots more often.", ["has_needle"], "quick_jaws", [6, 9, 13], [1.0, 0.9, 0.8, 0.7], "Needle cooldown %.2f s", [{"species": ["needle"], "stat": "cooldown", "op": "mul"}]),
    "bulb_skin": tr("Thick Skin", "Nursery Bulbs have more HP.", ["nursery_bulb"], "nursery_bulb", [3, 6], [0, 4, 8], "Bulb HP %d", [{"species": ["bulb"], "stat": "hp", "op": "add"}]),
    "wick_draw": tr("Deep Wick", "Mana Wicks draw dungeon energy faster.", ["has_manawick"], "dungeon_collector", [4, 7, 11], [0, 0.05, 0.1, 0.15], "Mana Wick %.2f /s", [{"species": ["manawick"], "stat": "mana_rate", "op": "add"}]),
    "grower_hardy": tr("Sturdy Leaves", "Suncabbage, Dew Cup and Mana Wick have more HP.", ["has_grower"], "suncabbage", [3, 6], [0, 3, 6], "Grower HP +%d", [{"species": GROW, "stat": "hp", "op": "add"}], "bonus"),
}
for k, v in T.items():
    u['tracks'][k] = v['t']
u['tabs']['Plants'] = [{"id": k, "label": v['label'], "description": v['desc'], "requires": v['req']} for k, v in T.items()]
u['unlocks'] = {"has_tank": "Grow a Cactus Tank first.", "has_needle": "Grow a Needle Cactus first.", "has_manawick": "Grow a Mana Wick first.",
                "has_grower": "Grow a Suncabbage, Dew Cup or Mana Wick first."}
u['_note_77_57'] = ("77.57 plant tracks (tab 'Plants'): 'applies' changes cfg.plants[species][stat] from the base (add or mul by the rank "
                    "value); HP changes also update living plants of that species on purchase. Values are first-pass proposals "
                    "(sheet 'Upgrade catalog', rows tagged 77.57).")
json.dump(u, open(p, 'w'), indent=1, ensure_ascii=False)
G = {"_note": "77.57 Upgrades by plant (Field Notebook). Each list is one page of the notebook's Upgrades tab; groups are the plant chips. Every sim upgrade id appears in exactly one list.",
     "groups": [
         {"id": "albie", "label": "Albie", "blurb": "Albie himself", "species": [], "lists": ["Hunt", "Hold", "Feed"]},
         {"id": "sprout", "label": "Sprout", "blurb": "Every common Sprout", "species": ["sprout"], "lists": ["Sprout"]},
         {"id": "tank", "label": "Tank", "blurb": "All Cactus Tank forms", "species": TANKS, "lists": ["Tank"]},
         {"id": "needle", "label": "Needle", "blurb": "Needle Cactus", "species": ["needle"], "lists": ["Needle"]},
         {"id": "bulb", "label": "Bulb", "blurb": "Nursery Bulbs", "species": ["bulb"], "lists": ["Bulb"]},
         {"id": "growers", "label": "Growers", "blurb": "Suncabbage, Dew Cup, Mana Wick", "species": GROW, "lists": ["Growers"]},
         {"id": "garden", "label": "Garden", "blurb": "The whole garden: planting, moving, upkeep", "species": [], "lists": ["Garden"]}],
     "lists": {
         "Hunt": ["long_vine", "quick_chew", "quick_pull", "sharpen_bite", "quick_jaws", "split_husk", "serrated_teeth", "crushing_bite", "second_snap"],
         "Hold": ["thicken_rind", "heart_scent", "seal_wounds", "deep_core", "bristle_rind", "flexible_stalk", "tough_petals"],
         "Feed": ["vine_capacity", "digestion_speed", "attractor", "spawn_rate", "spore_attractor", "feeder_roots"],
         "Sprout": ["sprout_thorns", "sprout_hardy", "sprout_reach", "fast_germination"],
         "Tank": ["tank_bulk", "tank_spines", "tank_guard"],
         "Needle": ["needle_range", "needle_barbs", "needle_rate"],
         "Bulb": ["quick_nursery", "bulb_skin"],
         "Growers": ["sap_channels", "cupped_leaves", "wick_draw", "grower_hardy"],
         "Garden": ["root_reach", "deep_graft", "storage_bulb", "upkeep_efficiency", "graft_cost", "compost_yield"]}}
json.dump(G, open(os.path.join(R, 'data', 'rt_upgrade_groups_v8.json'), 'w'), indent='\t')
print('ok', len(u['tracks']), sum(len(v) for v in G['lists'].values()))
