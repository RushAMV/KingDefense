extends Node3D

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

var world; var cam; var king; var ui; var health; var menu; var ring; var knob
var mats = {}
var foes = []; var archers = []; var towers = []; var coins = []; var arrows = []; var pads = []; var stack = []; var posts = []
var tier = 0; var gold_text; var goal_text; var title_text
const WALLS = [["WOOD", 300, 12, null], ["STONE", 700, 30, Color.WHITE], ["BRICK", 1300, 60, Color("d9684a")], ["DIAMOND", 2200, 100, Color("6ff3ff")]]
var playing = false; var endless = false; var chapter = 0
var gold; var hp; var weapon; var fence; var houses; var kills; var next_boss; var clock
var spawn_wait; var shoot_wait; var pay_wait; var income
var music_player; var sfx_player; var health_label; var intro_layer
var menu_music_stream; var combat_music_stream
var hud_elements = []
var archer_level = 0
var touch = null; var drag = Vector2.ZERO

func _ready():
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("9cc44e")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.45
	add_child(env)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 26
	cam.rotation_degrees.x = -55
	add_child(cam)
	build_ui()
	setup_audio()
	new_world()
	show_intro()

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

func character(color, size, at, is_king = false):
	var root = pivot(world, at)
	root.scale = Vector3.ONE * size
	var file = "Knight.glb" if is_king else ("Barbarian.glb" if color == RED else "Rogue_Hooded.glb")
	var m = load("res://assets/" + file).instantiate()
	m.scale = Vector3.ONE * 0.85
	root.add_child(m)
	var unused = ["1H_Sword_Offhand", "Badge_Shield", "Rectangle_Shield", "Spike_Shield", "2H_Sword", "Knight_Helmet", "Knife_Offhand", "1H_Crossbow", "Knife", "Throwable", "1H_Axe_Offhand", "2H_Axe", "Mug"]
	for n in m.find_children("*", "MeshInstance3D", true, false):
		var part_name = String(n.name).to_lower()
		if String(n.name) in unused or (is_king and (part_name.contains("sword") or part_name.contains("shield") or part_name.contains("crossbow"))):
			n.visible = false
	var anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	for loop in ["Idle", "Running_A"]:
		anim.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	anim.play("Idle")
	if is_king:
		tube(root, 0.42, 0.36, 0.25, GOLD, Vector3(0, 2.15, 0))
		for i in 5:
			var a = i * TAU / 5
			tube(root, 0.0, 0.1, 0.25, GOLD, Vector3(sin(a) * 0.33, 2.38, cos(a) * 0.33))
	if color == RED:
		tube(root, 0.6, 0.6, 0.04, RED, Vector3(0, 0.08, 0))
	var bow = make_bow(root) if is_king else null
	var attack = "1H_Melee_Attack_Chop" if color == RED else "2H_Ranged_Shoot"
	return {"node": root, "anim": anim, "attack": attack, "busy": 0.0, "bow": bow}

func rod(parent, a, b, radius, color):
	var direction = b - a
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = direction.length()
	var node = part(parent, mesh, color, (a + b) * 0.5)
	node.quaternion = Quaternion(Vector3.UP, direction.normalized())
	return node

func make_bow(parent):
	var holder = pivot(parent, Vector3(0.55, 1.25, 0.35))
	var count = 2 if weapon >= 1 else 1
	for tier_index in count:
		var offset = Vector3(tier_index * 0.18, 0, tier_index * -0.08)
		var wood = Color("8b4d2c") if weapon == 0 else Color("c78a3c")
		var pts = [Vector3(0, -0.48, 0), Vector3(0.20, -0.28, 0), Vector3(0.28, 0, 0), Vector3(0.20, 0.28, 0), Vector3(0, 0.48, 0)]
		for i in range(pts.size() - 1):
			rod(holder, pts[i] + offset, pts[i + 1] + offset, 0.045 if weapon == 0 else 0.055, wood)
		rod(holder, pts[0] + offset, pts[4] + offset, 0.012, Color("eee6d2"))
	return holder

