extends RefCounted
# The land around the camp. Each row is [model, width, x, z, turn in degrees, blocks the way].
# The king can walk to LIMIT; the camp walls stand at CAMP.

const LIMIT = Vector2(27, 33)
const CAMP = Vector2(10, 8.5)

const PLACES = [
	# North-east: the village
	["church_blue", 4.4, 18, -20, -20, true], ["tavern_blue", 3.6, 23, -14, -40, true], ["market_blue", 3.4, 16, -13.5, 0, true],
	["home_B_blue", 2.8, 23.5, -25, -30, true], ["home_A_blue", 2.6, 10.5, -22, 15, true], ["well_blue", 1.8, 19, -15.6, 0, true],
	["flag_blue", 0.8, 13.4, -16.5, 0, false], ["wheelbarrow", 1.3, 13.6, -20, 40, false],
	# South-west: the farm
	["windmill_blue", 4.2, -20, 19, 25, true], ["grain", 4.0, -14, 16, 0, false], ["grain", 4.0, -14, 20.4, 0, false], ["grain", 4.0, -9.6, 20.4, 0, false],
	["home_B_blue", 2.8, -22.5, 26, 35, true], ["sack", 0.8, -17, 22.6, 0, false], ["sack", 0.8, -16.2, 23, 50, false], ["wheelbarrow", 1.3, -11.4, 16.6, -30, false],
	# North-west: what the raiders left behind
	["destroyed", 3.8, -18, -20, 0, true], ["tent", 2.4, -23, -15, 30, true], ["tent", 2.4, -13, -24.5, -25, true], ["tent", 2.4, -21, -26, 60, true],
	["flag_red", 0.9, -15.6, -16, 0, false], ["flag_red", 0.9, -10.6, -20.5, 0, false], ["weaponrack", 1.4, -13, -18.5, 20, false], ["crate_long_A", 1.4, -20.6, -16.4, 15, false],
	# South-east: the lumber yard and the shooting range
	["lumbermill_blue", 4.0, 20, 20, -30, true], ["archeryrange_blue", 3.8, 13, 26, 10, true], ["resource_lumber", 1.8, 16, 17, 20, false], ["resource_lumber", 1.8, 15.4, 19.2, -15, false],
	["resource_stone", 1.8, 24.4, 15.4, 0, false], ["trees_A_cut", 2.8, 24, 25.5, 0, false], ["trees_A_cut", 2.8, 19.5, 27, 60, false], ["target", 1.2, 8.4, 24, 0, false], ["target", 1.2, 8.4, 27, 0, false],
	# Around the camp walls
	["barrel", 0.8, -11.8, -9.8, 0, false], ["barrel", 0.8, -12.6, -9.2, 0, false], ["crate_A_big", 1.1, 12, 12, 20, false], ["weaponrack", 1.4, 3.6, 10.4, 0, false], ["flag_blue", 0.8, -2.7, 9.6, 0, false], ["flag_blue", 0.8, 2.7, 9.6, 0, false],
]
const PONDS = [[-21.5, 6.5, 3.2], [22, 8, 2.8], [8, -30, 3.0]]

# The hill models are olive; this brings them closer to the ground colour.
const HILL_TINT = Color(0.70, 0.95, 1.10)

