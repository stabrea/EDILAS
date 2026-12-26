extends RefCounted

const State = preload("res://core/state.gd")
const Catalog = preload("res://combat/catalog.gd")
const SUN := Color("ffe496")
const ICE := Color("9af4f5")
const WOUND := Color("ff977c")
const ROOT := Color("b9f58f")
const DARK := Color("1e1422")

static func add(s: State, style: String, p: Vector2, q: Vector2, hue: Color, time: float, label: String = "", radius: float = 0.0) -> void:
	if s.battle.fx.size() >= 32:
		s.battle.fx.pop_front()
	s.battle.fx.append({"style":style,"p":p,"q":q,"hue":hue,"time":time,
		"life":time,"label":label,"radius":radius})

# Capture the contact point before knockback. A lethal strike still leaves
# a short trace when its victim is removed later in the same tick.
static func contact(s: State, mob: Dictionary, thrust: Vector2, hue: Color, heavy: bool, crit: bool) -> void:
	var point := s.pos+thrust
	var axis := thrust.normalized()
	if axis.is_zero_approx():
		axis = s.battle.direction
	var force := (1.40 if heavy else 1.0)*(1.15 if crit else 1.0)
	if s.weapon in ["hammer","axe","shield"]:
		force *= 1.16
	elif s.weapon in ["claws","dagger","wand","throwing"]:
		force *= .78
	add(s,"spark",point,point,hue,.23)
	var event: Dictionary = s.battle.fx.back()
	event.merge({"axis":axis,"force":force,"species":mob.name,"kind":mob.kind,"titan":mob.titan})
	if mob.hp>0:
		# The pose reads age from the mob clock, independent of the FX cap.
		mob.recoil = {"axis":axis,"force":force,"age":mob.age,"push":mob.p-point}

static func injury(s: State, origin: Vector2) -> void:
	# A sidestep or turn after a hit must not redirect the drops.
	var axis := origin.direction_to(s.pos)
	s.battle.injury = {"point":s.pos,"axis":-s.facing if axis.is_zero_approx() else axis}

static func text(s: State, p: Vector2, label: String, hue: Color) -> void:
	add(s, "text", p, p, hue, 0.63, label)

static func salvage(s: State, p: Vector2, label: String, rare: bool) -> void:
	add(s, "haul", p, s.pos, ICE if rare else SUN, 1.1, label)

static func tick(s: State, dt: float) -> void:
	var particles: Array = s.battle.fx
	for i in range(particles.size() - 1, -1, -1):
		particles[i].time -= dt
		if particles[i].time <= 0.0:
			particles.remove_at(i)