func refresh_bow():
	if king and is_instance_valid(king.node):
		if king.bow and is_instance_valid(king.bow):
			king.bow.queue_free()
		king.bow = make_bow(king.node)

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
	box(world, Vector3(70, 1, 90), GRASS, Vector3(0, -0.5, 0))
	# A readable dirt lane with soft grassy shoulders.
	box(world, Vector3(4.2, 0.12, 60), Color("c9a477"), Vector3(0, 0.02, 0))
	box(world, Vector3(48, 0.12, 3.6), Color("c9a477"), Vector3(0, 0.025, 0))
	box(world, Vector3(14, 0.14, 12), Color("b98b5d"), Vector3(0, 0.04, 0))
	for i in range(44):
		var x = randf_range(-30, 30)
		var z = randf_range(-40, 40)
		if abs(x) > 3.2 and abs(z) > 2.8:
			var patch = box(world, Vector3(randf_range(0.5, 1.5), 0.025, randf_range(0.5, 1.5)), GRASS_LIGHT if i % 2 == 0 else Color("5f9848"), Vector3(x, 0.025, z))
			patch.rotation.y = randf_range(0, TAU)
	for i in 16:
		model("trees_A_medium.gltf", world, 3.0, Vector3((15.5 + i % 2) * (-1 if i % 2 else 1), 0, -22 + i * 3))
	model("building_blacksmith_blue.gltf", world, 3.2, Vector3(-11, 0, 9))
	king = character(BLUE, 1.3, Vector3(0, 0, 1), true)
	var torus = TorusMesh.new()
	torus.inner_radius = 1.0
	torus.outer_radius = 1.12
	ring = part(world, torus, Color.WHITE, king.node.position)
	pads = []
	for d in [["ARCHER", -4.5, -3, 5], ["TOWER", 4.5, -3, 15], ["WEAPON", -4.5, 3, 20], ["WALL", 4.5, 3, 12], ["HOUSE", 0, 4.5, 25], ["ARCHER UP", 0, -4.5, 35]]:
		var at = Vector3(d[1], 0.1, d[2])
		box(world, Vector3(2.75, 0.22, 2.35), Color("65452f"), at + Vector3(0, 0.08, 0))
		box(world, Vector3(2.58, 0.12, 2.18), STONE, at + Vector3(0, 0.22, 0))
		var fill = box(world, Vector3(2.42, 0.035, 2.02), Color("8fbf70"), at + Vector3(0, 0.30, 0))
		fill.scale.x = 0.01
		var label = text(world, "", at + Vector3(0, 0.78, 0), 21)
		label.modulate = Color("fff7df")
		label.pixel_size = 0.008
		label.outline_size = 10
		var pad = {"kind": d[0], "at": at, "cost": d[3], "paid": 0, "fill": fill, "label": label}
		pads.append(pad)
		update_pad(pad)

func update_pad(p):
	var title = p.kind
	var detail = ""
	if p.kind == "WALL":
		title = "REPAIR WALL" if tier >= 4 else WALLS[tier][0] + " WALL"
		detail = "BLOCKS RAIDERS"
	elif p.kind == "HOUSE":
		detail = "PASSIVE GOLD / 3 SEC"
	elif p.kind == "ARCHER":
		detail = "ADDS A DEFENDER"
	elif p.kind == "ARCHER UP":
		detail = "ARCHER DAMAGE +1"
	elif p.kind == "TOWER":
		detail = "AUTO-FIRE DEFENSE"
	elif p.kind == "WEAPON":
		detail = "KING BOW UPGRADE"
	p.label.text = "%s\n%s\n%d gold" % [title, detail, p.cost - p.paid]
	p.fill.scale.x = max(0.01, p.paid / float(p.cost))

func style(color, radius = 24):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(4)
	s.border_color = Color(1, 1, 1, 0.5)
	return s

func words(at, width, size, align):
	var l = Label.new()
	l.position = at
	l.size = Vector2(width, size + 14)
	l.clip_text = true
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	ui.add_child(l)
	return l

