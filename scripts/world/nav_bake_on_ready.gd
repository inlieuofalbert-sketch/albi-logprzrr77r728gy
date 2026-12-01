extends NavigationRegion3D
## Bakes this region's NavigationMesh from its child StaticBody3D colliders when
## the scene starts, so test maps work without pressing "Bake" in the editor.
## For final maps you can bake in the editor and turn this off.

@export var bake_on_ready: bool = true


func _ready() -> void:
	if bake_on_ready and navigation_mesh != null:
		bake_navigation_mesh(false)  # false = bake on the main thread, finished before play starts.
		var polygons: int = navigation_mesh.get_polygon_count()
		print("NavMesh baked: %d polygons" % polygons)
		if polygons == 0:
			push_warning("NavMesh bake produced 0 polygons: click-to-walk will use straight lines.")
