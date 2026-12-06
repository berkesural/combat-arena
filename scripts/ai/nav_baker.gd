class_name NavBaker
extends RefCounted
## Haritanın gezinme ağını çalışma anında pişirir (botun yol bulması için). Haritanın çarpışma
## şekillerinden (StaticBody) okunur, arka planda pişer; bitince harita bölgesine takılır.

const AGENT_RADIUS := 0.5         # hücre boyunun (0.25) katları: Recast yuvarlamasın
const AGENT_HEIGHT := 1.75
const MAX_CLIMB := 0.5
const MAX_SLOPE := 46.0


static func bake(arena: Node3D) -> NavigationRegion3D:
	var region := NavigationRegion3D.new()
	region.name = "Nav"
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.agent_radius = AGENT_RADIUS
	nm.agent_height = AGENT_HEIGHT
	nm.agent_max_climb = MAX_CLIMB
	nm.agent_max_slope = MAX_SLOPE
	nm.region_min_size = 4.0
	arena.add_child(region)
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, arena)
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, func() -> void:
		if is_instance_valid(region):
			region.navigation_mesh = nm)
	return region
