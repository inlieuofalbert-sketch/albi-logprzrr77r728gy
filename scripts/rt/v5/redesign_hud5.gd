class_name RedesignHud5
extends RedesignHud4
## v5: the digestion read-out names the rootvine phase and the route-measured reach.


func refresh() -> void:
	super.refresh()
	var sim: RtSim5 = game.sim as RtSim5
	if sim == null:
		return
	if not sim.meal.is_empty():
		var ph: String = String(sim.meal["phase"])
		var names: Dictionary = {"extend": "REACHING", "grip": "GRIP", "drag": "DRAGGING", "local": "PICKUP", "chew": "CHEW", "gulp": "GULP"}
		digest_text.text = "MEAL  /  %s  %s" % [names.get(ph, ph.to_upper()), String(sim.meal["sock"]).to_upper()]
	elif sim.digest_left <= 0.0:
		var r: float = sim.vine_range()
		digest_text.text = "READY  /  VINE %s" % ("MAP-WIDE" if r == INF else "%d" % int(r))