func build_ui():
	ui = CanvasLayer.new()
	add_child(ui)
	hud_elements.clear()
	var card = Panel.new()
	card.position = Vector2(22, 42)
	card.size = Vector2(676, 196)
	card.add_theme_stylebox_override("panel", style(Color(0.075, 0.10, 0.14, 0.91), 28))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(card)
	hud_elements.append(card)
	title_text = words(Vector2(55, 55), 610, 30, HORIZONTAL_ALIGNMENT_CENTER)
	title_text.add_theme_color_override("font_color", Color("f5e9c9"))
	hud_elements.append(title_text)
	health = ProgressBar.new()
	health.position = Vector2(55, 105)
	health.size = Vector2(610, 30)
	health.show_percentage = false
	health.add_theme_stylebox_override("background", style(Color("3a3d52"), 12))
	health.add_theme_stylebox_override("fill", style(Color("46c95a"), 12))
	ui.add_child(health)
	hud_elements.append(health)
	health_label = words(Vector2(55, 137), 610, 20, HORIZONTAL_ALIGNMENT_CENTER)
	health_label.add_theme_font_size_override("font_size", 18)
	health_label.add_theme_color_override("font_color", Color("e9f3ff"))
	hud_elements.append(health_label)
	gold_text = words(Vector2(55, 176), 260, 34, HORIZONTAL_ALIGNMENT_LEFT)
	gold_text.modulate = Color("ffd65a")
	hud_elements.append(gold_text)
	goal_text = words(Vector2(325, 176), 340, 34, HORIZONTAL_ALIGNMENT_RIGHT)
	hud_elements.append(goal_text)
	var base = dot(180, Color(1, 1, 1, 0.3))
	knob = dot(84, Color(1, 1, 1, 0.9))
	knob.set_meta("base", base)
	hud_elements.append(base)
	hud_elements.append(knob)
	set_hud_visible(false)

func set_hud_visible(value):
	for element in hud_elements:
		if is_instance_valid(element):
			element.visible = value

