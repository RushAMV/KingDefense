extends Node3D

const Kit = preload("res://ui_kit.gd")
const Waves = preload("res://waves.gd")
const Land = preload("res://kingdom_map.gd")
const Bosses = preload("res://bosses.gd")
const Looks = preload("res://upgrades.gd")
# Building spots inside and around the walls. None of them touch an upgrade pad.
const HOUSE_SPOTS = [[-8, -6.6], [8, -6.6], [-8, 6.6], [8, 6.6], [-8, -3.4], [8, -3.4], [-8, 3.4], [8, 3.4], [-4.2, -6.9], [4.2, -6.9], [-4.6, 7.0], [4.6, 7.0]]
const TOWER_SPOTS = [[-11.8, -3.8], [11.8, -3.8], [-11.8, 3.8], [11.8, 3.8], [-5, -10.4], [5, -10.4], [-5, 10.4], [5, 10.4], [-11.8, -8], [11.8, -8], [-11.8, 8], [11.8, 8]]
const MAX_ARCHERS = 16

const RED = Color("d64541")
const BLUE = Color("2f6fd6")
const WOOD = Color("9a6338")
const GOLD = Color("ffd23f")
const SKIN = Color("ffd2a6")
const DARK = Color("26273a")
const GRASS = Color("6eaa4f")
const GRASS_LIGHT = Color("91c96b")
const STONE = Color("d9d2b8")
const INK = Color("253044")
const STORY = [
	["Chapter 1: The Last Camp", 25, 40.0],
	["Chapter 2: Hold the Walls", 45, 120.0],
	["Chapter 3: The Giant Warlord", 70, 280.0],
]
const STORY_PANELS = [
	["THE LAST CAMP", "The kingdom has fallen quiet. Beyond the green hills, raiders gather beneath a blood-red banner.", "A young king takes up his bow. This time, the walls will not fall."],
	["HOLD THE WALLS", "The raiders return with heavier armor and siege weapons. The outer defenses begin to crack.", "Build your defenses, train your archers, and protect the people behind the gates."],
	["THE GIANT WARLORD", "A giant warlord marches at the head of the final invasion. Every road leads to the castle.", "Upgrade your weapons and stand with your kingdom. The final battle begins now."]
]

const PAD_INFO = {
	"ARCHER": "adds an archer who follows you",
	"TOWER": "shoots on its own. Every 3rd upgrades them all",
	"WEAPON": "a stronger bow and new armor",
	"WALL": "blocks raiders",
	"HOUSE": "earns gold. Every 3rd upgrades them all",
	"ARCHER UP": "+1 archer damage and new gear",
}

var world; var cam; var king; var ui; var health; var menu; var ring; var knob
var mats = {}
var foes = []; var archers = []; var towers = []; var coins = []; var arrows = []; var pads = []; var stack = []; var posts = []
var tier = 0; var gold_text; var goal_text; var title_text
const WALLS = [["WOOD", 300, 12, null], ["STONE", 700, 30, Color.WHITE], ["BRICK", 1300, 60, Color("d9684a")], ["IRON", 2000, 95, Color("8b96a3")], ["DIAMOND", 3000, 140, Color("6ff3ff")], ["OBSIDIAN", 4500, 210, Color("3d3350")]]
var playing = false; var endless = false; var chapter = 0
var gold; var hp; var weapon; var fence; var houses; var kills; var next_boss; var clock
var spawn_wait; var shoot_wait; var pay_wait; var income
var music_player; var sfx_player; var health_label; var intro_layer
var menu_music_stream; var combat_music_stream
var hud; var hud_column; var stick; var tip; var tip_text; var health_fill; var pad_root; var smithy
var solids = []; var bolts = []; var hazards = []; var homes = []
var boss_box; var boss_name; var boss_bar
var wave = 0; var wave_info = {}; var wave_queue = []; var wave_break = 0.0; var announcement
var title_view = false; var current_screen = Callable()
var archer_level = 0
var touch = null; var drag = Vector2.ZERO

func _ready():
	add_light(self, Color("7fb55a"))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 26
	cam.rotation_degrees.x = -55
	add_child(cam)
	build_ui()
	setup_audio()
	new_world()
	show_intro()

func add_light(parent, backdrop):
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.32
	parent.add_child(sun)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = backdrop
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.26
	parent.add_child(env)

func part(parent, mesh, color, at):
	if not mats.has(color):
		var m = StandardMaterial3D.new()
		m.albedo_color = color
		mats[color] = m
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mats[color]
	n.position = at
	parent.add_child(n)
	return n

func box(parent, size, color, at):
	var m = BoxMesh.new()
	m.size = size
	return part(parent, m, color, at)

func ball(parent, r, color, at):
	var m = SphereMesh.new()
	m.radius = r
	m.height = r * 2
	return part(parent, m, color, at)

func tube(parent, top, bottom, h, color, at):
	var m = CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return part(parent, m, color, at)

func pivot(parent, at):
	var n = Node3D.new()
	n.position = at
	parent.add_child(n)
	return n

func text(parent, content, at, size):
	var l = Label3D.new()
	l.text = content
	l.position = at
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 16
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	return l

func bounds(n, xf, out):
	if n is Node3D:
		xf = xf * n.transform
	if n is MeshInstance3D:
		out.append(xf * n.get_aabb())
	for child in n.get_children():
		bounds(child, xf, out)

func model(file, parent, width, at):
	var holder = pivot(parent, at)
	var m = load("res://assets/" + file).instantiate()
	holder.add_child(m)
	var found = []
	bounds(m, Transform3D.IDENTITY, found)
	var b = found[0]
	for other in found:
		b = b.merge(other)
	var k = width / max(b.size.x, b.size.z)
	var turn = Basis(Vector3.UP, PI / 2) if b.size.z > b.size.x * 1.5 else Basis()
	var mid = Vector3(b.get_center().x, b.position.y, b.get_center().z)
	m.transform = Transform3D(turn.scaled(Vector3.ONE * k), turn * (-mid * k)) * m.transform
	return holder

func character(color, size, at, is_king = false, parent = null, look = null, tint = Color.WHITE):
	var root = pivot(parent if parent else world, at)
	root.scale = Vector3.ONE * size
	var file = "Knight.glb" if is_king else ("Barbarian.glb" if color == RED else "Rogue_Hooded.glb")
	var m = Waves.body(look, tint) if look else load("res://assets/" + file).instantiate()
	m.scale = Vector3.ONE * 0.85
	root.add_child(m)
	var unused = ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "Knight_Helmet", "Knife_Offhand", "1H_Crossbow", "Knife", "Throwable", "1H_Axe_Offhand", "2H_Axe", "Mug"]
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var part_name = String(n.name).to_lower()
		if look:
			continue
		if String(n.name) in unused or (is_king and (part_name.contains("sword") or part_name.contains("shield") or part_name.contains("crossbow"))):
			n.visible = false
	var anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	for loop in ["Idle", "Running_A"]:
		anim.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	if color == RED:
		tube(root, 0.6, 0.6, 0.04, RED, Vector3(0, 0.08, 0))
	var bow = dress_king(root, m) if is_king else null
	var attack = "1H_Melee_Attack_Chop" if color == RED else "2H_Ranged_Shoot"
	if look:
		attack = look.attack
	return {"node": root, "anim": anim, "attack": attack, "busy": 0.0, "bow": bow, "body": m}