static func build(m, world):
	var solids = []
	var used = []
	var dice = RandomNumberGenerator.new()
	dice.seed = 11
	m.box(world, Vector3(140, 1, 150), m.GRASS, Vector3(0, -0.5, 0))
	m.box(world, Vector3(4.2, 0.12, 150), Color("c9a477"), Vector3(0, 0.02, 0))
	m.box(world, Vector3(140, 0.12, 3.6), Color("c9a477"), Vector3(0, 0.025, 0))
	m.box(world, Vector3(CAMP.x * 2 + 0.6, 0.14, CAMP.y * 2 + 0.6), Color("b98b5d"), Vector3(0, 0.04, 0))
	for p in PONDS:
		var at = Vector3(p[0], 0, p[1])
		m.tube(world, p[2] + 0.5, p[2] + 0.5, 0.06, Color("d9bd8b"), at + Vector3(0, 0.02, 0))
		m.tube(world, p[2], p[2], 0.06, Color("4f9fd0"), at + Vector3(0, 0.05, 0))
		for i in 4:
			var a = i * 1.7 + p[0]
			m.model("scenery/waterlily_A.gltf" if i % 2 else "scenery/waterplant_A.gltf", world, 0.8, at + Vector3(sin(a), 0, cos(a)) * p[2] * 0.72 + Vector3(0, 0.08, 0))
		solids.append([at, p[2]])
		used.append([at, p[2] + 1.0])
	for p in PLACES:
		var at = Vector3(p[2], 0, p[3])
		var kind = p[0]
		if kind.ends_with("_blue") and not kind.begins_with("flag") or kind in ["grain", "destroyed"]:
			kind = "building_" + kind
		var folder = "" if kind == "building_home_A_blue" else "scenery/"
		m.model(folder + kind + ".gltf", world, p[1], at).rotation_degrees.y = p[4]
		used.append([at, p[1] * 0.7])
		if p[5]:
			solids.append([at, p[1] * 0.45])
	# Mountains and hills close off the edges, past where the king can walk.
	var ridge = ["mountain_A_grass_trees", "hills_A_trees", "mountain_B_grass_trees", "hills_B_trees", "mountain_C_grass"]
	for i in 11:
		for side in [-1, 1]:
			var x = -45.0 + i * 9.0
			if abs(x) > 3:
				var hill = m.model("scenery/" + ridge[(i + side + 1) % 5] + ".gltf", world, dice.randf_range(8, 10), Vector3(x, 0, side * dice.randf_range(41, 44)))
				hill.rotation_degrees.y = dice.randi_range(0, 5) * 60
				m.Waves.paint(hill, HILL_TINT)
	for i in 9:
		for side in [-1, 1]:
			var z = -36.0 + i * 9.0
			if abs(z) > 3:
				var hill = m.model("scenery/" + ridge[(i + side + 2) % 5] + ".gltf", world, dice.randf_range(8, 10), Vector3(side * dice.randf_range(35, 38), 0, z))
				hill.rotation_degrees.y = dice.randi_range(0, 5) * 60
				m.Waves.paint(hill, HILL_TINT)
	# Trees, rocks and grass patches fill whatever is still empty.
	var fill = [["trees_A_large", 3.2, true], ["tree_single_A", 1.5, true], ["rock_single_A", 1.2, true], ["trees_B_medium", 2.9, true], ["rock_single_C", 1.4, true], ["tree_single_B", 1.5, true], ["rock_single_E", 1.0, false], ["hill_single_A", 3.0, true]]
	for i in 150:
		var at = Vector3(dice.randf_range(-31, 31), 0, dice.randf_range(-37, 37))
		var item = fill[i % fill.size()]
		if not is_free(at, item[1] * 0.5, used):
			continue
		var thing = m.model("scenery/" + item[0] + ".gltf", world, item[1], at)
		thing.rotation.y = dice.randf_range(0, TAU)
		if item[0].begins_with("hill"):
			m.Waves.paint(thing, HILL_TINT)
		used.append([at, item[1] * 0.5 + 0.8])
		if item[2]:
			solids.append([at, item[1] * 0.4])
	for i in 90:
		var at = Vector3(dice.randf_range(-32, 32), 0.025, dice.randf_range(-38, 38))
		if is_free(at, 0.5, used):
			m.box(world, Vector3(dice.randf_range(0.5, 1.5), 0.025, dice.randf_range(0.5, 1.5)), m.GRASS_LIGHT if i % 2 == 0 else Color("5f9848"), at).rotation.y = dice.randf_range(0, TAU)
	return solids

# Keeps the roads, the camp and the ground just outside its walls clear.
static func is_free(at, r, used):
	if abs(at.x) < 3.2 + r or abs(at.z) < 2.8 + r:
		return false
	if abs(at.x) < CAMP.x + 5 + r and abs(at.z) < CAMP.y + 4.5 + r:
		return false
	for u in used:
		if Vector2(at.x - u[0].x, at.z - u[0].z).length() < r + u[1]:
			return false
	return true
