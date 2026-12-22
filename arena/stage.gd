extends RefCounted

## The renderer is read-only. It never advances combat timers or rolls RNG.
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const BossArt = preload("res://bossart/boss_art.gd")
const Spar = preload("res://arena/spar_view.gd")
const Catalog = preload("res://combat/catalog.gd")
const DISPLAY = preload("res://fonts/Cinzel.ttf")
const GROUND := Patterns.GROUND
const WIDTH := Patterns.WIDTH
const STAGE := Vector2(640, 360)
const DARK := Color("#09151d")
const GOLD := Color("#f0c77e")
const PAPER := Color("#fff0cf")
const MINT := Color("#8fe3c0")
const RUST := Color("#e15041")
const TELL := Color("#ff8958")
const LIGHT := Color("#ffe6a3")
const PRESS := Color("#67d1cb")
const HUMANS := ["marcus", "steel", "grimm", "wanderer"]

var _art := BossArt.new()
var _body: Font = ThemeDB.fallback_font
var _font_scale := 1.0
var _scale := 2.0
var _base := Vector2.ZERO
var _id := ""
var _camera := 0.0
var _accent := GOLD
var _reduced := false
var _keys: Dictionary = {}
var _zoom := 1.0
var _world_offset := Vector2.ZERO

func draw(c: CanvasItem, s: State, size: Vector2, actors: RefCounted,
		reduced: bool, scale: float, bindings: Dictionary) -> void:
	var a := s.arena
	if a.is_empty():
		return
	_font_scale = scale
	_keys = bindings
	_id = a.id
	_accent = Color(Patterns.FOES[_id][5])
	_reduced = reduced
	_camera = roundf(a.camera)
	_scale = minf(size.x / STAGE.x, size.y / STAGE.y)
	_base = ((size - STAGE * _scale) * 0.5).floor()
	c.draw_rect(Rect2(Vector2.ZERO, size), DARK)
	var hud_origin := _base
	var hud_scale := _scale
	_zoom = 1.0
	_world_offset = Vector2.ZERO
	if _id in ["marcus","slime"]:
		_zoom = clampf(640.0/(absf(float(a.x)-float(a.bx))+140.0),1.0,1.72 if _id=="marcus" else 1.42)
		var half_width := 320.0/_zoom
		var center := clampf((float(a.x)+float(a.bx))*0.5-_camera,half_width,640-half_width)
		_world_offset = Vector2(320-center*_zoom,GROUND*(1.0-_zoom))
		_base += _world_offset*_scale
		_scale *= _zoom
	c.draw_set_transform(_base, 0, Vector2.ONE * _scale)
	_art.draw_stage(c, _id, GROUND, _camera, a.time, reduced, int(a.phase))
	_environment(c, a)
	_hazards(c, a)
	_boss(c, actors, a)
	_player(c, actors, s)
	_marks(c, a)
	_sparks(c, a)
	_base = hud_origin
	_scale = hud_scale
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	# Keep bleed from the parallax scroll and trails off the letterbox.
	if _base.x > 0.0:
		c.draw_rect(Rect2(0, 0, _base.x, size.y), DARK)
		c.draw_rect(Rect2(size.x - _base.x, 0, _base.x, size.y), DARK)
	if _zoom > 1 and _base.y > 0:
		c.draw_rect(Rect2(0,0,size.x,_base.y),DARK)
		c.draw_rect(Rect2(0,size.y-_base.y,size.x,_base.y),DARK)
	_feedback(c, a)
	_hud(c, s)