func rod(parent, a, b, radius, color):
	var direction = b - a
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	var node = part(parent, mesh, color, (a + b) * 0.5)
	node.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return node

# Armour, crown and bow for the current Weapon level. Returns the node holding crown and bow.
func dress_king(root, body):
	var style = Looks.KING[weapon]
	Waves.paint(body, Color.WHITE, Looks.skin(style.skin))
	var gear = pivot(root, Vector3.ZERO)
	var tall = 1.0 + weapon * 0.22
	tube(gear, 0.42, 0.36, 0.25, GOLD, Vector3(0, 2.15, 0))
	for i in 5:
		var a = i * TAU / 5
		var tip_at = Vector3(sin(a) * 0.33, 2.26 + 0.12 * tall, cos(a) * 0.33)
		tube(gear, 0.0, 0.1, 0.25 * tall, GOLD, tip_at)
		if style.gem:
			ball(gear, 0.05 + weapon * 0.012, style.gem, tip_at + Vector3(0, 0.13 * tall, 0))
			ball(gear, 0.06, style.gem, Vector3(sin(a + 0.63) * 0.4, 2.15, cos(a + 0.63) * 0.4))
	var bow = pivot(gear, Vector3(0.55, 1.25, 0.35))
	bow.scale = Vector3.ONE * style.scale
	for layer in style.limbs:
		var offset = Vector3(layer * 0.13, 0, layer * -0.06)
		var pts = [Vector3(0, -0.48, 0), Vector3(0.20, -0.28, 0), Vector3(0.28, 0, 0), Vector3(0.20, 0.28, 0), Vector3(0, 0.48, 0)]
		for i in range(pts.size() - 1):
			rod(bow, pts[i] + offset, pts[i + 1] + offset, 0.045 + weapon * 0.004, style.wood)
	rod(bow, Vector3(0, -0.48, 0), Vector3(0, 0.48, 0), 0.012, Color("eee6d2"))
	if style.gem:
		for y in [-0.48, 0.0, 0.48]:
			ball(bow, 0.075, style.gem, Vector3(0.30 if y == 0 else 0.0, y, 0))
	return gear

func refresh_king():
	king.bow.queue_free()
	king.bow = dress_king(king.node, king.body)

func new_archer(at, size):
	var look = Looks.ARCHERS[archer_level]
	return character(BLUE, size * look.grow, at, false, null, look)

# Swaps every archer and tower guard for the newly trained version.
func refresh_archers():
	for i in archers.size():
		var old = archers[i].node
		archers[i] = new_archer(old.position, 0.9)
		archers[i].node.rotation = old.rotation
		old.queue_free()
		pop(archers[i].node)
	refresh_towers()

func make_tower(at):
	var style = Looks.TOWERS[Looks.level(max(1, towers.size()))]
	var t = model(style.file, world, style.width, at)
	Waves.paint(t, Color.WHITE, Looks.skin(style.skin))
	var parts = []
	bounds(t, Transform3D(Basis(), -at), parts)
	var top = 0.0
	for part_box in parts:
		top = max(top, part_box.end.y)
	var guard = new_archer(Vector3.ZERO, 0.8)
	guard.node.reparent(t, false)
	guard.node.position = Vector3(0, top - 0.2, 0)
	if style.flag:
		for x in [-1.0, 1.0]:
			model("scenery/flag_blue.gltf", t, 0.7, Vector3(x, 0, 1.2))
	pop(t)
	return t

func refresh_towers():
	for i in towers.size():
		var at = towers[i].position
		towers[i].queue_free()
		towers[i] = make_tower(at)

func make_house(at):
	var style = Looks.HOUSES[Looks.level(max(1, houses))]
	var h = model(style.file, world, style.width, at)
	Waves.paint(h, Color.WHITE, Looks.skin(style.skin))
	pop(h)
	return h

func refresh_houses():
	for i in homes.size():
		var at = homes[i].position
		homes[i].queue_free()
		homes[i] = make_house(at)

func float_text(content, at, color):
	var l = text(world, content, at, 64)
	l.font = Kit.theme().default_font
	l.modulate = color
	var t = l.create_tween()
	t.tween_property(l, "position:y", at.y + 1.6, 1.3)
	t.tween_callback(l.queue_free)

func burst(at, color, count):
	for i in count:
		var n = box(world, Vector3.ONE * 0.16, color, at)
		var a = randf() * TAU
		var t = n.create_tween().set_parallel()
		t.tween_property(n, "position", at + Vector3(sin(a) * randf_range(0.8, 2.0), randf_range(0.3, 2.0), cos(a) * randf_range(0.8, 2.0)), 0.5).set_ease(Tween.EASE_OUT)
		t.tween_property(n, "scale", Vector3.ONE * 0.01, 0.55)
		t.chain().tween_callback(n.queue_free)

func celebrate(at, content):
	float_text(content, at + Vector3(0, 2.6, 0), Color("fff0d2"))
	burst(at + Vector3(0, 0.8, 0), Color("fff0d2"), 14)
	play_sfx(880.0, 0.16)

func animate(c, move, delta):
	var moving = move.length() > 0.01
	c.busy -= delta
	if moving:
		c.node.rotation.y = lerp_angle(c.node.rotation.y, atan2(move.x, move.z), min(1.0, delta * 12))
	if moving or c.busy <= 0:
		c.anim.play("Running_A" if moving else "Idle", 0.15)

func swing_arm(c):
	c.busy = 0.45
	c.anim.stop()
	c.anim.play(c.attack, 0.05, 1.8)

