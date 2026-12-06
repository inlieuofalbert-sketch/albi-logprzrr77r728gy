import json
R='/home/claude/albie-must-eat/'
d=json.load(open(R+'data/rt_balance_v6a.json'))
d['_note']="B1F eco v1 (catalog 77.46): Feed A/B v2 + Anim v6a + B1F hidden-grate environment, walkable boundary, wandering vermin, multi-vine feeding, sprout upkeep / Graft-Move / Compost. Starting values are provisional and tunable here and in rt_upgrades_v7.json."
d['persist_path']='user://rt_v7_test/hive.json'
d['save_path']='user://rt_v7_test/run_save.txt'
rv=d['rootvine']
rv['range_by_rank']=[60,90,130,180,260,-1]
rv['nav']['_note']="B1F: grid points whose native position is outside boundary.b1f are solid. The two stand-in rubble walls of the rootvine prototype are removed (eco v1); old saves need no migration because walls were never saved."
rv['nav']['b1f']={'floor':[0,0,480,270],'walls':[],'use_boundary':True}
d['boundary']={
 "_note":"One authoritative walkable floor per floor id, native 480x270 px (x = 240+(gx-960)/4, y = 166+(gy-650)*0.766/4). Excluded: the wall and its angled wall-to-floor corners (top), the foreground lip (bottom), and everything past the playable west/east ends (x<4, x>476). A ground mob is legal when its whole footprint ellipse (rx = radius*footprint_scale/4, ry = rx*0.766) is inside. Movement is swept in sub-steps of at most substep_px.",
 "b1f":[[4,104],[24,92],[456,92],[476,104],[476,250],[468,256],[12,256],[4,250]],
 "footprint_scale":0.6,
 "substep_px":1.5,
 "spawn_spots_b1f":[[14,112],[14,134],[14,156],[14,178],[14,200],[14,222],[14,244],[466,112],[466,134],[466,156],[466,178],[466,200],[466,222],[466,244]],
 "spawn_clearance":1.15,
 "retry_deferred":0.25
}
d['vermin']={
 "_note":"B1F ground mobs spawn wandering. They commit to the normal targeting (Albi / plants, existing aggro scores) once inside Albi's attraction radius (Attractor track), when hurt, or when within plant_notice of a plant end. Distances in ground units.",
 "attraction_by_rank":[300,400,520,660,840],
 "drift_to_heart":0.5,
 "plant_notice":150,
 "wander_speed_mult":0.6,
 "wander_step":[120,380],
 "wander_pause":[0.3,1.0],
 "stuck_repick":0.6,
 "floors":["b1f"]
}
d['spawn_rate']={"_note":"Spawn Rate track: multiplies the arrival interval (and its floor). Cap on simultaneous enemies unchanged.","interval_mult_by_rank":[1.0,0.85,0.72,0.6,0.5]}
d['vines']={"_note":"Feeding vine capacity: 1 at start, Vine Capacity track +1 per rank, hard cap 3 (one per socket). Extra vines fetch and park corpses at their socket; Albi's mouth eats one at a time.","by_rank":[1,2,3],"hard_cap":3}
d['digestion']={"_note":"Digestion Speed track: seconds from the confirmed swallow until the next meal can start. Chew is separate (Quick Chew).","time_by_rank":[2.5,2.0,1.6,1.2,0.9]}
d['upkeep']={"_note":"Every grown, non-Bulb sprout (any branch) that is awake is charged each period, oldest first; the n-th charged sprout costs base + step*(n-1) Morsels, times the Upkeep Efficiency multiplier, rounded up. A sprout that can't be paid goes dormant (no attacks, no production, dimmed) owing that charge; dormant sprouts owe nothing more and wake, oldest first, as soon as Morsels cover their debt.","period":30.0,"first_due":30.0,"base":1,"step":1,"efficiency_by_rank":[1.0,0.9,0.8,0.7]}
d['graft']['cost']=4
# 77.50 animation cues wired to live events (review packs: Rat_Roach_Entry, Rat_Attraction_Cue)
d['vermin']['entry']={"_note":"77.50: a new arrival appears at its legal spawn spot, holds still while it peeks in (the view reveals it from its leading edge), then takes a first step straight inward at speed x mult before the normal wander / attraction rules take over. Rat-like kinds use 'rat', roach-like kinds 'roach'. The spot stays occupied while it peeks, so arrivals still defer when every spot is busy.",
 "rat":{"peek":0.31,"step":0.62,"mult":0.7},"roach":{"peek":0.16,"step":0.42,"mult":1.6}}
d['vermin']['detect']={"_note":"77.50: a wandering rat that crosses into Albi's attraction radius (current Attractor rank) stops for pause + sniff + pivot before it starts hunting. Only the transition into attraction triggers it (not hurt or plant notice), and only kind 'rat'.",
 "kinds":["rat"],"pause":0.20,"sniff":0.64,"pivot":0.25}
d['graft']['_note_v7']="Graft / Move: cost x Graft Cost multiplier, charged when the move starts and refunded if it never completes (plant dies or the move is cancelled). Same plant id, growth, HP, branch, lineage."
d['graft']['cost_mult_by_rank']=[1.0,0.75,0.5,0.25]
# 77.51: the move now plays the review's fold / underground ripple / unfold beat (~3 s); 8 s left the sprout invisible for ~6.6 s
d['graft']['duration']=3.0
d['mage']['_note_v7']='77.52: Nature Heal (same 3 Mage Mana / 6 s cooldown) mends Albi AND every hurt plant on the current floor by heal_hp each (clamped). Refused only when nothing is hurt.'
d['compost']={"_note":"Compost returns floor(yield x Morsels this sprout cost: planting price + evolution charges + upkeep paid). Yield < 1 at every rank, so buying and composting always loses Morsels. Bulbs, grafting plants and a plant mid-swallow can't be composted. Sell needs a market/currency that this build doesn't have.","yield_by_rank":[0.4,0.5,0.6,0.7],"min_return":0}
# --- floors b1-b3 (77.47): the three Three-Floors plates share one footprint, so B2F / B3F use the B1F walkable polygon
for fid in ['b2f','b3f']:
    d['boundary'][fid]=d['boundary']['b1f']
    d['boundary']['spawn_spots_'+fid]=d['boundary']['spawn_spots_b1f']
    rv['nav'][fid]={'floor':[0,0,480,270],'walls':[],'use_boundary':True}
