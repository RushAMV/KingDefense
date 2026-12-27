extends RefCounted
# Everything about Endless Siege waves: who comes, how they look and how tough they are.
# To change difficulty, edit BASE_HEALTH, HP_GROWTH, DAMAGE_GROWTH and count_for().

const BASE_HEALTH = 3.0
const HP_GROWTH = 1.35
const BOSS_HEALTH = 34.0
const DAMAGE_GROWTH = 1.12
const BOSS_EVERY = 5
const MAX_ALIVE = 30

# show = which built-in weapons and hats stay visible. right/left = extra models put in the hands.
# hp, speed and damage multiply the wave's base values. range > 0 means it shoots instead of hitting.
const LOOKS = {
	"raider": {"file": "Barbarian.glb", "show": ["1H_Axe", "Barbarian_Round_Shield", "Barbarian_Hat"], "attack": "1H_Melee_Attack_Chop", "size": 0.9, "hp": 1.0, "speed": 2.3, "damage": 1.0},
	"minion": {"file": "enemies/Skeleton_Minion.glb", "right": "Skeleton_Blade", "attack": "1H_Melee_Attack_Chop", "size": 0.85, "hp": 0.9, "speed": 2.7, "damage": 1.0},
	"thief": {"file": "enemies/Rogue.glb", "show": ["Knife", "Knife_Offhand"], "attack": "Dualwield_Melee_Attack_Chop", "size": 0.9, "hp": 0.75, "speed": 4.0, "damage": 1.0, "tint": Color(1.0, 0.55, 0.5)},
	"bone_archer": {"file": "enemies/Skeleton_Rogue.glb", "right": "Skeleton_Blade", "left": "Skeleton_Blade", "attack": "Dualwield_Melee_Attack_Chop", "size": 0.95, "hp": 0.9, "speed": 3.6, "damage": 1.2},
	"berserker": {"file": "Barbarian.glb", "show": ["2H_Axe"], "attack": "2H_Melee_Attack_Chop", "size": 1.1, "hp": 1.5, "speed": 2.8, "damage": 1.7, "tint": Color(1.0, 0.72, 0.66)},
	"mage": {"file": "enemies/Mage.glb", "show": ["2H_Staff", "Mage_Hat"], "attack": "Spellcast_Shoot", "size": 0.95, "hp": 0.9, "speed": 2.4, "damage": 1.0, "range": 7.5, "bolt": Color("c05cff")},
	"bone_guard": {"file": "enemies/Skeleton_Warrior.glb", "right": "Skeleton_Axe", "left": "Skeleton_Shield_Large_A", "attack": "1H_Melee_Attack_Chop", "size": 1.05, "hp": 2.0, "speed": 2.1, "damage": 1.3},
	"knight": {"file": "Knight.glb", "show": ["2H_Sword", "Knight_Helmet"], "attack": "2H_Melee_Attack_Chop", "size": 1.1, "hp": 2.2, "speed": 2.4, "damage": 1.6, "tint": Color(0.55, 0.5, 0.6)},
	"bone_mage": {"file": "enemies/Skeleton_Mage.glb", "right": "Skeleton_Staff", "attack": "Spellcast_Shoot", "size": 1.0, "hp": 1.2, "speed": 2.5, "damage": 1.3, "range": 8.5, "bolt": Color("52e08a")},
	"bone_king": {"file": "enemies/Skeleton_Warrior.glb", "right": "Skeleton_Axe", "left": "Skeleton_Axe", "attack": "Dualwield_Melee_Attack_Chop", "size": 1.1, "hp": 1.9, "speed": 2.9, "damage": 1.7, "tint": Color(1.0, 0.8, 0.55)},
}

# [main enemy, second enemy, name, warning]
const ORDER = [
	["raider", "raider", "Raiders", "They come from every side"],
	["minion", "raider", "Skeleton Minions", "The dead are rising"],
	["thief", "raider", "Red Thieves", "Fast and hard to outrun"],
	["bone_archer", "minion", "Bone Stalkers", "Quick, with two blades each"],
	["berserker", "raider", "Berserkers", "Boss: the Raider Chief"],
	["mage", "thief", "Dark Mages", "They shoot. Keep moving!"],
	["bone_guard", "minion", "Bone Guards", "Heavy shields, lots of health"],
	["knight", "berserker", "Fallen Knights", "Armored and strong"],
	["bone_mage", "bone_guard", "Skeleton Mages", "They shoot from far away"],
	["bone_king", "bone_mage", "The Bone Army", "Boss: the Skeleton King"],
]
const BOSSES = ["berserker", "bone_king", "mage", "knight"]

# After wave 10 the ten armies return in new colours, bigger and much tougher.
const ERAS = [
	["", Color.WHITE],
	["Frost ", Color(0.55, 0.85, 1.35)],
	["Ember ", Color(1.45, 0.62, 0.42)],
	["Venom ", Color(0.62, 1.30, 0.48)],
	["Shadow ", Color(0.42, 0.38, 0.58)],
]

static func count_for(wave):
	return min(6 + wave * 2, 50)

static func bonus_for(wave):
	return 5 + wave * 3

static func details(wave):
	var row = ORDER[(wave - 1) % ORDER.size()]
	var era = (wave - 1) / ORDER.size()
	var prefix = ERAS[era % ERAS.size()]
	var title = row[2]
	if prefix[0]:
		title = prefix[0] + title.trim_prefix("The ")
	return {
		"name": title, "warning": row[3], "main": row[0], "second": row[1],
		"tint": prefix[1], "grow": 1.0 + min(era, 4) * 0.08,
		"hp": BASE_HEALTH * pow(HP_GROWTH, wave - 1), "damage": pow(DAMAGE_GROWTH, wave - 1),
		"speed": min(1.0 + wave * 0.012, 1.35),
		"count": count_for(wave), "gap": max(0.7, 2.4 - wave * 0.1),
		"boss": BOSSES[(wave / BOSS_EVERY - 1) % BOSSES.size()] if wave % BOSS_EVERY == 0 else "",
	}

static func is_prop(part_name):
	for word in ["Sword", "Shield", "Axe", "Knife", "Crossbow", "Throwable", "Mug", "Wand", "Staff", "Spellbook", "Helmet", "Hat"]:
		if part_name.contains(word) and not part_name.begins_with("Skeleton"):
			return true
	return false

static var painted = {}

static func paint(root, tint, skin = null):
	if tint == Color.WHITE and skin == null:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			var base = n.mesh.surface_get_material(i)
			if not base is BaseMaterial3D:
				continue
			var key = [base, tint, skin]
			if not painted.has(key):
				painted[key] = base.duplicate()
				painted[key].albedo_color = base.albedo_color * tint
				if skin:
					painted[key].albedo_texture = skin
			n.set_surface_override_material(i, painted[key])

static func hold(body, bone, file):
	var skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	var hand = BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = bone
	hand.add_child(load("res://assets/enemies/" + file + ".gltf").instantiate())

# Builds the 3D body for a look, dressed and coloured.
static func body(look, tint = Color.WHITE):
	var b = load("res://assets/" + look.file).instantiate()
	for n in b.find_children("*", "MeshInstance3D", true, false):
		if is_prop(String(n.name)):
			n.visible = String(n.name) in look.get("show", [])
	var skin = load("res://assets/skins/" + look.skin + ".png") if look.get("skin") else null
	paint(b, look.get("tint", Color.WHITE) * tint, skin)
	for side in ["right", "left"]:
		if look.has(side):
			hold(b, "handslot." + side[0], look[side])
	return b