func _environment(c: CanvasItem, a: Dictionary) -> void:
	var ext := Patterns.bounds(a)
	for edge: float in [ext.x, ext.y]:
		var x := roundf(edge - _camera)
		if x < 0.0 or x > 640.0:
			continue
		var left := x < 320.0
		var d := -1.0 if left else 1.0
		var width := x if left else 640.0 - x
		c.draw_rect(Rect2(0.0 if left else x, 0, width, 305), Color(DARK, 0.51))
		for j: int in 8:
			var y := GROUND - j * 11
			c.draw_rect(Rect2(x, y, 1, 7), Color(_accent, 0.86 - j * 0.085))
			if j < 4:
				c.draw_line(Vector2(x, y), Vector2(x + 7.0 * d, y - 7.0), Color(_accent, 0.5))
		_diamond(c, Vector2(x, GROUND), 4, _accent)
	for ledge: Rect2 in Patterns.ledges(a):
		var p := (ledge.position - Vector2(_camera, 0)).round()
		var w := ledge.size.x
		c.draw_rect(Rect2(p + Vector2(-2, 0), Vector2(w+4, 8)), Color(DARK, 0.89))
		c.draw_rect(Rect2(p + Vector2(3, 6), Vector2(w-6, 5)), DARK)
		c.draw_rect(Rect2(p, Vector2(w, 2)), _accent)
		c.draw_rect(Rect2(p + Vector2(0, 2), Vector2(w, 3)), _accent.darkened(0.53))
		for j: int in range(4, int(w) - 3, 8):
			var x := p.x + j
			var height := float(3 + j % 6)
			match _id:
				"harvest":
					c.draw_line(Vector2(x, p.y + 1), Vector2(x - 3, p.y + 5 + height), GOLD)
					c.draw_line(Vector2(x+3, p.y + 4), Vector2(x+2, p.y + 9), Color("#c38652"))
				"blight":
					c.draw_rect(Rect2(x, p.y + 4, 3, height), Color("#7c629c"))
					c.draw_rect(Rect2(x + 1, p.y + 1, 2, 1), PAPER)
				"wyrm", "kraken", "stone":
					c.draw_rect(Rect2(x, p.y + 2, 1, 8), Color("#140e25"))
					c.draw_rect(Rect2(x + 1, p.y + 5, 5, 3), _accent.darkened(0.69))
				_:
					_diamond(c, Vector2(x, p.y + 10), height / 2.0, _accent.darkened(0.36))
		for x: float in [p.x+2.0, p.x + w - 2.0]:
			_diamond(c, Vector2(x, p.y + 3), 3, PAPER)

func _hazards(c: CanvasItem, a: Dictionary) -> void:
	if a.state not in ["tell", "strike"]:
		return
	var t := clampf(1.0 - float(a.until) / float(a.span), 0.0, 1.0)
	var kind: String = Patterns.MOVES[a.move][1]
	var active: bool = a.state == "strike"
	if a.pocket > 0.0:
		var inside := Rect2(roundf(a.pocket - _camera) - 52.0, GROUND - 136, 104, 136)
		c.draw_rect(inside, Color(GOLD, 0.15))
		c.draw_line(inside.position, inside.position + Vector2(inside.size.x, 0), GOLD)
		_diamond(c, Vector2(inside.get_center().x, GROUND - 50.0), 5.0, LIGHT)
	for raw: Rect2 in a.zones:
		var box := Rect2((raw.position - Vector2(_camera, 0)).round(), raw.size.round())
		if box.end.x < 0 or box.position.x > 640:
			continue
		var ink := LIGHT if active else TELL
		var fill := Color(RUST, 0.28 if active else 0.10 + t * 0.10)
		c.draw_rect(box, fill)
		c.draw_rect(box, ink, false, 1)
		var baseline := box.end.y - 2.0
		var edge := roundf(box.position.x)
		var top := box.position.y
		# Slashed and outlined threats remain identifiable without color.
		for x: int in range(int(edge) + 3, int(box.end.x) - 4, 9):
			c.draw_line(Vector2(x, baseline), Vector2(x + 4, baseline - 5), ink, 1.0)
		if not active:
			var y := lerpf(top, baseline, t)
			c.draw_rect(Rect2(edge, roundf(y), box.size.x, 2), Color(LIGHT, 0.95))
			if box.size.x <= 210.0:
				var center := box.get_center().x
				c.draw_polyline(PackedVector2Array([Vector2(center - 5, top - 8), Vector2(center, top - 3),Vector2(center + 5, top - 8)]), LIGHT, 2.0)
				if kind in ["rain", "drop"]:
					var from := Vector2(a.bx - _camera, GROUND - 60.0)
					var into := Vector2(center, GROUND - 3)
					var seed_p := from.lerp(into, t) - Vector2(0, 112.0 * sin(t * PI))
					_diamond(c, seed_p.round(), 5 if kind == "rain" else 11, DARK)
					_diamond(c, seed_p.round(), 4 if kind == "rain" else 9, _accent)
			continue
		var strength := 1.0 if _reduced else 0.35 + 0.65 * sin(t * PI)
		if kind in ["high", "low", "dash", "mirror", "blow"]:
			var cy := roundf(box.get_center().y) if kind != "high" else box.end.y - 6
			c.draw_rect(Rect2(edge, cy-5, box.size.x, 10), Color(_accent, strength * 0.6))
			c.draw_rect(Rect2(edge, cy-1, box.size.x, 3), PAPER)
		elif kind in ["flood", "bank", "cry", "pocket"]:
			for j: int in range(1, int(box.size.x) - 3, 6):
				var high := roundf(sin(float(j) * 0.3 + t * 7.0) * 4.0)
				c.draw_rect(Rect2(edge + j, top + high, 6, 3), _accent)
				c.draw_rect(Rect2(edge + j, top + high + 4, 4, baseline - top - high - 4), Color(_accent, 0.15))
		else:
			for j: int in range(4, int(box.size.x) - 4, 10):
				var height := minf(box.size.y, 23.0 + j % 24) * strength
				var x := edge + j
				c.draw_colored_polygon(PackedVector2Array([Vector2(x-5, baseline), Vector2(x+2, baseline-height),Vector2(x+5, baseline)]), _accent)
				c.draw_line(Vector2(x+2, baseline-height), Vector2(x+3, baseline-6), LIGHT)
			c.draw_rect(Rect2(box.get_center().x - 2, top, 4, box.size.y), Color(PAPER, strength))

