extends RefCounted
# Boss abilities. Every attack shows a red warning on the ground first, so it can be dodged.

const KITS = {
	"berserker": {"name": "The Raider Chief", "skills": ["charge", "summon", "slam"]},
	"bone_king": {"name": "The Skeleton King", "skills": ["summon", "slam", "meteors"]},
	"mage": {"name": "The Archmage", "skills": ["volley", "meteors", "blink"]},
	"knight": {"name": "The Fallen Champion", "skills": ["shield", "charge", "slam"]},
	"story_0": {"name": "Raider Captain", "skills": ["slam"]},
	"story_1": {"name": "Siege Breaker", "skills": ["charge", "slam"]},
	"story_2": {"name": "The Giant Warlord", "skills": ["charge", "summon", "slam"]},
}
const COOLDOWN = 4.2
const ENRAGED_COOLDOWN = 2.7
const ENRAGE_AT = 0.4

# Returns true while an ability is running, so the boss does not also walk or swing.
static func act(m, f, me, delta):
	var at = f.c.node.position
	if f.dash > 0:
		dash(m, f, me, delta)
		return true
	if f.windup > 0:
		f.windup -= delta
		m.animate(f.c, Vector3.ZERO, delta)
		if f.windup <= 0 and f.next == "charge":
			f.dash = 0.85
			f.struck = false
		return true
	f.shield = max(0.0, f.shield - delta)
	if f.bubble:
		f.bubble.visible = f.shield > 0
	if not f.enraged and f.hp < f.max_hp * ENRAGE_AT:
		f.enraged = true
		f.speed *= 1.25
		m.float_text("Enraged!", at + Vector3(0, f.size * 2.6, 0), Color("ff8a70"))
		m.play_sfx(130.0, 0.4)
	f.skill_wait -= delta
	if f.skill_wait > 0 or at.distance_to(me) > 17:
		return false
	f.skill_wait = ENRAGED_COOLDOWN if f.enraged else COOLDOWN
	var skill = f.skills[f.turn % f.skills.size()]
	f.turn += 1
	# A slam from far away would hit nothing, so close the distance instead.
	if skill == "slam" and at.distance_to(me) > 5.5 + f.size:
		f.skill_wait = 0.6
		return false
	use(m, f, me, skill)
	return true

static func use(m, f, me, skill):
	var at = f.c.node.position
	f.next = skill
	f.windup = 0.5
	m.swing_arm(f.c)
	m.play_sfx(240.0, 0.15)
	match skill:
		"charge":
			f.windup = 0.95
			f.way = Vector3(me.x - at.x, 0, me.z - at.z).normalized()
			f.c.node.rotation.y = atan2(f.way.x, f.way.z)
			m.warn_strip(f, at, f.way, 14.0, f.size * 0.8)
		"slam":
			f.windup = 1.05
			m.warn_circle(f, at, 2.6 + f.size, 1.0, f.skill_damage * 1.3)
		"meteors":
			for i in (7 if f.enraged else 5):
				var spot = me if i == 0 else me + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
				m.warn_circle(f, spot, 1.9, 1.15 + i * 0.22, f.skill_damage, f.bolt if f.bolt else Color("ff7a3c"))
		"volley":
			var count = 11 if f.enraged else 7
			for i in count:
				var turn = (i - (count - 1) / 2.0) * 0.2
				m.fire_bolt(f, at + (me - at).rotated(Vector3.UP, turn), f.skill_damage * 0.7)
		"summon":
			m.boss_summon(at, 5 if f.enraged else 3)
		"blink":
			m.burst(at + Vector3(0, 1, 0), Color("c05cff"), 14)
			for i in 10:
				var a = randf() * TAU
				var spot = me + Vector3(sin(a), 0, cos(a)) * 7.0
				if not (m.fence > 0 and m.in_camp(spot)):
					f.c.node.position = m.around_solids(spot, 0.8)
					break
			m.burst(f.c.node.position + Vector3(0, 1, 0), Color("c05cff"), 14)
			f.skill_wait = 1.0
		"shield":
			f.shield = 3.2
			if not f.bubble:
				f.bubble = m.ball(f.c.node, 1.35, Color("8fd0ff"), Vector3(0, 1.1, 0))
				f.bubble.material_override = m.see_through(Color(0.55, 0.8, 1.0, 0.35))
			f.bubble.visible = true

static func dash(m, f, me, delta):
	f.dash -= delta
	var at = f.c.node.position
	var step = at + f.way * 16.0 * delta
	m.animate(f.c, f.way, delta)
	if m.fence > 0 and m.in_camp(step) and not m.in_camp(at):
		m.fence -= f.skill_damage * 10
		f.dash = 0.0
		m.burst(at + Vector3(0, 1, 0), Color("d9d2b8"), 12)
		m.play_sfx(110.0, 0.25)
		return
	f.c.node.position = m.around_solids(step, 0.3)
	if not f.struck and step.distance_to(me) < f.size * 0.6 + 0.6:
		f.struck = true
		m.hurt_king(f.skill_damage * 1.4)