static func _caption(canvas: CanvasItem, p: Vector2, line: String, hue: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	p = (p - Vector2(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x * 0.5, 0)).round()
	canvas.draw_string_outline(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(DARK, hue.a))
	canvas.draw_string(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, hue)

static func _label(canvas: CanvasItem, position: Vector2, line: String, hue: Color, occupied: Array[Rect2]) -> void:
	# Reserve room above the head, avoiding other numbers and loot receipts.
	var width := ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	var bounds := Rect2((position-Vector2(width*0.5+3,11)).round(),Vector2(width+6,15))
	for i in 6:
		var overlap := false
		for other in occupied:
			if other.intersects(bounds):
				overlap = true
				break
		if not overlap:
			break
		bounds.position.y -= 16
	occupied.append(bounds)
	canvas.draw_rect(bounds,Color(DARK,hue.a*0.78))
	_caption(canvas,bounds.position+Vector2(bounds.size.x*0.5,11),line,hue)

static func _ring(canvas: CanvasItem, project: Callable, point: Vector2, radius: float, hue: Color, fill: bool = false) -> void:
	if radius < 0.035:
		return
	var line := PackedVector2Array()
	for i in 24:
		line.append(project.call(point + Vector2.from_angle(i * TAU / 24) * radius))
	if fill:
		canvas.draw_colored_polygon(line, Color(hue, 0.19))
	line.append(line[0])
	canvas.draw_polyline(line, hue, 1.5)

static func _warning(canvas: CanvasItem, project: Callable, mob: Dictionary) -> void:
	var at: Vector2 = project.call(mob.target)
	var frac: float = clampf(1.0 - mob.tell / mob.tell_total, 0.0, 1.0)
	if mob.line:
		var origin: Vector2 = project.call(mob.p)
		var edge: Vector2 = (mob.target - mob.p).normalized().orthogonal() * mob.radius
		var band := PackedVector2Array([project.call(mob.p + edge),project.call(mob.target + edge),
			project.call(mob.target - edge),project.call(mob.p - edge)])
		if edge.length_squared() > 0.001:
			canvas.draw_colored_polygon(band, Color(WOUND,0.25))
			canvas.draw_line(band[0],band[1],WOUND,1.5)
			canvas.draw_line(band[2],band[3],WOUND,1.5)
			canvas.draw_dashed_line(origin,at,WOUND,1.5,4.0)
	for zone: Array in mob.get("zones",[]):
		_ring(canvas, project, zone[0], zone[1], WOUND, true)
		_ring(canvas, project, zone[0], zone[1]*(1.0-frac), SUN)
	_ring(canvas, project, mob.target, mob.radius, WOUND, true)
	_ring(canvas, project, mob.target, mob.radius * (1.0 - frac), SUN)
	# A cross and contracting ring carry timing even without color.
	canvas.draw_line(at - Vector2(3,3), at + Vector2(3,3), SUN, 2.0)
	canvas.draw_line(at - Vector2(-3,3), at + Vector2(-3,3), SUN, 2.0)

static func _ray(c: CanvasItem, start: Vector2, end: Vector2, tint: Color, u: float, id: String, quiet: bool) -> void:
	var dir := start.direction_to(end)
	var side := dir.orthogonal()
	if id == "whip" and not quiet:
		var curve := PackedVector2Array()
		for i in 14:
			var t := float(i)/13.0
			curve.append(start.lerp(end,t) + side * sin((2.0*t-u)*TAU)*sin(t*PI)*5.5)
		c.draw_polyline(curve,Color(DARK,tint.a),3)
		c.draw_polyline(curve,tint,1.6)
		return
	if id == "gun":
		var q := start + dir * minf(15.0,start.distance_to(end))
		c.draw_line(q,end,tint,1.25)
		if not quiet:
			c.draw_line(q-side*4,q+side*4,tint,2)
			c.draw_line(q-dir*5,q+dir*7,tint,3)
		return
	# Damage resolves immediately. The trail recedes toward the contact point.
	var tail := start if quiet else start.lerp(end,smoothstep(0.08,1.0,u)*0.92)
	c.draw_line(tail,end,Color(tint,tint.a*0.42),4)
	c.draw_line(tail,end,tint,1.5)
	if not quiet and not dir.is_zero_approx():
		for i: int in [-1,0,1]:
			var ray := dir.rotated(i*0.82)
			c.draw_line((end+ray*(1+u*7)).round(),(end+ray*(7+u*9)).round(),tint,1.5)
	if id in ["bow","crossbow","spear"]:
		for i: int in [-1,1]:
			c.draw_line(end,end-dir*6+side*i*3,tint,1.5)
	else:
		c.draw_rect(Rect2(end-Vector2(2,2),Vector2(4,4)),tint)

static func _spirit(canvas: CanvasItem, center: Vector2, quiet: bool, age: float) -> void:
	# Four tiny embers orbit the familiar. Static silhouette in reduced mode.
	var drift := 0.0 if quiet else sin(age*11.0)*2.0
	var p := (center - Vector2(16,22+drift)).round()
	for i: int in [-1,1]:
		canvas.draw_line(p+Vector2(1,i),p+Vector2(5*i,-7),ROOT,2.0)
	canvas.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),DARK)
	canvas.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),ROOT)
	for i: int in [-1,1]:
		canvas.draw_rect(Rect2(p+Vector2(2*i-1,-1),Vector2(1,2)),DARK)
	if not quiet:
		for i in 4:
			canvas.draw_rect(Rect2(p+Vector2.from_angle(age*8.0+i*PI/2.0)*7.0,Vector2.ONE*1.5),ROOT)

