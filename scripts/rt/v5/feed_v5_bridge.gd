class_name FeedV5Bridge
extends FeedV2Bridge
## v5: meals are drawn by the rootvine presentation (RedesignGame5), not by feed runtime v2. This bridge keeps
## feed runtime v2 for Albi's idle body and the original body-track bite only. Read-only toward the simulation.


func hidden_body() -> int:
	return -1


func update(sim: RtSim, new_events = null) -> Dictionary:
	if sim.phase != "play":
		if rt.meal or rt.tail:
			rt.clear_all("albi_gone")
		return rt.view()
	rt.tick(rt.f_sim, false)
	for e: Dictionary in (sim.events if new_events == null else new_events):
		if e["fx"] == "albi_bite":
			rt.albi_bit()
	return rt.view()


## True while feed runtime v2 is showing the original bite on Albi's body.
func biting() -> bool:
	return rt.bite >= 0