func dot(size, color):
	var p = Panel.new()
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(size / 2)
	p.add_theme_stylebox_override("panel", s)
	p.size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(p)
	return p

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
	intro_layer = Control.new()
	intro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(intro_layer)
	var view = get_viewport().get_visible_rect().size
	var cx = view.x * 0.5
	var cy = view.y * 0.5
	var bg = ColorRect.new()
	bg.color = Color(0.025, 0.035, 0.055, 0.88)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_layer.add_child(bg)
	var top = ColorRect.new()
	top.position = Vector2(view.x * 0.12, cy - 220)
	top.size = Vector2(view.x * 0.76, 2)
	top.color = Color("b78b4c")
	intro_layer.add_child(top)
	var crest = Panel.new()
	crest.position = Vector2(cx - 92, cy - 190)
	crest.size = Vector2(184, 184)
	var crest_style = StyleBoxFlat.new()
	crest_style.bg_color = Color("172638")
	crest_style.border_color = Color("d8b36b")
	crest_style.set_border_width_all(4)
	crest_style.set_corner_radius_all(34)
	crest.add_theme_stylebox_override("panel", crest_style)
	intro_layer.add_child(crest)
	var emblem = Label.new()
	emblem.text = "♛"
	emblem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	emblem.add_theme_font_size_override("font_size", 112)
	emblem.add_theme_color_override("font_color", Color("f0cd83"))
	crest.add_child(emblem)
	var studio = Label.new()
	studio.text = "RUSH STUDIO"
	studio.position = Vector2(20, cy + 30)
	studio.size = Vector2(view.x - 40, 74)
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.add_theme_font_size_override("font_size", 46)
	studio.add_theme_color_override("font_color", Color("fff0d2"))
	intro_layer.add_child(studio)
	var subtitle = Label.new()
	subtitle.text = "CRAFTING WORLDS. DEFENDING KINGDOMS."
	subtitle.position = Vector2(20, cy + 104)
	subtitle.size = Vector2(view.x - 40, 42)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color("c6b99f"))
	intro_layer.add_child(subtitle)
	var bottom = ColorRect.new()
	bottom.position = Vector2(view.x * 0.12, cy + 178)
	bottom.size = Vector2(view.x * 0.76, 2)
	bottom.color = Color("b78b4c")
	intro_layer.add_child(bottom)
	var credit = Label.new()
	credit.text = "PRESENTS"
	credit.position = Vector2(20, cy + 192)
	credit.size = Vector2(view.x - 40, 34)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.add_theme_font_size_override("font_size", 15)
	credit.add_theme_color_override("font_color", Color("aab5c2"))
	intro_layer.add_child(credit)
	intro_layer.modulate.a = 0.0
	crest.scale = Vector2(0.72, 0.72)
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(intro_layer, "modulate:a", 1.0, 0.8)
	tween.tween_property(crest, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(1.6)
	tween.tween_property(intro_layer, "modulate:a", 0.0, 0.65)
	tween.tween_callback(func():
		intro_layer.queue_free()
		show_main_menu()
	)

func show_menu(title, buttons):
	playing = false
	touch = null
	drag = Vector2.ZERO
	set_hud_visible(false)
	if menu and is_instance_valid(menu):
		menu.queue_free()
	menu = Control.new()
	ui.add_child(menu)
	var shade = ColorRect.new()
	shade.color = Color(0.035, 0.055, 0.075, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var card = Panel.new()
	card.position = Vector2(48, 335)
	card.size = Vector2(624, 610)
	card.add_theme_stylebox_override("panel", style(Color(0.075, 0.10, 0.16, 0.94), 34))
	menu.add_child(card)
	var list = VBoxContainer.new()
	list.position = Vector2(105, 385)
	list.size = Vector2(510, 500)
	list.add_theme_constant_override("separation", 30)
	menu.add_child(list)
	var head = Label.new()
	head.text = title
	head.custom_minimum_size = Vector2(500, 105)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 48)
	head.add_theme_color_override("font_color", Color("f7edda"))
	head.add_theme_constant_override("outline_size", 14)
	head.add_theme_color_override("font_outline_color", DARK)
	list.add_child(head)
	for b in buttons:
		var button = Button.new()
		button.text = b[0]
		button.custom_minimum_size.y = 104
		button.add_theme_font_size_override("font_size", 36)
		button.pressed.connect(func():
			play_sfx(740.0, 0.07)
			b[1].call()
		)
		button.add_theme_stylebox_override("normal", style(Color("286bd1"), 24))
		button.add_theme_stylebox_override("hover", style(Color("3d82e8"), 24))
		button.add_theme_stylebox_override("pressed", style(Color("1d4fa5"), 24))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		list.add_child(button)

func show_main_menu():
	playing = false
	set_hud_visible(false)
	if menu and is_instance_valid(menu):
		menu.queue_free()
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu)
	var view = get_viewport().get_visible_rect().size
	var w = view.x
	var h = view.y
	var shade = ColorRect.new()
	shade.color = Color(0.025, 0.04, 0.065, 0.76)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	# Ornate top banner and medieval title treatment.
	var top = Panel.new()
	top.position = Vector2(w * 0.08, h * 0.075)
	top.size = Vector2(w * 0.84, 58)
	var top_style = StyleBoxFlat.new()
	top_style.bg_color = Color(0.07, 0.10, 0.15, 0.94)
	top_style.border_color = Color("b78b4c")
	top_style.set_border_width_all(2)
	top_style.set_corner_radius_all(12)
	top.add_theme_stylebox_override("panel", top_style)
	menu.add_child(top)
	var studio = Label.new()
	studio.text = "✦  R U S H   S T U D I O   P R E S E N T S  ✦"
	studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	studio.add_theme_font_size_override("font_size", 16)
	studio.add_theme_color_override("font_color", Color("e3c58b"))
	top.add_child(studio)
	var crest = Panel.new()
	crest.position = Vector2(w * 0.5 - 48, h * 0.16)
	crest.size = Vector2(96, 96)
	var crest_style = StyleBoxFlat.new()
	crest_style.bg_color = Color("18283a")
	crest_style.border_color = Color("d8b36b")
	crest_style.set_border_width_all(3)
	crest_style.set_corner_radius_all(22)
	crest.add_theme_stylebox_override("panel", crest_style)
	menu.add_child(crest)
	var crown = Label.new()
	crown.text = "♛"
	crown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crown.add_theme_font_size_override("font_size", 62)
	crown.add_theme_color_override("font_color", Color("f0cd83"))
	crest.add_child(crown)
	var title = Label.new()
	title.text = "KING  DEFENSE"
	title.position = Vector2(w * 0.06, h * 0.265)
	title.size = Vector2(w * 0.88, 90)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("fff0d2"))
	title.add_theme_color_override("font_outline_color", Color("101a27"))
	title.add_theme_constant_override("outline_size", 8)
	menu.add_child(title)
	var subtitle = Label.new()
	subtitle.text = "THE CROWN IS YOURS. THE KINGDOM IS YOURS TO DEFEND."
	subtitle.position = Vector2(w * 0.07, h * 0.335)
	subtitle.size = Vector2(w * 0.86, 42)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color("d2c5ad"))
	menu.add_child(subtitle)
	# Main navigation lives in a framed parchment-and-iron panel.
	var panel = Panel.new()
	panel.position = Vector2(w * 0.09, h * 0.405)
	panel.size = Vector2(w * 0.82, h * 0.405)
	var panel_style = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.075, 0.105, 0.96)
	panel_style.border_color = Color("9f7945")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(20)
	panel.add_theme_stylebox_override("panel", panel_style)
	menu.add_child(panel)
	var section = Label.new()
	section.text = "CHOOSE YOUR DESTINY"
	section.position = Vector2(12, 20)
	section.size = Vector2(panel.size.x - 24, 38)
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section.add_theme_font_size_override("font_size", 20)
	section.add_theme_color_override("font_color", Color("e6c98f"))
	panel.add_child(section)
	var rule = ColorRect.new()
	rule.position = Vector2(32, 68)
	rule.size = Vector2(panel.size.x - 64, 2)
	rule.color = Color("87663d")
	panel.add_child(rule)
	var story_button = Button.new()
	story_button.text = "⚔   STORY CAMPAIGN   ⚔\nFollow the king's journey through the fallen realm"
	story_button.position = Vector2(24, 94)
	story_button.size = Vector2(panel.size.x - 48, 104)
	story_button.add_theme_font_size_override("font_size", 21)
	story_button.add_theme_stylebox_override("normal", style(Color("344b42"), 16))
	story_button.add_theme_stylebox_override("hover", style(Color("456653"), 16))
	story_button.add_theme_stylebox_override("pressed", style(Color("263d34"), 16))
	story_button.pressed.connect(func():
		play_sfx(740.0, 0.07)
		show_story_select()
	)
	panel.add_child(story_button)
	var endless_button = Button.new()
	endless_button.text = "♜   ENDLESS SIEGE   ♜\nHow long can your defenses withstand the horde?"
	endless_button.position = Vector2(24, 218)
	endless_button.size = Vector2(panel.size.x - 48, 104)
	endless_button.add_theme_font_size_override("font_size", 21)
	endless_button.add_theme_stylebox_override("normal", style(Color("4a3d30"), 16))
	endless_button.add_theme_stylebox_override("hover", style(Color("69513a"), 16))
	endless_button.add_theme_stylebox_override("pressed", style(Color("382e25"), 16))
	endless_button.pressed.connect(func():
		play_sfx(740.0, 0.07)
		start(true, 0)
	)
	panel.add_child(endless_button)
	var note = Label.new()
	note.text = "BUILD YOUR DEFENSES  •  UPGRADE YOUR ARSENAL  •  SURVIVE THE SIEGE"
	note.position = Vector2(18, 344)
	note.size = Vector2(panel.size.x - 36, 42)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color("aeb8c1"))
	panel.add_child(note)
	var footer = Label.new()
	footer.text = "A RUSH STUDIO GAME  •  EST. IN THE KINGDOM"
	footer.position = Vector2(w * 0.08, h * 0.85)
	footer.size = Vector2(w * 0.84, 42)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 13)
	footer.add_theme_color_override("font_color", Color("d2bd94"))
	menu.add_child(footer)
	var bottom_line = ColorRect.new()
	bottom_line.position = Vector2(w * 0.18, h * 0.90)
	bottom_line.size = Vector2(w * 0.64, 2)
	bottom_line.color = Color("9f7945")
	menu.add_child(bottom_line)
	set_combat_music(false)