func _boss(c: CanvasItem, actors: RefCounted, a: Dictionary) -> void:
	var feet := Vector2(roundf(a.bx - _camera), roundf(GROUND - float(a.lift)))
	var pose: String = a.state
	var phase := clampf(1.0 - float(a.until) / float(a.span), 0.0, 1.0)
	var alpha := 1.0
	if a.hit > 0.21 and pose not in ["tell", "strike", "shift", "death"]:
		pose = "hurt"
		phase = 1.0 - (float(a.hit) - 0.21) / 0.13
	if pose == "tell" and Patterns.MOVES[a.move][1] in ["erupt", "warp"]:
		alpha = 0.23 + 0.77 * absf(1.0 - 2.0 * phase)
		c.draw_rect(Rect2(feet.x - 22, GROUND - 2, 44, 3), _accent)
	var copies: Array[Vector2] = []
	if Patterns.reflected(a) or (pose in ["tell", "strike"] and a.move in ["echo", "erasure"]):
		copies.append(Vector2(WIDTH - float(a.bx) - _camera, GROUND))
	if pose in ["tell", "strike"]:
		if a.move in ["split", "effigies"]:
			for zone: Rect2 in a.zones:
				if absf(zone.get_center().x - a.bx) > 28.0:
					copies.append(Vector2(zone.get_center().x - _camera, GROUND))
	if _id == "marcus":
		var clip := Spar.boss_clip(a)
		feet.y -= 3
		feet.x += _spar_spacing(a)
		Spar.fighter(c,feet,int(a.face_boss),clip,Spar.boss_phase(a,clip),"sword",false,_base,_scale,not _reduced and a.hit > 0.27)
	elif _id in HUMANS:
		var state: String = {"shift":"guard", "tell":"guard", "strike":"attack", "hurt":"hurt", "death":"death"}.get(pose, "walk" if a.boss_step else "idle")
		if state in ["walk", "idle"]:
			phase = fposmod(float(a.time) * (2.8 if state == "walk" else 0.7), 1.0)
		for pos: Vector2 in copies:
			actors.draw_actor(c, pos.round(), _id, Vector2(-int(a.face_boss), 0), state, phase, "", Color(_accent, 0.5))
		actors.draw_actor(c, feet, _id, Vector2(int(a.face_boss), 0), state, phase, "", Color(1,1,1,alpha))
	else:
		for pos: Vector2 in copies:
			_art.draw_boss(c, _id, pos.round(), -int(a.face_boss), pose, phase, a.time, _reduced, 0.39)
		_art.draw_boss(c, _id, feet, a.face_boss, pose, phase, a.time, _reduced, alpha)
	if pose == "rest" or a.expose > 0.0:
		_diamond(c, feet - Vector2(0, float(Patterns.FOES[_id][4]) + 9.0), 4, LIGHT)
	if a.venom > 0.0 or a.snared > 0.0:
		for i: int in 8:
			var px := feet + Vector2(i * 6 - 21, -3 - i % 4 * 3)
			c.draw_line(px, px + Vector2(2,-6), MINT, 2.0)

