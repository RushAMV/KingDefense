extends RefCounted
# How each upgrade looks. Index 0 is what the player starts with.

const SKIN = "res://assets/skins/"

# The king's armour, crown and bow, one row per Weapon level.
const KING = [
	{"skin": "", "wood": Color("8b4d2c"), "limbs": 1, "scale": 1.0, "gem": null, "arrow": Color("f4ead1")},
	{"skin": "knight_steel", "wood": Color("7f93a8"), "limbs": 2, "scale": 1.15, "gem": Color("4aa3ff"), "arrow": Color("9fd0ff")},
	{"skin": "knight_royal", "wood": Color("8a55c9"), "limbs": 2, "scale": 1.3, "gem": Color("c77dff"), "arrow": Color("d9a6ff")},
	{"skin": "knight_white", "wood": Color("f2f6ff"), "limbs": 3, "scale": 1.45, "gem": Color("ff5a5a"), "arrow": Color("ff8d7a")},
]

const HOODED = "Rogue_Hooded.glb"
# Archers (and the guards on towers), one row per Train Archers level.
const ARCHERS = [
	{"file": HOODED, "show": ["2H_Crossbow"], "attack": "2H_Ranged_Shoot", "grow": 1.0},
	{"file": HOODED, "show": ["2H_Crossbow"], "skin": "archer_blue", "attack": "2H_Ranged_Shoot", "grow": 1.05},
	{"file": HOODED, "show": ["2H_Crossbow", "Knife_Offhand"], "skin": "archer_purple", "attack": "2H_Ranged_Shoot", "grow": 1.1},
	{"file": "Knight.glb", "show": ["Knight_Helmet"], "right": "crossbow_2handed", "attack": "2H_Ranged_Shoot", "grow": 1.1},
	{"file": "Knight.glb", "show": ["Knight_Helmet"], "skin": "knight_royal", "right": "crossbow_2handed", "attack": "2H_Ranged_Shoot", "grow": 1.15},
	{"file": "Knight.glb", "show": ["Knight_Helmet"], "skin": "knight_white", "right": "crossbow_2handed", "attack": "2H_Ranged_Shoot", "grow": 1.25},
]

# Every third tower or house raises the level of all of them.
const PER_LEVEL = 3
const TOWERS = [
	{"file": "building_tower_A_blue.gltf", "width": 2.2, "skin": "", "flag": false},
	{"file": "scenery/building_tower_B_blue.gltf", "width": 2.3, "skin": "", "flag": false},
	{"file": "scenery/building_tower_B_blue.gltf", "width": 2.5, "skin": "roofs_purple", "flag": true},
	{"file": "scenery/building_tower_B_blue.gltf", "width": 2.7, "skin": "roofs_red", "flag": true},
]
const HOUSES = [
	{"file": "building_home_A_blue.gltf", "width": 2.3, "skin": ""},
	{"file": "scenery/building_home_B_blue.gltf", "width": 2.4, "skin": ""},
	{"file": "scenery/building_tavern_blue.gltf", "width": 2.5, "skin": "roofs_purple"},
	{"file": "scenery/building_church_blue.gltf", "width": 2.5, "skin": "roofs_red"},
]

static func level(count):
	return clampi((count - 1) / PER_LEVEL, 0, 3)

static func skin(name):
	return load(SKIN + name + ".png") if name else null