func show_story_select():
	if menu and is_instance_valid(menu):
		menu.queue_free()
	show_menu("SELECT A CHAPTER", [
		["CHAPTER 1  ·  THE LAST CAMP", show_storyboard.bind(0)],
		["CHAPTER 2  ·  HOLD THE WALLS", show_storyboard.bind(1)],
		["CHAPTER 3  ·  THE GIANT WARLORD", show_storyboard.bind(2)],
		["BACK", show_main_menu]
	])

func show_storyboard(number):
	set_hud_visible(false)
	if menu and is_instance_valid(menu):
		menu.queue_free()
	var panel = Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(panel)
	menu = panel
	var shade = ColorRect.new()
	shade.color = Color("10151f")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(shade)
	var heading = Label.new()
	heading.text = "KING DEFENSE  /  MANGA CHRONICLE"
	heading.position = Vector2(35, 70)
	heading.size = Vector2(650, 55)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 25)
	heading.add_theme_color_override("font_color", Color("e8bd63"))
	panel.add_child(heading)
	var chapter_title = Label.new()
	chapter_title.text = STORY_PANELS[number][0]
	chapter_title.position = Vector2(35, 140)
	chapter_title.size = Vector2(650, 70)
	chapter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chapter_title.add_theme_font_size_override("font_size", 38)
	chapter_title.add_theme_color_override("font_color", Color("fff3dc"))
	panel.add_child(chapter_title)
	var captions = [STORY_PANELS[number][1], STORY_PANELS[number][2]]
	var panel_titles = ["THE KINGDOM IN DANGER", "A NEW OATH"]
	for i in range(2):
		var frame = Panel.new()
		frame.position = Vector2(48, 255 + i * 265)
		frame.size = Vector2(624, 220)
		frame.add_theme_stylebox_override("panel", style(Color("e8dfca"), 12))
		panel.add_child(frame)
		var art = ColorRect.new()
		art.position = Vector2(14, 14)
		art.size = Vector2(596, 112)
		art.color = Color("263449") if i == 0 else Color("3c4d3e")
		frame.add_child(art)
		var art_text = Label.new()
		art_text.text = "⚔   RAIDERS APPROACH   ⚔" if i == 0 else "♛   THE KING RAISES HIS BOW   ♛"
		art_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		art_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		art_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		art_text.add_theme_font_size_override("font_size", 25)
		art_text.add_theme_color_override("font_color", Color("fff2d4"))
		art.add_child(art_text)
		var caption = Label.new()
		caption.text = panel_titles[i] + "\n" + captions[i]
		caption.position = Vector2(22, 135)
		caption.size = Vector2(580, 75)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.add_theme_font_size_override("font_size", 19)
		caption.add_theme_color_override("font_color", Color("202a39"))
		frame.add_child(caption)
	var begin = Button.new()
	begin.text = "BEGIN CHAPTER"
	begin.position = Vector2(80, 830)
	begin.size = Vector2(560, 100)
	begin.add_theme_font_size_override("font_size", 32)
	begin.add_theme_stylebox_override("normal", style(Color("286bd1"), 24))
	begin.pressed.connect(func():
		panel.queue_free()
		start(false, number)
	)
	panel.add_child(begin)
	var back = Button.new()
	back.text = "BACK TO CHAPTERS"
	back.position = Vector2(80, 950)
	back.size = Vector2(560, 70)
	back.add_theme_font_size_override("font_size", 23)
	back.add_theme_stylebox_override("normal", style(Color("414c5e"), 20))
	back.pressed.connect(show_story_select)
	panel.add_child(back)