func _spar_spacing(a: Dictionary) -> float:
	return -int(a.face_boss)*maxf(0,9.0-absf(float(a.x)-float(a.bx))*0.35)

func _player(c: CanvasItem, actors: RefCounted, s: State) -> void:
	var a := s.arena
	var feet := Vector2(roundf(a.x - _camera), roundf(a.y))
	var pose := "idle"
	var phase := fposmod(float(a.time) * 0.56, 1.0)
	var tint := Color.WHITE
	if a.dash > 0.0:
		pose = "dodge"
		phase = 1.0 - float(a.dash) / 0.235
		if not _reduced and _id != "marcus" and s.weapon != "sword":
			for i: int in [2,1]:
				actors.draw_actor(c, feet - Vector2(i * 11 * a.dash_dir, 0), "hero", Vector2(a.facing, 0), pose, phase, s.weapon, Color(PRESS, 0.45 / i))
	elif a.hurt > 0.0:
		pose = "hurt"
		phase = 1.0 - float(a.hurt) / 0.22
		if not _reduced:
			tint = Color("#ffac9a")
	elif a.guard or a.duck:
		pose = "guard"
		phase = 0.9
	elif a.action != "":
		pose = a.action
		# Every weapon sprite reaches its point of contact at phase 0.5.
		if not a.struck:
			phase = 0.5 * clampf(float(a.t_action) / maxf(a.windup,0.001), 0.0, 1.0)
		else:
			phase = 0.5 + 0.5 * clampf((a.t_action-a.windup) / maxf(0.001,a.duration-a.windup), 0.0, 1.0)
	elif not a.grounded:
		pose = "jump"
		phase = clampf((float(a.vy) + 425.0) / 850.0, 0.0, 1.0)
	elif a.moving:
		pose = "walk"
		phase = a.stride
	if not a.grounded:
		c.draw_rect(Rect2(feet.x - 11, GROUND - 2, 22, 3), Color(DARK, 0.52))
	# Draw crouch from the same anchor as the standing pose.
	if (_id == "marcus" and s.weapon not in ["dual","claws","fists"]) or s.weapon == "sword":
		var clip := Spar.hero_clip(a,s.weapon)
		if _id == "marcus": feet.x -= _spar_spacing(a)
		Spar.fighter(c,feet,int(a.aim if a.action != "" else a.facing),clip,Spar.hero_phase(a,clip),s.weapon,true,_base,_scale,not _reduced and a.hurt > 0.16,Spar.Cloak.safe(s.flags.get("pilgrim_style",0)))
	elif a.duck:
		c.draw_set_transform(_base + feet * _scale, 0, Vector2(1.0, 0.61) * _scale)
		actors.draw_actor(c, Vector2.ZERO, "hero", Vector2(a.facing, 0), pose, phase, s.weapon, tint)
		c.draw_set_transform(_base, 0, Vector2.ONE * _scale)
	else:
		actors.draw_actor(c, feet, "hero", Vector2(a.facing, 0), pose, phase, s.weapon, tint)
	if a.guard or a.counter > 0.0 or a.iframes > 0.3 or (not a.duel and s.battle.get("shield", 0) > 0):
		var edge := PAPER if a.parry > 0.0 or a.counter > 0.0 else MINT
		var center := feet - Vector2(0, 11 if a.duck else 19)
		var radius := 15.0 if a.duck else 22.0
		var origin := 0.0 if a.facing > 0 else PI
		var arc := 1.2 if a.guard else PI
		c.draw_arc(center, radius, origin-arc, origin+arc, 16, edge, 2.0)
		c.draw_arc(center, radius+2, origin-arc, origin+arc, 16, Color(MINT, 0.45))
	if _id == "marcus" and not _reduced and (a.hurt > 0.10 or (a.connected and a.guard and a.state == "strike")):
		var point := feet+Vector2(9*a.facing,-27)
		var strength := clampf(float(a.hurt)/0.22 if not a.guard else float(a.until)/maxf(0.001,a.span),0,1)
		var flash := MINT if a.guard else LIGHT
		for ray in 5:
			var direction := Vector2.from_angle(-1.5+ray*0.72)*Vector2(a.facing,1)
			c.draw_line((point+direction*3).round(),(point+direction*(4+strength*9)).round(),flash,1.5)
	if a.action != "" and a.struck and a.t_action - a.windup < 0.16:
		var beam_from: Vector2 = a.origin_fx - Vector2(_camera,0)
		var impact: Vector2 = a.impact - Vector2(_camera,0)
		if a.plunge:
			c.draw_arc(feet, a.range, PI, TAU, 26, GOLD, 2.0)
		elif s.weapon == "whip":
			var cord := PackedVector2Array()
			for j: int in 15:
				var t := j / 14.0
				cord.append((beam_from.lerp(impact,t) + Vector2(0, 8.0 * sin(t * PI * 2.0))).round())
			c.draw_polyline(cord, Color("#9d492e"), 3.0)
			c.draw_polyline(cord, LIGHT)
		elif s.weapon in Catalog.RANGED or s.weapon == "spear":
			var line := PRESS if s.weapon in Catalog.MAGIC else GOLD
			if s.weapon == "throwing":
				for shift: int in [-1,1]:
					var side := impact + Vector2(0, shift * minf(28, absf(impact.x-beam_from.x) / 3.0))
					c.draw_line(beam_from, side, line)
					_diamond(c, side, 2.0, PAPER)
			elif s.weapon == "gun":
				_diamond(c, beam_from + Vector2(a.aim*18.0,0), 7, GOLD)
			c.draw_line(beam_from, impact, Color(line, 0.35), 5.0)
			c.draw_line(beam_from, impact, LIGHT, 1.0)
			_diamond(c, impact, 3.0, PAPER)
		else:
			var d := 0.0 if a.aim > 0 else PI
			if s.weapon == "claws" or s.weapon == "dual":
				for offset: int in [-6,6]:
					c.draw_arc(beam_from + Vector2(offset, 0), a.range, d-0.56, d+0.40, 10, TELL)
			c.draw_arc(beam_from, a.range, d-0.72, d+0.44, 14, Color(GOLD,0.62), 3.0)
			c.draw_arc(beam_from, a.range+1, d-0.64, d+0.30, 12, PAPER, 1.0)

