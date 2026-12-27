extends RefCounted
# Shared look for every screen: Kenney "UI Pack - Adventure" art + Grenze fonts.
# Sizes are in the 720x1280 base canvas. Keep text at 26 or larger so it stays readable on phones.

const CREAM = Color("fff0d2")
const INK = Color("4a2c17")
const INK_SOFT = Color("70492a")
const COIN = Color("ffc93c")
const COIN_EDGE = Color("b9791c")
const CLOTH = Color("b5483f")
const ART = "res://assets/ui/"

static var cached_theme
static var cached_title_font

static func font(file, weight):
	var f = FontVariation.new()
	f.base_font = load(ART + file)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

static func title_font():
	if not cached_title_font:
		cached_title_font = font("GrenzeGotisch.ttf", 700)
	return cached_title_font

static func theme():
	if not cached_theme:
		cached_theme = Theme.new()
		cached_theme.default_font = font("Grenze.ttf", 600)
		cached_theme.default_font_size = 30
	return cached_theme

# Nine-slice box. side/top are the corner sizes that must not stretch.
static func skin(file, side, top, pad, tint = Color.WHITE):
	var s = StyleBoxTexture.new()
	s.texture = load(ART + file + ".png")
	s.texture_margin_left = side
	s.texture_margin_right = side
	s.texture_margin_top = top
	s.texture_margin_bottom = top
	s.set_content_margin_all(pad)
	s.modulate_color = tint
	return s

static func parchment(pad = 44):
	return skin("panel_brown_corners_a", 60, 60, pad)

static func wood(pad = 24):
	return skin("panel_brown_dark", 24, 24, pad, Color(0.72, 0.68, 0.66))

static func panel(box):
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", box)
	return p

static func label(content, size = 30, color = INK, align = HORIZONTAL_ALIGNMENT_CENTER, wrap = true):
	var l = Label.new()
	l.text = content
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func column(gap):
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

static func button(content, primary, action, detail = ""):
	var b = Button.new()
	b.custom_minimum_size.y = 128 if detail else 96
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var file = "button_red" if primary else "button_brown"
	var tint = Color(0.84, 0.80, 0.80) if primary else Color.WHITE
	b.add_theme_stylebox_override("normal", skin(file, 34, 16, 14, tint))
	b.add_theme_stylebox_override("hover", skin(file, 34, 16, 14, tint * Color(0.92, 0.90, 0.86)))
	b.add_theme_stylebox_override("pressed", skin(file, 34, 16, 14, tint * Color(0.80, 0.76, 0.72)))
	var focus = StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(5)
	focus.set_corner_radius_all(12)
	focus.set_expand_margin_all(6)
	focus.border_color = CLOTH if not primary else INK
	b.add_theme_stylebox_override("focus", focus)
	b.pressed.connect(action)
	var ink = CREAM if primary else INK
	var lines = column(-2)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(lines)
	lines.add_child(label(content, 40, ink, HORIZONTAL_ALIGNMENT_CENTER, false))
	if detail:
		lines.add_child(label(detail, 27, ink, HORIZONTAL_ALIGNMENT_CENTER, false))
	return b

# Cloth banner that hangs over the top edge of the panel below it.
static func banner(content):
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(560, 140)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index = 1
	var cloth = TextureRect.new()
	cloth.texture = load(ART + "banner_classic_curtain.png")
	cloth.modulate = Color(0.86, 0.82, 0.82)
	cloth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cloth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(cloth)
	var l = label(content, 50, CREAM, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.add_theme_font_override("font", title_font())
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_top = 14
	l.offset_bottom = -14
	holder.add_child(l)
	return holder

static func picture(file, size):
	var t = TextureRect.new()
	t.texture = load(ART + file + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(size, size)
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

# Icons are drawn, not typed: symbols such as the chess queen are missing from some phone fonts.
static func icon(size, painter):
	var c = Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter.bind(c))
	return c

static func paint_coin(c):
	var r = c.size.x * 0.5
	c.draw_circle(c.size * 0.5, r, COIN_EDGE, true, -1.0, true)
	c.draw_circle(c.size * 0.5, r * 0.76, COIN, true, -1.0, true)

static func paint_pause(c):
	var s = c.size
	c.draw_rect(Rect2(s.x * 0.18, s.y * 0.1, s.x * 0.22, s.y * 0.8), INK)
	c.draw_rect(Rect2(s.x * 0.60, s.y * 0.1, s.x * 0.22, s.y * 0.8), INK)

static func paint_crown(c):
	var s = c.size
	var points = PackedVector2Array()
	for p in [[0.12, 0.70], [0.04, 0.26], [0.29, 0.47], [0.5, 0.12], [0.71, 0.47], [0.96, 0.26], [0.88, 0.70]]:
		points.append(Vector2(p[0], p[1]) * s)
	c.draw_colored_polygon(points, CLOTH)
	c.draw_rect(Rect2(s.x * 0.12, s.y * 0.75, s.x * 0.76, s.y * 0.13), CLOTH)
	for p in [[0.04, 0.24], [0.5, 0.10], [0.96, 0.24]]:
		c.draw_circle(Vector2(p[0], p[1]) * s, s.x * 0.055, CLOTH, true, -1.0, true)