func start(is_endless, number):
	endless = is_endless
	chapter = number
	if menu and is_instance_valid(menu):
		menu.queue_free()
	new_world()
	playing = true
	set_hud_visible(true)
	set_combat_music(true)

func main_menu():
	if menu and is_instance_valid(menu):
		menu.queue_free()
	show_main_menu()

func next_chapter():
	chapter += 1
	menu.queue_free()
	playing = true
	kills = 0
	next_boss = STORY[chapter][1]
	hp = 100.0

func _unhandled_input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		touch = event.position if event.pressed and playing else null
		drag = Vector2.ZERO
	elif event is InputEventMouseMotion and touch != null:
		drag = ((event.position - touch) / 80.0).limit_length(1.0)

func spawn(boss):
	var at = Vector3(randf_range(-12, 12), 0, -21 if randf() < 0.6 else 21)
	var power = 1.0 + (clock / 120.0 if endless else chapter * 0.4)
	for i in (1 if boss else 3):
		var size = 3.2 if boss else 0.9
		var c = character(RED, size, at + Vector3(i * 1.2, 0, 0))
		var life = (STORY[chapter][2] if not endless else 40.0 * power) if boss else 2.0 * power
		foes.append({"c": c, "hp": life, "size": size, "speed": 1.4 if boss else 2.3, "boss": boss})
		pop(c.node)