func _marks(c: CanvasItem, a: Dictionary) -> void:
	if a.bleeding > 0.0:
		for i: int in a.wounds:
			_diamond(c, Vector2(float(a.bx)-_camera-12.0+i*8,GROUND-9.0),3.0,RUST)
	for pending: Dictionary in a.echoes:
		var wisp: Vector2 = pending.p - Vector2(_camera,0)
		_diamond(c,wisp,6.0,DARK)
		_diamond(c,wisp,4.0,PRESS)
		_diamond(c,wisp,2.0,PAPER)
	if a.echo_fx > 0.0:
		c.draw_line(a.spirit-Vector2(_camera,0), Vector2(a.bx-_camera,GROUND-28.0), MINT, 2.0)
	if a.stunned > 0.0:
		for j: int in 3:
			_diamond(c, Vector2(a.bx-_camera+(j-1)*10.0,GROUND-Patterns.FOES[a.id][4]-6.0), 3.0, PAPER)
	if Patterns.exposed(a):
		var core := (Patterns.weak_point(a) - Vector2(_camera,0)).round()
		var radius := 12.0 if _reduced else 12.0 + 2.0 * sin(float(a.time) * 8.0)
		for step: int in 4:
			var angle := step * PI / 2.0
			c.draw_arc(core, radius, angle - 0.48, angle + 0.48, 5, DARK, 4.0)
			c.draw_arc(core, radius, angle - 0.48, angle + 0.48, 5, LIGHT, 2.0)
		_diamond(c, core, 4, DARK)
		_diamond(c, core, 3, LIGHT)
	if Patterns.reflected(a):
		# Only the opaque Sovereign has a luminous crown. Color is secondary.
		_diamond(c, Vector2(roundf(a.bx - _camera), GROUND - 126), 6, DARK)
		_diamond(c, Vector2(roundf(a.bx - _camera), GROUND - 126), 4, LIGHT)
	if _id != "source" or a.phase != 4 or a.state == "death":
		return
	if a.seals >= 5 and a.confluence <= 0.0:
		return
	var heart := (Patterns.weak_point(a) - Vector2(_camera,0)).round()
	var caster := Vector2(roundf(a.x - _camera), roundf(a.y - 21.0))
	for i: int in range(5):
		var angle := i * TAU / 5.0 - PI * 0.5
		if not _reduced:
			angle += 0.4 * float(a.time)
		var ray := Vector2.from_angle(angle)
		var start := caster + ray * 32.0
		var end := heart + ray * 40.0
		var color: Color = Patterns.SIGILS[i]
		var filled: bool = i < a.seals
		var point := start if not filled else end
		if a.confluence > 0.0:
			var ratio := 1.0 - float(a.confluence) / 1.1
			var mid := end.lerp(heart, smoothstep(0.42, 0.88, ratio))
			c.draw_line(start, mid, Color(color, 0.42 if _reduced else 0.62), 1.5)
			point = mid if _reduced else start.lerp(mid, smoothstep(0.0, 0.53, ratio))
		_diamond(c, point, 6.0, DARK)
		_diamond(c, point, 4.0, color)
		if not filled:
			_diamond(c, point, 2.0, DARK)