static func draw(canvas: CanvasItem, s: State, project: Callable) -> void:
	var b := s.battle
	var origin: Vector2 = project.call(s.pos)
	var quiet: bool = s.flags.get("reduced", false)
	var occupied: Array[Rect2] = [Rect2(origin-Vector2(14,41),Vector2(28,42))]
	for mob: Dictionary in b.get("mobs", []):
		var pt: Vector2 = project.call(mob.p)
		if mob.tell > 0:
			_warning(canvas, project, mob)
		if mob.get("spirit_count",0)>0:
			_spirit(canvas,pt,quiet,mob.age)
		if mob.stun > 0 or mob.root > 0 or mob.chill > 0:
			_ring(canvas, project, mob.p, 0.4, ICE if mob.root <= 0 else ROOT)
		var raider := str(mob.get("id","")).begins_with("field/raid/")
		if mob.hp >= mob.max_hp and not mob.active and mob.elite == "" and not mob.titan and not raider:
			continue
		var width := 55 if mob.titan else 28
		var top: Vector2 = pt.round() - Vector2(width * 0.5, 63 if mob.titan else 39)
		var border: Color = WOUND if mob.titan else SUN if mob.elite != "" else DARK
		occupied.append(Rect2(top-Vector2.ONE,Vector2(width+2,5)))
		canvas.draw_rect(Rect2(top-Vector2.ONE,Vector2(width+2, 5)),border)
		canvas.draw_rect(Rect2(top,Vector2(width,3)),Color("58354a"))
		canvas.draw_rect(Rect2(top,Vector2(ceilf(width * mob.hp / mob.max_hp),3)),ROOT if mob.poison > 0 else WOUND)
		if mob.expose > 0:
			canvas.draw_line(top+Vector2(0,5),top+Vector2(6,5),ICE,1.6)
			canvas.draw_line(top+Vector2(width-6,5),top+Vector2(width,5),ICE,1.6)
		if mob.get("bleed",0)>0:
			for wound in int(mob.wounds):
				canvas.draw_rect(Rect2(top+Vector2(8+wound*3,5),Vector2(2,3)),WOUND)
		if raider or mob.elite != "" or mob.titan or mob.get("sentinel",false):
			var title: String = mob.name if mob.titan else mob.elite
			if mob.get("sentinel",false):
				title = (title + " Sentinel").strip_edges()
			if raider:
				title = ("RAIDER " + title).strip_edges()
			_label(canvas, pt - Vector2(0, 70 if mob.titan else 48), title, SUN, occupied)
	if b.get("guard", false) or int(b.get("shield", 0)) > 0 or float(b.get("immune", 0)) > 0.0:
		_ring(canvas, project, s.pos, 0.53, SUN if b.guard else ICE)
	if b.get("guard",false):
		var active: bool = b.parry > 0
		var edge: Vector2 = (Vector2(project.call(s.pos+s.facing))-origin).normalized()
		var center := origin - Vector2(0,16)
		canvas.draw_arc(center,18,edge.angle()-0.8,edge.angle()+0.8,9,DARK,3.0)
		canvas.draw_arc(center,18,edge.angle()-0.8,edge.angle()+0.8,9,ICE if active else SUN,2.0)
	if int(b.get("echo",0)) > 0:
		for index in 3:
			var point := origin+Vector2(index*6-6,9)
			canvas.draw_rect(Rect2(point-Vector2(2.5,2.5),Vector2(5,5)),DARK)
			if index < b.echo:
				canvas.draw_rect(Rect2(point-Vector2(1.5,1.5),Vector2(3,3)),ICE if b.echo==3 else SUN)
	for fx: Dictionary in b.get("fx", []):
		var u: float = clampf(1.0 - fx.time / fx.life, 0, 1)
		var tint := Color(fx.hue, minf(1.0,(1.0-u)*3.0))
		var a: Vector2 = project.call(fx.p)
		var z: Vector2 = project.call(fx.q)
		match fx.style:
			"text":
				_label(canvas, a - Vector2(0, 50 if quiet else 46 + u * 13), fx.label, tint, occupied)
			"haul":
				_label(canvas,a-Vector2(0,76),fx.label,tint,occupied)
				if not quiet and u < 0.55:
					var t := u / 0.55
					var gem := a.lerp(z,t) - Vector2(0,9 + 20 * sin(t * PI))
					canvas.draw_rect(Rect2(gem - Vector2(2,4),Vector2(4,8)),tint)
					canvas.draw_rect(Rect2(gem - Vector2(4,2),Vector2(8,4)),tint)
					canvas.draw_rect(Rect2(gem - Vector2.ONE,Vector2(2,2)),Color.WHITE)
			"bolt":
				var offset := Vector2(0, 13)
				_ray(canvas,a-offset,z-offset,tint,u,fx.label,quiet)
			"burst":
				_ring(canvas, project, fx.p, fx.radius * (1.0 if quiet else 0.35 + u * 0.65), tint)
			"arc":
				var mid: float = (fx.q - fx.p).angle()
				var angle: float = PI if fx.label == "spin" else acos(Catalog.WEAPONS.get(fx.label,Catalog.WEAPONS.sword).arc)
				var start := mid - angle + (0.0 if quiet else u * 0.6)
				var points := PackedVector2Array()
				for j in 15:
					var t := float(j)/14.0
					var v := Vector2.from_angle(lerpf(start, mid+angle, t))
					points.append(Vector2(project.call(fx.p + fx.radius * v)) - Vector2(0,10))
				canvas.draw_polyline(points,Color(tint, tint.a * 0.38),4.0)
				canvas.draw_polyline(points,tint,1.7)
				if fx.label in ["claws","dual"]:
					var count := 2 if fx.label == "claws" else 1
					for i in count:
						var weight := 0.87 - i * 0.13
						var inner := PackedVector2Array()
						for pt: Vector2 in points:
							inner.append(a.lerp(pt,weight)-Vector2(0,(i+1)*4))
						canvas.draw_polyline(inner,Color(tint,tint.a*0.78),1.3)
			"spark":
				if not quiet:
					for j in 6:
						var v := Vector2.from_angle(0.7 + float(j) * TAU / 6.0)
						canvas.draw_line(a+v*u*13-Vector2(0,13),a+v*(u*13+4)-Vector2(0,13),tint,1.6)