func shoot(from, power):
	var best = null
	var reach = 10.0
	for f in foes:
		var d = from.distance_to(f.c.node.position)
		if d < reach:
			best = f
			reach = d
	if best == null:
		return false
	play_sfx(390.0 if weapon == 0 else 470.0, 0.045)
	var n = box(world, Vector3(0.1, 0.1, 0.9), Color("f4ead1") if weapon < 2 else Color("ffd34e"), from + Vector3(0, 1.2, 0))
	arrows.append({"n": n, "target": best, "power": power})
	return true

func hit(f, power):
	if f.hp <= 0:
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
		for i in (20 if f.boss else 1):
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
				show_menu("Chapter clear!", [["Next Chapter", next_chapter]])
			else:
				show_menu("Your kingdom is safe!", [["Main Menu", main_menu]])

func buy(p):
	p.paid = 0
	play_sfx(560.0, 0.10)
	if p.kind == "ARCHER":
		var a = character(BLUE, 0.9, p.at)
		archers.append(a)
		pop(a.node)
		p.cost += 3
	elif p.kind == "ARCHER UP":
		archer_level = min(archer_level + 1, 5)
		p.cost += 25
		play_sfx(780.0 + archer_level * 45.0, 0.14)
	elif p.kind == "TOWER":
		var i = towers.size()
		var side = -1 if i % 4 < 2 else 1
		var t = model("building_tower_A_blue.gltf", world, 2.2, Vector3(-8.8 if i % 2 == 0 else 8.8, 0, side * (6 + (i / 4) * 3)))
		var guard = character(BLUE, 0.8, Vector3.ZERO)
		guard.node.reparent(t, false)
		var parts = []
		bounds(t, Transform3D.IDENTITY, parts)
		var top = 0.0
		for part_box in parts:
			top = max(top, part_box.end.y)
		guard.node.position = Vector3(0, top - 0.2, 0)
		towers.append(t)
		pop(t)
		p.cost += 10
	elif p.kind == "WEAPON":
		weapon += 1
		p.cost += 25
		refresh_bow()
		play_sfx(880.0, 0.16)
		pop(king.node)
	elif p.kind == "WALL":
		build_wall(min(tier, 3))
		tier = min(tier + 1, 4)
		p.cost = 40 if tier >= 4 else WALLS[tier][2]
	else:
		var h = model("building_home_A_blue.gltf", world, 2.6, Vector3(-5.0 if houses % 2 == 0 else 5.0, 0, -3.8 + (houses / 2) * 2.0))
		pop(h)
		houses += 1
		p.cost += 15