func _sparks(c: CanvasItem, a: Dictionary) -> void:
	if a.hit <= 0.15 or _reduced:
		return
	var pos := Vector2(float(a.bx) - _camera, GROUND - minf(37.0, float(Patterns.FOES[_id][4]) * 0.55) - float(a.lift))
	for j: int in 9:
		var dir := Vector2.from_angle(float(j) * (TAU / 9.0) + 0.15)
		var start := pos + dir * (0.34 - float(a.hit)) * (110.0 + 14.0 * (j % 4))
		c.draw_line(start.round(), (start + dir * 6.0).round(), PAPER if j % 2 == 0 else GOLD, 2.0)

func _diamond(c: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p - Vector2(r,0),p - Vector2(0,r),p + Vector2(r,0),p + Vector2(0,r)]), color)

func _label(c: CanvasItem, text: String, x: float, y: float, width: float, size: int, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, display: bool = false) -> void:
	var face: Font = DISPLAY if display else _body
	var pixels := roundi(size * _font_scale * _scale * 0.5)
	var extent := width * _scale
	# Shrink individual unusually long device labels only if they would overlap.
	var full := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	if full > extent:
		pixels = maxi(10, floori(float(pixels) * extent / full))
	var pos := (_base + Vector2(x, y) * _scale).round()
	c.draw_string_outline(face, pos, text, align, extent, pixels, 3, Color(DARK, 0.93))
	c.draw_string(face, pos, text, align, extent, pixels, color)

func _panel(c: CanvasItem, x: float, y: float, w: float, h: float, tint: Color = GOLD) -> void:
	var r := Rect2(_base + Vector2(x, y) * _scale, Vector2(w, h) * _scale)
	c.draw_rect(r, Color(DARK, 0.89))
	c.draw_rect(r, Color(tint,0.53), false, 1.0)
	c.draw_rect(Rect2(r.position, Vector2(18,2)), tint)
	c.draw_rect(Rect2(r.end - Vector2(18,2), Vector2(18,2)), tint)

func _meter(c: CanvasItem, x: float, y: float, w: float, h: float, ratio: float, color: Color, invert: bool = false) -> void:
	var r := Rect2(_base + Vector2(x, y) * _scale, Vector2(w, h) * _scale)
	c.draw_rect(r.grow(1), Color("#756351"))
	c.draw_rect(r, Color("#271e29"))
	var length := roundf(r.size.x * clampf(ratio, 0.0, 1.0))
	if invert:
		r.position.x += r.size.x - length
	r.size.x = length
	if length > 0:
		c.draw_rect(r, color)
		r.size.y = 2
		c.draw_rect(r, color.lightened(0.39))