a3=json.loads(json.dumps(d['arrivals']['b2f']))
a3['_note']='B3F Deep Sewer (77.47): provisional copy of B2F pacing with more beetles; no entry or unlock rule exists yet (review via Shift+3).'
a3['first_at']=6.0
a3['mix']=[['drain_rat',1.0,0.0],['drain_beetle',0.6,0.1],['roach',0.3,0.05]]
# 77.49: the big rat (old scaled stand-in sprite, no 8D art) is removed from every arrival mix
for fid in d['arrivals']:
    if isinstance(d['arrivals'][fid], dict) and 'mix' in d['arrivals'][fid]:
        d['arrivals'][fid]['mix']=[m for m in d['arrivals'][fid]['mix'] if m[0]!='big_rat']
d['arrivals']['_note_v7']='77.49: big_rat removed from every mix (its old stand-in sprite ran backwards and was scaled off the pixel grid).'
d['arrivals']['b3f']=a3
d['floor_labels']={'b1f':'B1F Upper Sewer','b2f':'B2F Old Stone Vault','b3f':'B3F Deep Sewer'}
d['floor_progression']={'_note':'Defined rule: B1F -> B2F by the hands-off stability check + descend (RtSim2). No rule exists for B2F -> B3F; B3F is reachable only through the debug floor selector (Shift+1/2/3), which marks the run debug.','b1f':'b2f','b2f':None}
json.dump(d,open(R+'data/rt_balance_v7.json','w'),indent=1)

u={"_note":"Eco v1 tracks merged into rt_upgrades_v1.json at runtime (RtSim7). 'extend' replaces ranks/costs/values of existing tiles; 'tracks' are new tiles; 'tabs' are new grid tabs. icon selects the custom PNG / atlas ID (77.53: the seven eco tracks have their own icons; Digestion Speed's upgrade icon is separate from the HUD's digestion_cooldown status icon).",
 "extend":{
  "long_vine":{"max":5,"costs":[4,7,11,16,22],"values":[32,48,56,64,72,80],"label":"Snatch Range","description":"Corpse-grab range along the vine's route. The last rank reaches any corpse on the floor."},
  "quick_pull":{"max":5,"costs":[5,8,12,17,23],"values":[72,90,108,126,144,162],"label":"Drag Speed","description":"How fast the rootvine drags a corpse back."}
 },
 "tracks":{
  "vine_capacity":{"live":True,"max":2,"costs":[10,18],"values":[1,2,3],"fmt":"%d feeding vine(s)","icon":"vine_capacity","why":""},
  "digestion_speed":{"live":True,"max":4,"costs":[5,8,12,17],"values":[2.5,2.0,1.6,1.2,0.9],"fmt":"Digest %.1f s","icon":"digestion_speed","why":""},
  "attractor":{"live":True,"max":4,"costs":[4,7,11,16],"values":[300,400,520,660,840],"fmt":"Lure radius %d px","icon":"attractor","why":""},
  "spawn_rate":{"live":True,"max":4,"costs":[5,8,12,17],"values":[1.0,0.85,0.72,0.6,0.5],"fmt":"Arrival every %.1f s","icon":"spawn_rate","why":""},
  "upkeep_efficiency":{"live":True,"max":3,"costs":[6,10,15],"values":[1.0,0.9,0.8,0.7],"fmt":"Upkeep x%d%%","icon":"upkeep_efficiency","why":""},
  "graft_cost":{"live":True,"max":3,"costs":[5,8,12],"values":[1.0,0.75,0.5,0.25],"fmt":"Graft/Move %d Morsels","icon":"graft_cost","why":""},
  "compost_yield":{"live":True,"max":3,"costs":[5,9,14],"values":[0.4,0.5,0.6,0.7],"fmt":"Compost returns %d%%","icon":"compost_yield","why":""}
 },
 "tabs":{
  "Feed":[
   {"id":"vine_capacity","label":"Vine Capacity","description":"More feeding vines: extra vines fetch corpses while Albi eats. Hard cap 3.","requires":[]},
   {"id":"digestion_speed","label":"Digestion Speed","description":"Shorter wait after a swallow before the next meal. Chewing is separate.","requires":[]},
   {"id":"attractor","label":"Attractor","description":"Wandering vermin notice Albi from farther away.","requires":[]},
   {"id":"spawn_rate","label":"Spawn Rate","description":"Vermin arrive more often: more food and more pressure.","requires":["attractor"]}
  ],
  "Tend":[
   {"id":"upkeep_efficiency","label":"Lean Roots","description":"Lower Morsel upkeep for every awake sprout.","requires":[]},
   {"id":"graft_cost","label":"Easy Graft","description":"Cheaper Graft / Move.","requires":[]},
   {"id":"compost_yield","label":"Rich Compost","description":"Compost returns more of what a sprout cost.","requires":[]}
  ]
 }
}
json.dump(u,open(R+'data/rt_upgrades_v7.json','w'),indent=1)
print('ok')
# 77.57: then run tools/rt/v8/add_plant_tracks.py (plant tracks + notebook plant groups)