func build_wall(level):
	for post in posts:
		post.queue_free()
	posts = []
	fence = float(WALLS[level][1])
	var spots = []
	for x in [-6, -4, -2, 2, 4, 6]:
		for z in [-6, 6]:
			spots.append([Vector3(x, 0, z), 0.0, 2.0])
	for z in [-4.75, -2.25, 2.25, 4.75]:
		for x in [-7, 7]:
			spots.append([Vector3(x, 0, z), PI / 2, 2.5])
	var color = WALLS[level][3]
	for spot in spots:
		var piece = model("fence_wood_straight.gltf" if level == 0 else "wall_straight.gltf", world, spot[2], spot[0])
		piece.rotation.y = spot[1]
		if level >= 2:
			for mesh in piece.find_children("*", "MeshInstance3D", true, false):
				var m = StandardMaterial3D.new()
				m.albedo_color = color
				if level == 3:
					m.metallic = 0.4
					m.roughness = 0.1
					m.emission_enabled = true
					m.emission = Color("126c80")
				mesh.material_override = m
		posts.append(piece)
		pop(piece)

func _process(delta):
	var spot = touch if touch != null else Vector2(360, 1100)
	knob.position = spot + drag * 80 - knob.size / 2
	knob.get_meta("base").position = spot - Vector2(90, 90)
	cam.position = king.node.position + Vector3(0, 20, 14)
	if not playing:
		animate(king, Vector3.ZERO, delta)
		return
	clock += delta
	var move = Vector3(drag.x, 0, drag.y)
	var keys = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if keys != Vector2.ZERO:
		move = Vector3(keys.x, 0, keys.y)
	var me = king.node.position + move * 7 * delta
	me.x = clamp(me.x, -13.0, 13.0)
	me.z = clamp(me.z, -20.0, 20.0)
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
			shoot(t.position + Vector3(0, 3.0, 0), 2 + weapon)

	spawn_wait -= delta
	if spawn_wait <= 0:
		spawn_wait = max(1.5, 4.5 - clock * 0.02)
		spawn(false)
	var goal = next_boss if endless else STORY[chapter][1]
	if kills >= goal and next_boss > 0:
		next_boss = next_boss + 40 if endless else 0
		spawn(true)

	for f in foes:
		var at = f.c.node.position
		var step = at.move_toward(me, f.speed * delta)
		if fence > 0 and abs(step.x) < 7.4 and abs(step.z) < 6.4 and not (abs(at.x) < 7.4 and abs(at.z) < 6.4):
			fence -= f.size * 4 * delta
			animate(f.c, Vector3.ZERO, delta)
			if randf() < delta * 2:
				swing_arm(f.c)
		elif at.distance_to(me) > f.size * 0.7 + 0.4:
			f.c.node.position = step
			animate(f.c, me - at, delta)
		else:
			hp -= f.size * 4 * delta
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
	income += delta * houses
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
		if me.distance_to(p.at) < 1.4 and gold > 0 and pay_wait <= 0 and not (p.kind == "WEAPON" and weapon >= 3) and not (p.kind == "ARCHER UP" and archer_level >= 5):
			pay_wait = 0.08
			gold -= 1
			p.paid += 1
			if p.paid >= p.cost:
				buy(p)
			update_pad(p)
			if p.kind == "WEAPON" and weapon >= 3:
				p.label.text = "WEAPON\nMAX"
			if p.kind == "ARCHER UP" and archer_level >= 5:
				p.label.text = "ARCHER UP\nMAX"

	health.value = hp
	health_label.text = "KINGDOM HEALTH  %d%%" % int(clamp(hp, 0, 100))
	title_text.text = "ENDLESS MODE" if endless else STORY[chapter][0]
	gold_text.text = "Gold %d" % gold
	goal_text.text = "Kills %d" % kills if endless else "Raiders %d/%d" % [min(kills, goal), goal]
	if hp <= 0 and playing:
		play_sfx(150.0, 0.35)
		show_menu("THE KING HAS FALLEN\nKills: %d" % kills, [["Try Again", start.bind(endless, chapter)], ["Main Menu", main_menu]])