func _feedback(c: CanvasItem, a: Dictionary) -> void:
	if a.hit > 0.0:
		var point: Vector2 = (a.hit_pos - Vector2(_camera, 0))*_zoom + _world_offset
		if _id == "marcus":
			point.y = minf(point.y, (GROUND-57)*_zoom+_world_offset.y)
		if not _reduced:
			point.y -= (0.34 - float(a.hit)) * 58.0
		_label(c, a.hit_text, clampf(point.x - 60, 0, 520), maxf(89, point.y), 120, 18, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	if a.tip > 0.0 and a.state not in ["shift", "death"]:
		var y := maxf(91.0, (float(a.y) - 55.0)*_zoom+_world_offset.y)
		_label(c, a.hint, clampf((float(a.x) - _camera)*_zoom+_world_offset.x - 90, 0, 460), y, 180, 16,
			MINT if a.hurt <= 0.0 else TELL, HORIZONTAL_ALIGNMENT_CENTER)

func _hud(c: CanvasItem, s: State) -> void:
	var a := s.arena
	var scale := _font_scale
	var title_y := 24.0 + 9.0 * (scale - 1.0)
	var hero_label := "Guard" if a.duel else "Life"
	var hp: float = a.posture if a.duel else s.hp
	var limit: float = 100.0 if a.duel else s.max_hp
	var width := 202.0 + (scale - 1.0) * 65.0
	var right := 628.0 - width
	_panel(c, 12, 10, width, title_y + 10, GOLD)
	_panel(c, right, 10, width, title_y + 10, _accent)
	_label(c, "%s  %d / %d" % [hero_label, ceili(hp), ceili(limit)], 19, title_y, width * 0.64, 17, PAPER)
	_label(c, s.weapon.capitalize(), 12 + width * 0.65, title_y, width * 0.35 - 7, 16, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(c, 19, title_y + 4, width - 14, 5, hp / limit, GOLD if a.duel else RUST)
	_meter(c, 19, title_y + 12, width - 14, 3, s.stamina / s.max_stamina, MINT)
	var name: String = Patterns.FOES[_id][0]
	_label(c, name, right + 7, title_y, width * 0.70, 19, PAPER, HORIZONTAL_ALIGNMENT_LEFT, true)
	_label(c, "%d" % ceili(a.life), 628 - (width * 0.29), title_y, width * 0.29 - 7, 16, _accent, HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(c, right + 7, title_y + 6, width - 14, 7, float(a.life) / float(a.maximum), _accent, true)
	var rule := ""
	if _id == "source" and a.phase == 4 and a.seals < 5:
		rule = "%s   Unite all five   ·   %d / 5 hits" % [_keys.get("imprint","R"), a.seals]
	elif Patterns.reflected(a):
		rule = "Strike the crowned body"
	elif a.ward:
		rule = "Ward   ·   Breaks after first strike"
	if rule:
		_label(c, rule, right, title_y + 23 + 8 * scale, width, 16, LIGHT, HORIZONTAL_ALIGNMENT_RIGHT)
	if not a.duel:
		var marks := [0.25,0.50,0.75] if _id == "source" else [0.30,0.70]
		for t: float in marks:
			var pt := _base + Vector2(right + 7 + (width-14)*t, title_y + 5.5) * _scale
			c.draw_rect(Rect2(pt, Vector2(2.0, 8.0*_scale)), DARK)
	var mid := "Round  %d" % a.phase if a.duel else "Phase  %d" % a.phase
	_label(c, mid, width + 16, title_y, 608 - 2*width, 18, LIGHT, HORIZONTAL_ALIGNMENT_CENTER, true)
	if a.duel:
		_label(c, "%d  /  %d" % [a.rounds, a.foe_rounds], width + 16, title_y + 14, 608 - 2*width, 16, LIGHT, HORIZONTAL_ALIGNMENT_CENTER)
	elif Catalog.IMPRINTS.has(s.mark.get("imprint", "")):
		var imprint_name: String = Catalog.IMPRINTS[s.mark.imprint].name
		var cd := ceili(float(s.battle.get("imprint_cd", 0.0)))
		var suffix := "  %ds" % cd if cd > 0 else "  ·  Ready"
		_label(c, "%s    %s%s" % [_keys.get("imprint", "R"), imprint_name, suffix], 15, title_y + 23 + 8 * scale, width + 42, 16, LIGHT if cd == 0 else PAPER)
	# Bottom band reserves two rows for the most important cue and bindings.
	var response := ""
	var ink := GOLD
	var order := Patterns.MOVES.get(a.move, []) as Array
	match a.state:
		"tell", "strike":
			response = "%s   ·   %s" % [order[0], order[5]]
			ink = LIGHT if a.state == "strike" else TELL
		"rest":
			response = "Open guard   ·   Strike now"
			if Patterns.exposed(a):
				response = "Aim at the ring   ·   Jump or fire a heavy shot"
			elif _id == "source" and a.phase == 4 and a.seals < 5:
				response = "Unite the five   ·   Press %s or land five strikes" % _keys.get("imprint", "R")
			ink = MINT
		"death":
			response = "Duel won" if a.duel else "The path opens"
		"shift":
			response = "%s   ·   %d to %d" % [a.round_label, a.rounds, a.foe_rounds] if a.duel else "The rhythm changes"
			if _id == "source":
				response = ["", "", "The old wounds open", "The Mark   ·   I am still here.", "Five Imprints   ·   One voice"][a.phase]
			elif _id == "sovereign" and a.phase == 3:
				response = "Follow the crown   ·   The reflection cannot bleed"
		_:
			if s.difficulty == 0:
				response = "Hold %s to approach and strike" % _keys.get("attack","F")
			elif a.duel:
				response = "Break their guard twice   ·   Tap guard to counter"
			else:
				response = "Watch the ground   ·   Strike after the warning"
	var band := Rect2(_base + Vector2(0,300)*_scale, Vector2(640,60)*_scale)
	c.draw_rect(band, Color(DARK,0.92))
	c.draw_rect(Rect2(band.position, Vector2(band.size.x,1)), Color(GOLD,0.63))
	_label(c, response, 17, 319 + 3 * (scale - 1), 606, 20, ink, HORIZONTAL_ALIGNMENT_CENTER)
	if a.state in ["tell", "strike", "rest"]:
		var progress := clampf(float(a.until) / float(a.span), 0.0, 1.0)
		_meter(c, 210, 326, 220, 2, 1.0-progress if a.state == "tell" else progress, ink)
	var controls := "%s / %s  Move     %s  Jump     %s  Duck     %s  Attack     %s  Heavy     %s  Guard     %s  Roll     %s  Switch" % [
		_keys.get("left","A"), _keys.get("right","D"), _keys.get("jump","W"), _keys.get("down","S"),
		_keys.get("attack","F"), _keys.get("heavy","G"), _keys.get("guard","V"), _keys.get("dodge","Space"), _keys.get("switch","Q")]
	if _keys.get("jump", "") == "Stick up":
		controls = "Stick   Move / Jump / Duck     X  Attack     Y  Heavy     LB  Guard     B  Roll     D-left  Switch"
	if scale >= 1.5:
		controls = "%s  Jump   %s  Duck   %s  Attack   %s  Guard   %s  Roll" % [
			_keys.get("jump","W"), "Stick down" if _keys.get("jump","") == "Stick up" else _keys.get("down","S"), _keys.get("attack","F"), _keys.get("guard","V"), _keys.get("dodge","Space")]
	if s.weapon == "dual":
		controls = controls.replace(str(_keys.get("guard","V"))+"  Guard", "No guard")
	if _keys.get("attack","") == "Strike":
		controls = "Up to jump   ·   Down to duck   ·   Tap Guard to parry" if s.weapon != "dual" else "Up to jump   ·   Down to duck   ·   Roll to evade"
	_label(c, controls, 12, 348 + 2 * (scale - 1), 616, 16, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
