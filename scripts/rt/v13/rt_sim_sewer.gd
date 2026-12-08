class_name RtSimSewer
extends RtSimLantern
## 77.106 The B1F test game's full simulation on the big B1 sewer map. Sim coordinates stay the B1F arena's (Albi at
## native 240,166); the sewer map sits under them at a fixed offset (scenes/rt/v12/sewer_b1f.gd). This class only
## changes the geometry: no arena edges, plants only on walkable sewer floor.

var walk_n: Callable            # native Vector2 -> bool (walkable sewer floor), set by the host scene


func _init(c: Dictionary = {}, seed: int = 1, inherited: Dictionary = {}) -> void:
	super._init(c, seed, inherited)
	var w: Dictionary = cfg["world"]
	w["margin"] = -1.0e9
	w["w"] = 1.0e9
	w["h"] = 1.0e9
	w["wall_y"] = -1.0e9


func why_not_spot(f: Dictionary, p: Vector2, ignore_id: int = -1) -> String:
	if walk_n.is_valid() and not bool(walk_n.call(native_of(p))):
		return "That's wall or water."
	return super.why_not_spot(f, p, ignore_id)