func pop(n):
	var full = n.scale
	n.scale = full * 0.1
	n.create_tween().tween_property(n, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func new_world():
	if world:
		world.queue_free()
	world = pivot(self, Vector3.ZERO)
	foes = []; archers = []; towers = []; coins = []; arrows = []; stack = []; posts = []
	tier = 0; gold = 0; hp = 100.0; weapon = 0; fence = 0.0; houses = 0; kills = 0; next_boss = 40; clock = 0.0; archer_level = 0
	spawn_wait = 1.5; shoot_wait = 0.0; pay_wait = 0.0; income = 0.0
	bolts = []; hazards = []; homes = []; wave = 0; wave_info = {}; wave_queue = []; wave_break = 2.5
	solids = Land.build(self, world)
	smithy = model("building_blacksmith_blue.gltf", world, 3.2, Vector3(-16, 0, 11.5))
	solids.append([smithy.position, 1.5])
	king = character(BLUE, 1.3, Vector3(0, 0, 1), true)
	var torus = TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.12
	ring = part(world, torus, Color.WHITE, king.node.position)
	pads = []
	pad_root = pivot(world, Vector3.ZERO)
	for d in [["ARCHER", -4.5, -3, 5], ["TOWER", 4.5, -3, 15], ["WEAPON", -4.5, 3, 20], ["WALL", 4.5, 3, 12], ["HOUSE", 0, 4.5, 25], ["ARCHER UP", 0, -4.5, 35]]:
		var at = Vector3(d[1], 0.1, d[2])
		box(pad_root, Vector3(2.75, 0.22, 2.35), Color("65452f"), at + Vector3(0, 0.08, 0))
		box(pad_root, Vector3(2.58, 0.12, 2.18), Color("e8d3a8"), at + Vector3(0, 0.22, 0))
		var fill = box(pad_root, Vector3(2.42, 0.035, 2.02), Color("9cc873"), at + Vector3(0, 0.28, 0))
		# Painted flat on the pad, so the king walks over it instead of behind it.
		var label = text(pad_root, "", at + Vector3(0, 0.33, 0), 48)
		label.font = Kit.theme().default_font
		label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		label.rotation_degrees.x = -90
		label.no_depth_test = false
		label.modulate = Kit.INK
		label.outline_size = 0
		label.line_spacing = -14
		label.pixel_size = 0.0145
		var pad = {"kind": d[0], "at": at, "cost": d[3], "paid": 0, "fill": fill, "label": label, "title": "", "maxed": false}
		pads.append(pad)
		update_pad(pad)

func update_pad(p):
	var title = p.kind.capitalize()
	if p.kind == "WALL":
		title = "Repair Wall" if tier >= WALLS.size() else WALLS[tier][0].capitalize() + " Wall"
	elif p.kind == "ARCHER UP":
		title = "Train Archers"
	p.title = title
	match p.kind:
		"WEAPON": p.maxed = weapon >= 3
		"ARCHER UP": p.maxed = archer_level >= 5
		"ARCHER": p.maxed = archers.size() >= MAX_ARCHERS
		"TOWER": p.maxed = towers.size() >= TOWER_SPOTS.size()
		"HOUSE": p.maxed = houses >= HOUSE_SPOTS.size()
	p.label.font_size = 36 if " " in title else 46
	p.label.text = title.replace(" ", "\n") + "\n" + ("Max" if p.maxed else "%d gold" % (p.cost - p.paid))
	# The fill grows from the left edge of the pad.
	var part_paid = 1.0 if p.maxed else max(0.01, p.paid / float(p.cost))
	p.fill.scale.x = part_paid
	p.fill.position.x = p.at.x - 1.21 * (1.0 - part_paid)

# ---------- UI ----------

func build_ui():
	ui = CanvasLayer.new()
	add_child(ui)
	get_window().min_size = Vector2i(360, 480)
	get_viewport().size_changed.connect(relayout)

	stick = Control.new()
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(stick)
	var base = Kit.picture("minimap_ring_brown", 190)
	base.position = Vector2(-95, -95)
	base.modulate.a = 0.75
	stick.add_child(base)
	knob = Kit.picture("round_brown_dark", 92)
	stick.add_child(knob)

	hud = screen_root()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	hud_column = Kit.column(12)
	hud_column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hud.add_child(hud_column)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_column.add_child(row)
	var card = Kit.panel(Kit.wood(22))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(card)
	var lines = Kit.column(8)
	card.add_child(lines)
	title_text = Kit.label("", 32, Kit.CREAM)
	lines.add_child(title_text)
	health = ProgressBar.new()
	health.custom_minimum_size.y = 40
	health.show_percentage = false
	health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health.add_theme_stylebox_override("background", Kit.skin("progress_transparent", 15, 15, 0, Color(0.55, 0.35, 0.25)))
	health_fill = Kit.skin("progress_green", 15, 15, 0, Color(0.72, 0.72, 0.72))
	health.add_theme_stylebox_override("fill", health_fill)
	lines.add_child(health)
	health_label = Kit.label("", 27, Kit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, false)
	health_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_label.add_theme_constant_override("outline_size", 8)
	health_label.add_theme_color_override("font_outline_color", Kit.INK)
	health.add_child(health_label)
	var counts = HBoxContainer.new()
	counts.add_theme_constant_override("separation", 10)
	counts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(counts)
	counts.add_child(Kit.icon(34, Kit.paint_coin))
	gold_text = Kit.label("", 38, Kit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, false)
	gold_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counts.add_child(gold_text)
	goal_text = Kit.label("", 34, Kit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, false)
	counts.add_child(goal_text)
	var pause = Kit.button("", false, pause_game)
	pause.custom_minimum_size = Vector2(96, 96)
	pause.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pause.focus_mode = Control.FOCUS_NONE
	var bars = Kit.icon(38, Kit.paint_pause)
	bars.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	pause.add_child(bars)
	row.add_child(pause)

	boss_box = Kit.panel(Kit.wood(18))
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_column.add_child(boss_box)
	var boss_lines = Kit.column(6)
	boss_box.add_child(boss_lines)
	boss_name = Kit.label("", 32, Kit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, false)
	boss_lines.add_child(boss_name)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size.y = 32
	boss_bar.show_percentage = false
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_theme_stylebox_override("background", Kit.skin("progress_transparent", 15, 15, 0, Color(0.55, 0.35, 0.25)))
	boss_bar.add_theme_stylebox_override("fill", Kit.skin("progress_red", 15, 15, 0, Color(0.85, 0.8, 0.8)))
	boss_lines.add_child(boss_bar)

	tip = Kit.panel(Kit.skin("button_brown", 34, 16, 18))
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hud.add_child(tip)
	tip_text = Kit.label("", 30)
	tip.add_child(tip_text)
	set_hud_visible(false)
	relayout()

func set_hud_visible(value):
	hud.visible = value
	stick.visible = value

func view_size():
	return get_viewport().get_visible_rect().size

func is_roomy():
	var v = view_size()
	return v.x / v.y > 0.6

func is_wide():
	var v = view_size()
	return v.x > v.y

# Full-screen container that stays clear of notches and rounded corners.
func screen_root():
	var m = MarginContainer.new()
	m.theme = Kit.theme()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	apply_safe_area(m)
	return m

func apply_safe_area(m):
	var edge = {"left": 24.0, "top": 24.0, "right": 24.0, "bottom": 24.0}
	if OS.has_feature("mobile"):
		var window = Vector2(DisplayServer.window_get_size())
		var safe = DisplayServer.get_display_safe_area()
		var k = view_size() / window
		edge.left += max(0.0, safe.position.x * k.x)
		edge.top += max(0.0, safe.position.y * k.y)
		edge.right += max(0.0, (window.x - safe.end.x) * k.x)
		edge.bottom += max(0.0, (window.y - safe.end.y) * k.y)
	for side in edge:
		m.add_theme_constant_override("margin_" + side, int(edge[side]))

func relayout():
	apply_safe_area(hud)
	var width = min(view_size().x - 48, 700)
	hud_column.custom_minimum_size.x = width
	tip.custom_minimum_size.x = width
	hud_column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if is_wide() else Control.SIZE_SHRINK_CENTER
	# Tall phones have room under the status card. Wider screens need that space for the build pads.
	if is_roomy():
		tip.reparent(hud)
		tip.size_flags_vertical = Control.SIZE_SHRINK_END
	else:
		tip.reparent(hud_column)
	aim_camera()
	# Menus pick a portrait or landscape arrangement, so build the open one again.
	if menu and is_instance_valid(menu) and current_screen.is_valid():
		current_screen.call_deferred()

func aim_camera():
	if not cam:
		return
	var v = view_size()
	var aspect = v.x / v.y
	if title_view:
		# Low hero shot. The offsets keep the king clear of the menu panel.
		cam.rotation_degrees.x = -24
		cam.size = 9.5 if is_wide() else 7.0 / aspect
		cam.h_offset = -cam.size * aspect * 0.2 if is_wide() else 0.0
		cam.v_offset = 0.0 if is_wide() else -cam.size * 0.05
	else:
		cam.rotation_degrees.x = -55
		cam.h_offset = 0.0
		cam.v_offset = 0.0
		# Tall phones keep the full camp width; wide screens move closer.
		cam.size = 20.0 if is_wide() else max(26.0, 16.0 / aspect)

func open_screen(builder):
	playing = false
	touch = null
	drag = Vector2.ZERO
	set_hud_visible(false)
	if menu and is_instance_valid(menu):
		menu.queue_free()
	current_screen = builder
	menu = screen_root()
	ui.add_child(menu)
	return menu

func close_screen():
	if menu and is_instance_valid(menu):
		menu.queue_free()
	menu = null
	title_view = false
	aim_camera()

func press(action):
	return func():
		play_sfx(740.0, 0.07)
		action.call()

# Painted by the screen itself, so it always stays behind the panels.
func shade(root, color):
	root.draw.connect(func(): root.draw_rect(Rect2(Vector2.ZERO, root.size), color))
	root.resized.connect(root.queue_redraw)

func make_music_stream(combat):
	var wav = AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	var data = PackedByteArray()
	var menu_notes = [196.0, 246.94, 293.66, 392.0, 329.63, 293.66, 246.94, 220.0]
	var battle_notes = [146.83, 174.61, 220.0, 196.0, 164.81, 196.0, 246.94, 220.0]
	var notes = battle_notes if combat else menu_notes
	for i in range(22050 * 8):
		var t = float(i) / 22050.0
		var beat = fmod(t, 0.5)
		var note_index = int(t * 2.0) % notes.size()
		var freq = notes[note_index]
		var envelope = min(1.0, beat * 16.0) * max(0.0, 1.0 - beat * 1.4)
		var fundamental = sin(TAU * freq * t)
		var harmony = sin(TAU * freq * 2.0 * t) * 0.22
		var bass = sin(TAU * (freq * 0.5) * t) * 0.3
		var pulse = 0.75 if not combat else (0.55 + 0.2 * sin(TAU * 3.0 * t))
		var sample = int((fundamental + harmony + bass) * 2600.0 * envelope * pulse)
		data.append(sample & 255)
		data.append((sample >> 8) & 255)
	wav.data = data
	return wav

func set_combat_music(combat):
	if not music_player:
		return
	var target = combat_music_stream if combat else menu_music_stream
	if music_player.stream == target and music_player.playing:
		return
	music_player.stream = target
	music_player.volume_db = -20.0 if not combat else -24.0
	music_player.play()

func setup_audio():
	music_player = AudioStreamPlayer.new()
	sfx_player = AudioStreamPlayer.new()
	add_child(music_player)
	add_child(sfx_player)
	music_player.volume_db = -20.0
	sfx_player.volume_db = -8.0
	menu_music_stream = make_music_stream(false)
	combat_music_stream = make_music_stream(true)
	music_player.stream = menu_music_stream
	music_player.play()
	play_sfx(660.0, 0.09)

func play_sfx(frequency = 520.0, duration = 0.08):
	if not sfx_player:
		return
	var wav = AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var data = PackedByteArray()
	var count = int(22050.0 * duration)
	for i in range(count):
		var fade = 1.0 - float(i) / max(1, count)
		var sample = int(sin(TAU * frequency * i / 22050.0) * 6500.0 * fade)
		data.append(sample & 255)
		data.append((sample >> 8) & 255)
	wav.data = data
	sfx_player.stream = wav
	sfx_player.play()

func show_intro():
	set_hud_visible(false)
	intro_layer = screen_root()
	ui.add_child(intro_layer)
	shade(intro_layer, Color("4a2c17"))
	var list = Kit.column(10)
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	intro_layer.add_child(list)
	var crest = Kit.picture("round_brown", 210)
	crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crest.pivot_offset = Vector2(105, 105)
	list.add_child(crest)
	var crown = Kit.icon(110, Kit.paint_crown)
	crown.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	crest.add_child(crown)
	var studio = Kit.label("Rush Studio", 92, Kit.CREAM)
	studio.add_theme_font_override("font", Kit.title_font())
	list.add_child(studio)
	list.add_child(Kit.label("Crafting worlds. Defending kingdoms.", 30, Color("e3c39a")))
	list.modulate.a = 0.0
	crest.scale = Vector2(0.72, 0.72)
	var tween = create_tween()
	tween.tween_property(list, "modulate:a", 1.0, 0.6)
	tween.parallel().tween_property(crest, "scale", Vector2.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.2)
	tween.tween_callback(func():
		show_main_menu()
		ui.move_child(intro_layer, -1)
	)
	tween.tween_property(intro_layer, "modulate:a", 0.0, 0.5)
	tween.tween_callback(intro_layer.queue_free)

# A banner hanging over a parchment panel, centred on any screen shape.
func panel_screen(root, title, width):
	var stackup = Kit.column(-56)
	stackup.alignment = BoxContainer.ALIGNMENT_CENTER
	stackup.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stackup.custom_minimum_size.x = min(view_size().x - 48, width)
	root.add_child(stackup)
	stackup.add_child(Kit.banner(title))
	var card = Kit.panel(Kit.parchment())
	card.get_theme_stylebox("panel").content_margin_top = 76
	stackup.add_child(card)
	var list = Kit.column(18)
	card.add_child(list)
	return list

func show_menu(title, buttons, message = ""):
	var root = open_screen(show_menu.bind(title, buttons, message))
	shade(root, Color(0.20, 0.11, 0.05, 0.5))
	var list = panel_screen(root, title, 640)
	if message:
		list.add_child(Kit.label(message, 36))
	for i in buttons.size():
		list.add_child(Kit.button(buttons[i][0], i == 0, press(buttons[i][1])))

func show_main_menu():
	if not title_view:
		new_world()
		dress_camp()
		title_view = true
	aim_camera()
	set_combat_music(false)
	var root = open_screen(show_main_menu)
	var wide = is_wide()
	var list = Kit.column(0)
	list.custom_minimum_size.x = min(view_size().x - 48, 640)
	list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if wide else Control.SIZE_SHRINK_CENTER
	if wide:
		root.add_theme_constant_override("margin_left", int(view_size().x * 0.07))
		list.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(list)
	var name_text = Kit.label("King\nDefense" if wide else "King Defense", 190 if wide else 128, Kit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, false)
	name_text.add_theme_font_override("font", Kit.title_font())
	name_text.add_theme_constant_override("outline_size", 30)
	name_text.add_theme_constant_override("line_spacing", -120)
	name_text.add_theme_color_override("font_outline_color", Kit.INK)
	list.add_child(name_text)
	var gap = Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.custom_minimum_size.y = 40
	if not wide:
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(gap)
	var card = Kit.panel(Kit.parchment())
	list.add_child(card)
	var choices = Kit.column(18)
	card.add_child(choices)
	choices.add_child(Kit.button("Story Campaign", true, press(show_story_select), "Follow the king's journey"))
	choices.add_child(Kit.button("Endless Siege", false, press(start.bind(true, 0)), "How long can your walls hold?"))
	choices.add_child(Kit.label("A Rush Studio game", 26, Kit.INK_SOFT))

func show_story_select():
	var root = open_screen(show_story_select)
	shade(root, Color(0.20, 0.11, 0.05, 0.5))
	var list = panel_screen(root, "Select a Chapter", 640)
	for i in STORY_PANELS.size():
		list.add_child(Kit.button("Chapter %d" % (i + 1), true, press(show_storyboard.bind(i)), STORY[i][0].get_slice(": ", 1)))
	list.add_child(Kit.button("Back", false, press(show_main_menu)))

func show_storyboard(number):
	var root = open_screen(show_storyboard.bind(number))
	shade(root, Color(0.20, 0.11, 0.05, 0.5))
	var wide = is_wide()
	var list = panel_screen(root, STORY[number][0].get_slice(": ", 1), 1160 if wide else 672)
	var scenes = BoxContainer.new()
	scenes.vertical = not wide
	scenes.add_theme_constant_override("separation", 32 if wide else 22)
	list.add_child(scenes)
	for i in 2:
		var scene = Kit.column(10)
		scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scenes.add_child(scene)
		scene.add_child(story_picture(number, i == 1, 300 if wide else 210))
		scene.add_child(Kit.label(STORY_PANELS[number][i + 1], 29, Kit.INK, HORIZONTAL_ALIGNMENT_LEFT))
	var choices = BoxContainer.new()
	choices.vertical = not wide
	choices.add_theme_constant_override("separation", 18)
	list.add_child(choices)
	var begin = Kit.button("Begin Chapter", true, press(start.bind(false, number)))
	var back = Kit.button("Back", false, press(show_story_select))
	for b in ([back, begin] if wide else [begin, back]):
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(b)

# A small live 3D scene using the game's own characters.
func story_picture(number, heroes, height):
	var frame = SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size.y = height
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage = SubViewport.new()
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	frame.add_child(stage)
	var set_root = Node3D.new()
	stage.add_child(set_root)
	add_light(set_root, Color("a9cfe0") if heroes else Color("e2a07a"))
	var eye = Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = 4.6
	eye.position = Vector3(0, 5.4, 10)
	eye.rotation_degrees.x = -20
	set_root.add_child(eye)
	box(set_root, Vector3(60, 1, 16), GRASS if heroes else Color("a8764a"), Vector3(0, -0.5, 0))
	if heroes:
		character(BLUE, 1.2, Vector3(0, 0, 1), true, set_root)
		for x in [-1.9, 1.9]:
			character(BLUE, 0.95, Vector3(x, 0, 0), false, set_root)
		for x in [-4.4, 4.4]:
			model("building_tower_A_blue.gltf", set_root, 2.0, Vector3(x, 0, -1.5))
	else:
		if number == 2:
			character(RED, 1.75, Vector3(0, 0, -0.6), false, set_root)
		for x in ([-2.6, 2.6] if number == 2 else [-3.0, -1.0, 1.0, 3.0]):
			character(RED, 1.0, Vector3(x, 0, 0.6 if absf(x) < 2 else 0.0), false, set_root)
	return frame

# Set dressing behind the king on the title screen.
func dress_camp():
	pad_root.visible = false
	smithy.visible = false
	for x in [-3.0, 3.0]:
		model("building_tower_A_blue.gltf", world, 2.2, Vector3(x, 0, -3.5))
	model("building_home_A_blue.gltf", world, 2.6, Vector3(6.2, 0, -2.5))
	for x in range(-10, 11, 2):
		model("wall_straight.gltf", world, 2.0, Vector3(x, 0, -5.5))
	for x in [-1.7, 1.7]:
		character(BLUE, 1.0, Vector3(x, 0, 0), false)

func start(is_endless, number):
	endless = is_endless
	chapter = number
	close_screen()
	new_world()
	playing = true
	set_hud_visible(true)
	set_combat_music(true)

func main_menu():
	title_view = false
	show_main_menu()

func pause_game():
	if playing:
		show_menu("Paused", [["Resume", resume_game], ["Main Menu", main_menu]])

func resume_game():
	close_screen()
	playing = true
	set_hud_visible(true)

func next_chapter():
	chapter += 1
	kills = 0
	next_boss = STORY[chapter][1]
	hp = 100.0
	resume_game()

func first_button(node):
	if node is Button:
		return node
	for child in node.get_children():
		var found = first_button(child)
		if found:
			return found
	return null

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		pause_game()
	elif (event is InputEventKey or event is InputEventJoypadButton) and menu and is_instance_valid(menu) and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")) and get_viewport().gui_get_focus_owner() == null:
		var b = first_button(menu)
		if b:
			b.grab_focus()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touch = event.position if event.pressed and playing else null
		drag = Vector2.ZERO
	elif event is InputEventMouseMotion and touch != null:
		drag = ((event.position - touch) / 80.0).limit_length(1.0)

func update_hud(goal, me):
	health.value = hp
	var low = hp < 30
	health_fill.texture = load(Kit.ART + ("progress_red.png" if low else "progress_green.png"))
	health_label.text = "Health %d%%" % int(clamp(hp, 0, 100))
	title_text.text = ("Wave %d: %s" % [wave, wave_info.name] if wave > 0 else "Endless Siege") if endless else STORY[chapter][0]
	gold_text.text = str(gold)
	goal_text.text = "Enemies %d" % (foes.size() + wave_queue.size()) if endless else "Raiders %d/%d" % [min(kills, goal), goal]
	var message = ""
	for p in pads:
		if me.distance_to(p.at) < 1.9:
			message = "%s: %s" % [p.title, PAD_INFO[p.kind]]
			message += "\nFully upgraded" if p.maxed else "\n%d of %d gold paid" % [p.paid, p.cost]
	if message == "" and endless and wave > 0 and wave_break > 0:
		message = "Wave %d cleared! +20 health, +%d gold\nNext wave in %d" % [wave, Waves.bonus_for(wave), ceili(wave_break)]
	if message == "" and clock < 8.0:
		message = ("Drag anywhere to move." if OS.has_feature("mobile") else "Move with WASD, arrow keys or by dragging.") + "\nStand on a pad to spend gold."
	var boss = null
	for f in foes:
		if f.boss:
			boss = f
	boss_box.visible = boss != null
	if boss:
		boss_name.text = boss.title + (" (shielded)" if boss.shield > 0 else " (enraged)" if boss.enraged else "")
		boss_bar.max_value = boss.max_hp
		boss_bar.value = boss.hp
	tip.visible = message != ""
	tip_text.text = message

# A random spot out of view, on any side of the king.
func spawn_spot():
	var at = Vector3.ZERO
	for i in 12:
		var a = randf() * TAU
		at = king.node.position + Vector3(sin(a), 0, cos(a)) * 22.0
		if abs(at.x) < Land.LIMIT.x + 3 and abs(at.z) < Land.LIMIT.y + 3 and not in_camp(at * 0.8):
			break
	return at

func spawn(boss):
	var at = spawn_spot()
	var power = 1.0 + chapter * 0.4
	for i in (1 if boss else 3):
		var size = 3.2 if boss else 0.9
		var c = character(RED, size, at + Vector3(i * 1.2, 0, 0))
		# Stronger than the listed story values, so upgrades matter.
		add_foe(c, STORY[chapter][2] * 1.6 if boss else 3.0 * power, size, 1.4 if boss else 2.3, size, boss, 0.0, null, "story_%d" % chapter)

func add_foe(c, life, size, speed, damage, boss, reach = 0.0, bolt = null, kit = ""):
	var f = {"c": c, "hp": life, "max_hp": life, "size": size, "speed": speed, "damage": damage, "boss": boss, "range": reach, "bolt": bolt, "inside": false, "cast": randf_range(0.5, 1.5)}
	if boss:
		f.merge({"title": Bosses.KITS[kit].name, "skills": Bosses.KITS[kit].skills, "turn": 0, "next": "", "skill_wait": 2.5, "windup": 0.0, "dash": 0.0, "way": Vector3.ZERO, "struck": false, "shield": 0.0, "bubble": null, "enraged": false})
		# Contact damage grows without limit, but one ability never takes more than about half the health bar.
		f.skill_damage = min(10.0 * (pow(Waves.DAMAGE_GROWTH, wave * 0.6) if endless else 1.0), 34.0)
	foes.append(f)
	pop(c.node)

func boss_summon(at, count):
	for i in count:
		var a = i * TAU / count
		var spot = at + Vector3(sin(a), 0, cos(a)) * 3.0
		burst(spot + Vector3(0, 0.5, 0), Color("d9d2b8"), 6)
		if endless:
			spawn_wave_enemy(wave_info.second, spot)
		else:
			add_foe(character(RED, 0.9, spot), 3.0 * (1.0 + chapter * 0.4), 0.9, 2.3, 0.9, false)

func see_through(color):
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func warn_circle(owner, at, r, wait, damage, rock = null):
	at.y = 0.44
	var n = pivot(world, at)
	tube(n, r, r, 0.02, RED, Vector3.ZERO).material_override = see_through(Color(0.85, 0.15, 0.12, 0.30))
	var core = tube(n, r, r, 0.02, RED, Vector3(0, 0.02, 0))
	core.material_override = see_through(Color(0.85, 0.15, 0.12, 0.45))
	core.scale = Vector3(0.05, 1, 0.05)
	core.create_tween().tween_property(core, "scale", Vector3.ONE, wait)
	if rock:
		var fall = ball(n, 0.55, rock, Vector3(0, 16, 0))
		fall.create_tween().tween_property(fall, "position:y", 0.3, wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	hazards.append({"n": n, "at": at, "r": r, "wait": wait, "damage": damage, "owner": owner})

func warn_strip(owner, at, way, length, width):
	var n = pivot(world, Vector3(at.x, 0.44, at.z))
	n.rotation.y = atan2(way.x, way.z)
	box(n, Vector3(width * 2, 0.02, length), RED, Vector3(0, 0, length / 2)).material_override = see_through(Color(0.85, 0.15, 0.12, 0.40))
	hazards.append({"n": n, "at": at, "r": 0.0, "wait": 1.0, "damage": 0.0, "owner": owner})

func run_hazards(me, delta):
	for h in hazards.duplicate():
		h.wait -= delta
		if h.wait > 0 and h.owner.hp > 0:
			continue
		hazards.erase(h)
		h.n.queue_free()
		if h.damage > 0 and h.owner.hp > 0:
			burst(h.at, Color("e9b48a"), 12)
			play_sfx(95.0, 0.2)
			if Vector2(h.at.x - me.x, h.at.z - me.z).length() < h.r + 0.2:
				hurt_king(h.damage)

func hurt_king(amount):
	hp -= amount
	play_sfx(180.0, 0.12)
	float_text("-%d" % amount, king.node.position + Vector3(0, 3.0, 0), Color("ff8a70"))

# ---------- Endless Siege waves ----------

func next_wave():
	wave += 1
	wave_info = Waves.details(wave)
	wave_queue = []
	for i in wave_info.count:
		wave_queue.append(wave_info.second if i % 4 == 3 else wave_info.main)
	if wave_info.boss:
		wave_queue.insert(wave_queue.size() / 2, "boss")
	spawn_wait = 1.5
	play_sfx(300.0, 0.3)
	announce("Wave %d" % wave, wave_info.name, wave_info.warning)

func run_waves(delta):
	if wave_break > 0:
		wave_break -= delta
		if wave_break <= 0:
			next_wave()
		return
	spawn_wait -= delta
	if spawn_wait <= 0 and not wave_queue.is_empty() and foes.size() < Waves.MAX_ALIVE:
		spawn_wait = wave_info.gap
		var at = spawn_spot()
		for i in min(3, wave_queue.size()):
			spawn_wave_enemy(wave_queue.pop_front(), at + Vector3(i * 1.3, 0, 0))
	elif wave_queue.is_empty() and foes.is_empty():
		wave_break = 5.0
		hp = min(100.0, hp + 20.0)
		gold += Waves.bonus_for(wave)
		play_sfx(840.0, 0.25)

func spawn_wave_enemy(kind, at):
	var boss = kind == "boss"
	var look = Waves.LOOKS[wave_info.boss if boss else kind]
	var size = look.size * wave_info.grow * (2.7 if boss else 1.0)
	var c = character(RED, size, at, false, null, look, wave_info.tint)
	var life = wave_info.hp * look.hp * (Waves.BOSS_HEALTH if boss else 1.0)
	var speed = look.speed * wave_info.speed * (0.7 if boss else 1.0)
	var damage = look.damage * wave_info.damage * (3.0 if boss else 0.9)
	add_foe(c, life, size, speed, damage, boss, look.get("range", 0.0), look.get("bolt"), wave_info.boss)

func announce(title, line, detail):
	if announcement and is_instance_valid(announcement):
		announcement.queue_free()
	announcement = Kit.column(-26)
	announcement.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	announcement.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud.add_child(announcement)
	announcement.add_child(Kit.banner(title))
	var card = Kit.panel(Kit.wood(30))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size.x = 440
	announcement.add_child(card)
	var lines = Kit.column(0)
	card.add_child(lines)
	lines.add_child(Kit.label(line, 42, Kit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, false))
	lines.add_child(Kit.label(detail, 29, Kit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, false))
	# Empty space underneath lifts the sign above the king.
	var lift = Control.new()
	lift.custom_minimum_size.y = 460
	lift.mouse_filter = Control.MOUSE_FILTER_IGNORE
	announcement.add_child(lift)
	announcement.modulate.a = 0.0
	var tween = announcement.create_tween()
	tween.tween_property(announcement, "modulate:a", 1.0, 0.25)
	tween.tween_interval(2.4)
	tween.tween_property(announcement, "modulate:a", 0.0, 0.4)
	tween.tween_callback(announcement.queue_free)

func cast_bolt(f, target):
	f.cast = 2.2
	swing_arm(f.c)
	fire_bolt(f, target, min(5.0 * f.damage, 20.0))

func fire_bolt(f, target, damage):
	var from = f.c.node.position + Vector3(0, 1.1 * f.size, 0)
	var aim = Vector3(target.x, 1.0, target.z)
	var color = f.bolt if f.bolt else Color("ff7a3c")
	var n = ball(world, 0.24 * max(1.0, f.size * 0.7), color, from)
	bolts.append({"n": n, "way": (aim - from).normalized() * 9.0, "life": 2.2, "damage": damage})

func move_bolts(me, delta):
	for b in bolts.duplicate():
		b.n.position += b.way * delta
		b.life -= delta
		var struck = Vector2(b.n.position.x - me.x, b.n.position.z - me.z).length() < 0.8
		if struck:
			hurt_king(b.damage)
		if struck or b.life <= 0:
			bolts.erase(b)
			b.n.queue_free()

# Slides anyone who walks into a building, tree or pond around it.
func around_solids(at, r):
	for s in solids:
		var gap = Vector2(at.x - s[0].x, at.z - s[0].z)
		var need = s[1] + r
		if abs(gap.x) < need and abs(gap.y) < need and gap.length() < need:
			gap = (gap.normalized() if gap.length() > 0.01 else Vector2.RIGHT).rotated(0.03) * need
			at.x = s[0].x + gap.x
			at.z = s[0].z + gap.y
	return at

func in_camp(at):
	return abs(at.x) < Land.CAMP.x + 0.4 and abs(at.z) < Land.CAMP.y + 0.4

func shoot(from, power, reach = 10.0):
	var best = null
	for f in foes:
		var d = from.distance_to(f.c.node.position)
		if d < reach:
			best = f
			reach = d
	if best == null:
		return false
	play_sfx(390.0 if weapon == 0 else 470.0, 0.045)
	var n = box(world, Vector3(0.1, 0.1, 0.9), Looks.KING[weapon].arrow, from + Vector3(0, 1.2, 0))
	arrows.append({"n": n, "target": best, "power": power})
	return true

func hit(f, power):
	if f.hp <= 0:
		return
	if f.boss and f.shield > 0:
		play_sfx(620.0, 0.03)
		return
	play_sfx(210.0, 0.055)
	f.hp -= power
	var at = f.c.node.position
	var number = text(world, "-%d" % power, at + Vector3(randf_range(-0.6, 0.6), f.size * 2.2, 0), 44)
	var t = number.create_tween()
	t.tween_property(number, "position:y", number.position.y + 1.2, 0.5)
	t.tween_callback(number.queue_free)
	if f.hp <= 0:
		foes.erase(f)
		kills += 1
		var fall = f.c.node.create_tween()
		fall.tween_property(f.c.node, "rotation:x", -PI / 2, 0.25)
		fall.tween_property(f.c.node, "scale", Vector3.ONE * 0.01, 0.25)
		fall.tween_callback(f.c.node.queue_free)
		for i in (20 if f.boss else 1 + min(wave / 4, 3)):
			var spot = at + Vector3(randf_range(-1, 1), 0.4, randf_range(-1, 1))
			var coin = tube(world, 0.34, 0.34, 0.12, Color("ffcf36"), spot)
			coin.rotation.x = PI / 2
			var coin_mat = StandardMaterial3D.new()
			coin_mat.albedo_color = Color("ffd447")
			coin_mat.metallic = 0.72
			coin_mat.roughness = 0.22
			coin_mat.emission_enabled = true
			coin_mat.emission = Color("a87912")
			coin.material_override = coin_mat
			coins.append(coin)
		if f.boss and not endless:
			if chapter < STORY.size() - 1:
				show_menu("Chapter Clear!", [["Next Chapter", next_chapter]])
			else:
				show_menu("The Kingdom Is Safe", [["Main Menu", main_menu]])

func buy(p):
	p.paid = 0
	play_sfx(560.0, 0.10)
	if p.kind == "ARCHER":
		var a = new_archer(p.at, 0.9)
		archers.append(a)
		pop(a.node)
		p.cost += 3
	elif p.kind == "ARCHER UP":
		archer_level = min(archer_level + 1, 5)
		p.cost += 25
		refresh_archers()
		celebrate(king.node.position, "Archers level %d!" % (archer_level + 1))
	elif p.kind == "TOWER":
		var spot = TOWER_SPOTS[towers.size() % TOWER_SPOTS.size()]
		var before = Looks.level(max(1, towers.size()))
		var at = Vector3(spot[0], 0, spot[1])
		solids.append([at, 1.0])
		towers.append(make_tower(at))
		if Looks.level(towers.size()) > before:
			refresh_towers()
			celebrate(king.node.position, "Towers level %d!" % (Looks.level(towers.size()) + 1))
		p.cost += 10
	elif p.kind == "WEAPON":
		weapon += 1
		p.cost += 25
		refresh_king()
		celebrate(king.node.position, "King level %d!" % (weapon + 1))
		pop(king.node)
	elif p.kind == "WALL":
		build_wall(min(tier, WALLS.size() - 1))
		celebrate(king.node.position, "%s wall!" % WALLS[min(tier, WALLS.size() - 1)][0].capitalize())
		tier = min(tier + 1, WALLS.size())
		p.cost = 120 if tier >= WALLS.size() else WALLS[tier][2]
	else:
		var spot = HOUSE_SPOTS[houses % HOUSE_SPOTS.size()]
		var before = Looks.level(max(1, houses))
		var at = Vector3(spot[0], 0, spot[1])
		solids.append([at, 1.05])
		houses += 1
		homes.append(make_house(at))
		if Looks.level(houses) > before:
			refresh_houses()
			celebrate(king.node.position, "Houses level %d!" % (Looks.level(houses) + 1))
		p.cost += 15

func build_wall(level):
	for post in posts:
		post.queue_free()
	posts = []
	fence = float(WALLS[level][1])
	var spots = []
	for x in [-9, -7, -5, -3, 3, 5, 7, 9]:
		for z in [-Land.CAMP.y, Land.CAMP.y]:
			spots.append([Vector3(x, 0, z), 0.0, 2.0])
	for z in [-7.25, -4.75, -2.25, 2.25, 4.75, 7.25]:
		for x in [-Land.CAMP.x, Land.CAMP.x]:
			spots.append([Vector3(x, 0, z), PI / 2, 2.5])
	var color = WALLS[level][3]
	for spot in spots:
		var piece = model("fence_wood_straight.gltf" if level == 0 else "wall_straight.gltf", world, spot[2], spot[0])
		piece.rotation.y = spot[1]
		if level >= 2:
			for mesh in piece.find_children("*", "MeshInstance3D", true, false):
				var m = StandardMaterial3D.new()
				m.albedo_color = color
				if WALLS[level][0] == "IRON":
					m.metallic = 0.5
					m.roughness = 0.35
				elif WALLS[level][0] == "OBSIDIAN":
					m.roughness = 0.15
					m.emission_enabled = true
					m.emission = Color("140a24")
				elif WALLS[level][0] == "DIAMOND":
					m.metallic = 0.4
					m.roughness = 0.1
					m.emission_enabled = true
					m.emission = Color("126c80")
				mesh.material_override = m
		posts.append(piece)
		pop(piece)
	if level == 0:
		return
	# Better walls also get taller pillars at the corners and gates.
	var tall = 1.7 + level * 0.28
	var stone = color if level >= 2 else Color("b9bdc4")
	for x in [-Land.CAMP.x, -2.0, 2.0, Land.CAMP.x]:
		for z in [-Land.CAMP.y, Land.CAMP.y]:
			var pillar = pivot(world, Vector3(x, 0, z))
			box(pillar, Vector3(0.75, tall, 0.75), stone.darkened(0.08), Vector3(0, tall / 2, 0))
			box(pillar, Vector3(0.98, 0.22, 0.98), stone.lightened(0.12), Vector3(0, tall, 0))
			if level >= 3:
				ball(pillar, 0.3, [Color("d64541"), Color("e8fbff"), Color("b06cff")][level - 3], Vector3(0, tall + 0.36, 0))
			posts.append(pillar)
			pop(pillar)

func _process(delta):
	# On PC the stick only shows while dragging. On phones it also marks where to put your thumb.
	stick.modulate.a = 1.0 if touch != null else (0.7 if OS.has_feature("mobile") else 0.0)
	stick.position = touch if touch != null else Vector2(view_size().x * 0.5, view_size().y - (330 if is_roomy() else 200))
	knob.position = drag * 80 - knob.size / 2
	cam.position = king.node.position + (cam.basis.z * 24.0 + Vector3(0, 1.2, 0) if title_view else Vector3(0, 20, 14))
	if not playing:
		animate(king, Vector3.ZERO, delta)
		return
	clock += delta
	var move = Vector3(drag.x, 0, drag.y)
	var keys = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	keys += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	keys = keys.limit_length(1.0)
	if keys != Vector2.ZERO:
		move = Vector3(keys.x, 0, keys.y)
	var me = king.node.position + move * 7 * delta
	me = around_solids(me, 0.45)
	me.x = clamp(me.x, -Land.LIMIT.x, Land.LIMIT.x)
	me.z = clamp(me.z, -Land.LIMIT.y, Land.LIMIT.y)
	king.node.position = me
	ring.position = me + Vector3(0, 0.15, 0)
	animate(king, move, delta)

	for i in archers.size():
		var a = archers[i]
		var angle = i * TAU / archers.size()
		var gap = me + Vector3(sin(angle), 0, cos(angle)) * 2 - a.node.position
		a.node.position += gap * min(1.0, delta * 5)
		animate(a, gap if gap.length() > 0.2 else Vector3.ZERO, delta)

	shoot_wait -= delta
	if shoot_wait <= 0:
		shoot_wait = max(0.18, 0.6 - weapon * 0.12 - archer_level * 0.025)
		for c in [king] + archers:
			var attack_power = 1 + weapon + (archer_level if c != king else 0)
			if shoot(c.node.position, attack_power):
				swing_arm(c)
		for t in towers:
			shoot(t.position + Vector3(0, 3.0, 0), 2 + weapon + Looks.level(max(1, towers.size())), 13.0)

	var goal = 0
	if endless:
		run_waves(delta)
	else:
		spawn_wait -= delta
		if spawn_wait <= 0:
			spawn_wait = max(1.5, 4.5 - clock * 0.02)
			spawn(false)
		goal = STORY[chapter][1]
		if kills >= goal and next_boss > 0:
			next_boss = 0
			spawn(true)
	move_bolts(me, delta)
	run_hazards(me, delta)

	for f in foes.duplicate():
		if f.boss and Bosses.act(self, f, me, delta):
			continue
		var at = f.c.node.position
		var step = around_solids(at.move_toward(me, f.speed * delta), 0.35)
		f.cast -= delta
		if f.range > 0 and at.distance_to(me) < f.range:
			animate(f.c, Vector3.ZERO, delta)
			f.c.node.rotation.y = lerp_angle(f.c.node.rotation.y, atan2(me.x - at.x, me.z - at.z), min(1.0, delta * 12))
			if f.cast <= 0:
				cast_bolt(f, me)
		elif fence > 0 and in_camp(step) and not in_camp(at):
			fence -= f.damage * 4 * delta
			animate(f.c, Vector3.ZERO, delta)
			if randf() < delta * 2:
				swing_arm(f.c)
		elif at.distance_to(me) > f.size * 0.7 + 0.4:
			f.c.node.position = step
			animate(f.c, me - at, delta)
		else:
			hp -= f.damage * 4 * delta
			if randf() < delta * 2:
				swing_arm(f.c)
	if fence <= 0:
		if not posts.is_empty():
			for post in posts:
				post.queue_free()
			posts = []
			tier = 0
			for p in pads:
				if p.kind == "WALL":
					p.cost = WALLS[0][2]
					p.paid = 0
					update_pad(p)
	for i in foes.size():
		for j in range(i + 1, foes.size()):
			var one = foes[i].c.node
			var two = foes[j].c.node
			var apart = two.position - one.position
			var need = (foes[i].size + foes[j].size) * 0.5
			if apart.length() < need:
				var push = apart.normalized() * (need - apart.length()) * 0.5
				one.position -= push
				two.position += push
	# Crowds can shove each other, but nobody gets through a wall that still stands.
	for f in foes:
		var at = f.c.node.position
		if not in_camp(at):
			f.inside = false
		elif fence <= 0:
			f.inside = true
		elif not f.inside:
			var out = Vector2(Land.CAMP.x + 0.45, Land.CAMP.y + 0.45)
			if out.x - abs(at.x) < out.y - abs(at.z):
				f.c.node.position.x = out.x if at.x > 0 else -out.x
			else:
				f.c.node.position.z = out.y if at.z > 0 else -out.y

	for a in arrows.duplicate():
		if not playing:
			break
		var f = a.target
		if f.hp <= 0:
			arrows.erase(a)
			a.n.queue_free()
			continue
		var to = f.c.node.position + Vector3(0, f.size, 0)
		var way = to - a.n.position
		a.n.rotation = Vector3(-atan2(way.y, Vector2(way.x, way.z).length()), atan2(way.x, way.z), 0)
		a.n.position = a.n.position.move_toward(to, 24 * delta)
		if a.n.position.distance_to(to) < 0.3:
			arrows.erase(a)
			a.n.queue_free()
			hit(f, a.power)

	for coin in coins.duplicate():
		coin.rotate_y(delta * 4)
		var d = coin.position.distance_to(me)
		if d < 3:
			coin.position = coin.position.move_toward(me + Vector3(0, 0.5, 0), 14 * delta)
		if d < 1:
			coins.erase(coin)
			coin.queue_free()
			gold += 1
			play_sfx(920.0, 0.045)
	# Better houses earn more: +25% per level.
	income += delta * houses * (1.0 + 0.25 * Looks.level(max(1, houses)))
	if income >= 3:
		income -= 3
		gold += 1
		play_sfx(520.0, 0.045)
	while stack.size() < min(gold, 50):
		stack.append(tube(king.node, 0.22, 0.22, 0.09, GOLD, Vector3(0, 0.8 + stack.size() * 0.11, -0.65)))
	while stack.size() > min(gold, 50):
		stack.pop_back().queue_free()

	pay_wait -= delta
	for p in pads:
		if me.distance_to(p.at) < 1.4 and gold > 0 and pay_wait <= 0 and not p.maxed:
			pay_wait = 0.08
			gold -= 1
			p.paid += 1
			if p.paid >= p.cost:
				buy(p)
			update_pad(p)

	update_hud(goal, me)
	if hp <= 0 and playing:
		play_sfx(150.0, 0.35)
		show_menu("The King Has Fallen", [["Try Again", start.bind(endless, chapter)], ["Main Menu", main_menu]], ("You reached wave %d\n" % wave if endless else "") + "Enemies defeated: %d" % kills)
