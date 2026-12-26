extends Node3D
## One depth-tested, unlit triangle batch for transient combat geometry.
## Timing and reach come from the simulation. Only text and gauges face the camera.
const State = preload("res://core/state.gd")
const Catalog = preload("res://combat/catalog.gd")
const FX = preload("res://combat/effects.gd")
const GOLD := Color("#ffcb62")
const HOT := Color("#ff593c")
const CORE := Color("#fff7cc")
const INK := Color("#1d1526")
const UP := Vector3.UP
const LEVEL := 0.075
const HEIGHT := {"slime":0.88,"wolf":1.25,"crawler":0.94,"sprite":1.83,
	"wraith":2.1,"knight":1.97,"guardian":2.2,"golem":2.02}
const TALL := {"Corrupted Deer":2.20,"Blighted Bear":1.51,"Deep Mother":1.47,
	"Abyssal Jellyfish":1.47,"Leviathan Spawn":1.50,"Mycelium Network":2.35,
	"Spore Sprite":2.02,"Time Devourer":2.29,"Fungal Crawler":1.10}

var _batch := ArrayMesh.new()
var _surface := MeshInstance3D.new()
var _points := PackedVector3Array()
var _tints := PackedColorArray()
var _faces := PackedInt32Array()
var _quiet := false
var _circle := PackedVector3Array()

func _init() -> void:
	var light := StandardMaterial3D.new()
	light.vertex_color_use_as_albedo = true
	light.vertex_color_is_srgb = true
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Share the field's existing unshaded alpha shader. Opaque-only
	# leaves transparent tells depth-tested without writing to depth.
	light.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	light.render_priority = 8
	_surface.material_override = light
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.mesh = _batch
	add_child(_surface)
	for i: int in 33:
		_circle.append(_dir(TAU*i/32.0))

static func _at(p: Vector2, height: float = LEVEL) -> Vector3:
	return Vector3(p.x,height,p.y)

static func _dir(angle: float) -> Vector3:
	return Vector3(cos(angle),0.0,sin(angle))

# Cross sections share vertices, including alpha, to avoid hard-edged bars.
func _strip(a: Vector3, b: Vector3, col_a: Color, col_b: Color, join: bool, stride: int = 2) -> void:
	var n := _points.size()
	_points.append(a)
	_points.append(b)
	_tints.append(col_a)
	_tints.append(col_b)
	if join:
		_faces.append(n-stride)
		_faces.append(n-stride+1)
		_faces.append(n)
		_faces.append(n)
		_faces.append(n-stride+1)
		_faces.append(n+1)

func _line(a: Vector3, b: Vector3, width: float, c: Color, taper: float = 1.0) -> void:
	var side := UP.cross(b-a).normalized()
	if side.is_zero_approx():
		side = Vector3(0.7071,0,-0.7071)
	side *= width*0.5
	_strip(a-side,a+side,c,c,false)
	_strip(b-side*taper,b+side*taper,c,c,true)

func _ring(p: Vector3, radius: float, width: float, rim: Color, inner: Color) -> void:
	if radius < 0.015:
		return
	var inside := maxf(0.0,radius-width)
	var step := 2 if radius < 0.62 else 1
	for i: int in range(0,33,step):
		var v := _circle[i]
		_strip(p+v*inside,p+v*radius,inner,rim,i>0)

func _danger(at: Vector2, radius: float, remaining: float) -> void:
	var p := _at(at)
	var urgent := 1.0-smoothstep(0.0,0.34,remaining)
	var rim := HOT.lerp(CORE,urgent*0.66)
	_ring(p,radius,radius,Color(HOT,0.52),Color("#d83d302c"))
	_ring(p,radius+0.024,0.105,Color(INK,0.8),Color(INK,0.8))
	_ring(p,radius,0.055,rim,rim)
	# A contracting timer, a cross and a fixed strike radius convey danger
	# even in monochrome, with no reliance on flashing or particle density.
	_ring(p,radius*remaining,0.043,CORE,Color(GOLD,0.72))
	var d := minf(radius*0.36,0.155)
	for i: int in [1,-1]:
		var x := Vector3(d,0,d*i)
		_line(p-x,p+x,0.065,CORE)

func _warning(m: Dictionary) -> void:
	var remaining := clampf(m.tell/maxf(m.tell_total,0.001),0,1)
	var p := _at(m.p)
	var q := _at(m.target)
	var radius: float = m.radius
	if m.line:
		var forward := p.direction_to(q)
		var lateral := UP.cross(forward)
		var side := lateral*radius
		var fill := Color(HOT,0.25)
		_strip(p+side,p-side,fill,fill,false)
		_strip(q+side,q-side,fill,fill,true)
		for h: int in [-1,1]:
			_line(p+side*h,q+side*h,0.055,HOT)
			# A pair of fuses burns towards the locked endpoint. Keep the
			# outer lane visible along the full swept collision segment.
			if not _quiet:
				var rail := side*h*.90
				_line(p+rail,p.lerp(q,1.-remaining)+rail,.048,CORE)
		var steps := maxi(1,floori(p.distance_to(q)/0.63))
		for i: int in steps:
			var apex := p.lerp(q,(i+0.55)/steps)
			for sign_x: int in [-1,1]:
				_line(apex-forward*0.15+lateral*0.16*sign_x,apex,0.052,CORE)
		_ring(p,radius,0.05,HOT,HOT)
	for zone: Array in m.get("zones",[]):
		_danger(zone[0],zone[1],remaining)
	_danger(m.target,radius,remaining)

# Blade edges are measured in the horizontal plane. The fall of a heavy
# cut can add height but never increases the reach or arc of the hit.
func _slash(f: Dictionary, age: float, tint: Color, heavy: bool) -> void:
	var angle := Vector2(f.q-f.p).angle()
	var spin: bool = f.label=="spin"
	var spread := PI if spin else acos(float(Catalog.WEAPONS.get(f.label,Catalog.WEAPONS.sword).arc))
	var count := 1 if _quiet else (3 if f.label=="claws" else 2 if f.label=="dual" else 1)
	# Contact is the first visible frame, with the leading edge aimed along
	# the strike. The trailing edge catches up as the wrist follows through.
	var lead := minf(age/0.64,1.0)
	var head := 1.0 if _quiet else lead*(2.0-lead)
	var tail := -1.0 if _quiet else lerpf(-1.0,0.985,smoothstep(0.09,1.0,age))
	var span := clampi(ceili((head-tail)*spread*(6.5 if count>1 else 9.5)),6,38)
	var ice := tint.b>tint.r
	var thread := Color("#68def7") if ice else Color("#ff9132")
	var core := tint.lerp(Color.WHITE,0.78)
	var blade: bool = f.label=="sword" and not _quiet
	var band_count := 1 if _quiet else 3 if count>1 else 5
	for layer: int in count:
		var reach: float = f.radius*(1.0-layer*0.12)
		var source := _at(f.p,(1.17 if blade else 1.03)+layer*0.13)
		var width := minf(reach*0.38, (0.46 if heavy else 0.32)/sqrt(float(count)))
		# Interleave each layer’s sections so they share one trajectory solve.
		var stride := band_count*2
		for i: int in span+1:
			var t := float(i)/span
			var u := lerpf(tail,head,t)
			var radial := _dir(angle-u*spread)
			# Fit the right-hand sword tip at load, contact and follow.
			# A chopping cut folds close at the top and sinks to the floor.
			var drop := 0.0 if spin or _quiet else u*0.31
			var arm := reach
			if blade:
				if heavy:
					arm *= 1.0-0.64*u*u if u<0.0 else 1.0-0.33*smoothstep(0.0,0.68,u)
					drop = u*(1.31-0.28*maxf(0.0,u))
				else:
					arm *= 0.95-0.19*u*u if u<0.0 else 0.95-0.21*smoothstep(0.0,0.7,u)
					drop = 0.61*u+0.22*u*u
			var edge := source+radial*arm-UP*drop
			var envelope := sin(PI*t)
			var fade := tint.a*(0.53+0.47*t)*envelope
			var w := width*envelope
			var inward := -radial+UP*(0.36 if heavy else 0.22)
			for band: int in band_count:
				# Inward layers keep the white cutting seam at true reach.
				# Fine separated strands peel away from the fading ember band.
				if _quiet:
					_strip(edge,edge-radial*0.055,Color(core,tint.a),tint,i>0,stride)
				elif band==0:
					_strip(edge,edge+inward*w,Color(thread,fade),Color(thread,0.0),i>0,stride)
				elif band==1:
					var knot := edge+inward*w*0.085
					_strip(knot,knot+inward*w*0.51,Color(tint,fade),Color(tint,0.0),i>0,stride)
				elif band==2:
					_strip(edge,edge+inward*(0.019+w*0.15),Color(core,tint.a*minf(1.0,envelope*3.2)),Color(tint,tint.a*envelope),i>0,stride)
				else:
					var curl := sin(3.0*u+float(band)+age*3.0)
					var strand := edge+inward*w*(0.53+0.39*(band-3)+0.09*curl)+UP*w*0.22*curl
					_strip(strand,strand+inward*(0.026*envelope),Color(core,fade),Color(thread,fade*0.73),i>0,stride)

# Keep thin glints broadside as the third-person camera orbits the fight.
var _view_axis := Vector3(0.56,0.61,0.56)
var _across := Vector3(0.707107,0.0,-0.707107)

func _glint(a: Vector3, b: Vector3, width: float, base: Color, hot: Color) -> void:
	var cross_axis := (b-a).cross(_view_axis).normalized() * width
	var middle := a.lerp(b,0.63)
	var n := _points.size()
	_points.append(a)
	_points.append(middle-cross_axis)
	_points.append(middle+cross_axis)
	_points.append(b)
	_tints.append(Color(base,base.a*0.06))
	_tints.append(base)
	_tints.append(hot)
	_tints.append(hot)
	_faces.append(n)
	_faces.append(n+1)
	_faces.append(n+2)
	_faces.append(n+2)
	_faces.append(n+1)
	_faces.append(n+3)

func _impact(p: Vector3, tint: Color, age: float, impulse := Vector3.ZERO) -> void:
	if _quiet:
		_ring(p,0.19,0.04,tint,tint)
		return
	# A very short chisel-shaped star resolves immediately. Thin secondary
	# sparks shear away, then fall faster than their fading streaks.
	var travel := 1.0-(1.0-age)*(1.0-age)
	var tone := Color("#ff9136") if tint.r>0.98 and tint.g>0.82 else tint.darkened(0.14)
	tone.a = tint.a
	var flash := Color(tint.lerp(Color.WHITE,0.77),tint.a)
	if age < 0.41:
		var burst := 1.0-smoothstep(0.0,0.41,age)
		var axis := (UP+_across*0.52).normalized()
		var wing := (_across-UP*0.36).normalized()
		_glint(p-axis*0.37*burst,p+axis*0.55*burst,0.081*burst,tint,flash)
		_glint(p-wing*0.40*burst,p+wing*0.26*burst,0.046*burst,tint,flash)
	for i: int in 11:
		var v := _circle[(i*13+3)%32]
		var distance := 0.36+0.12*(i%5)
		var ray := v*distance+UP*(0.17*float((5*i+1)%7)-0.17)
		if not impulse.is_zero_approx():
			ray = ray*.74+impulse*(.32+.09*(i%4))
		var head := p+ray*(0.22+travel*0.78)-UP*0.47*age*age
		if head.y<LEVEL: continue
		var size := 1.0-0.56*age
		var end := head-(ray-UP*0.66*age)*(0.36+0.11*(i%3))*size
		_glint(end,head,(0.019+0.008*(i%3))*size,tone,flash)
		if i%3==0 and age>0.18:
			# Secondary flecks skid out across the impact's footprint.
			# No ring here: on the floor that would suggest a new hazard.
			var at := Vector3(p.x,LEVEL-0.015,p.z)+v*(0.24+0.40*travel)
			_line(at-v*0.18*size,at,0.039*size,Color(tone,0.75*tint.a),0.1)

# Keep the impact on the original flank, including a killing strike and a
# shove. A low slime and an antlered deer have different centres of mass.
const CHEST := {"Wild Wolf":.70,"Rot Wolf":.70,"Ember Wolf":.70,"Phase Stalker":.70,
	"Corrupted Deer":.99,"Corrupted Rabbit":.39,"Blighted Bear":.87}

func _contact(f: Dictionary, age: float, tint: Color) -> void:
	if not f.has("axis"):
		_impact(_at(f.p,.86),tint,age)
		return
	var size := 1.42 if f.titan else 1.
	var height := float(CHEST.get(f.species,HEIGHT.get(f.kind,1.75)*.52))
	var direction := _at(f.axis,0.)
	var at := _at(f.p,height*size)-direction*minf(.24,height*.43)*size
	_impact(at,tint,age,direction*f.force)
	if _quiet: return
	var seconds := float(f.life)-float(f.time)
	if CHEST.has(f.species):
		_drops(at,f.axis,seconds)
	elif f.kind=="slime":
		# Gel leaves short, heavy beads instead of mammal wounds.
		var gel := Color("86d756" if f.species=="Green Slime" else "ff742c",tint.a)
		for i in 6:
			var v: Vector3 = direction.rotated(UP,1.38*sin(i*2.4))*(1.65+.37*i)*f.force+UP*(1.97-.32*i)
			var pt: Vector3 = at+v*seconds-UP*(4.9*seconds*seconds)
			var r := (.038+.012*(i%3))*(1.-age*.62)
			_kite(pt-UP*r,pt,pt+UP*r,_across*r*.81,gel)

func _bolt(f: Dictionary, age: float, tint: Color) -> void:
	# Hitscan in the simulation. The streak collapses toward the point of
	# contact instead of travelling there after damage has already resolved.
	var head := _at(f.q,0.84)
	var source := _at(f.p,1.04)
	var forward := source.direction_to(head)
	var side := UP.cross(forward)
	var tail := source if _quiet else source.lerp(head,smoothstep(0.1,1.0,age)*0.94)
	if f.label == "whip" and not _quiet:
		for j: int in 15:
			var q := float(j)/14.0
			var v := source.lerp(head,q)+side*0.22*sin(q*PI)*sin((q*2.0-age)*TAU)
			_strip(v+UP*0.025,v-UP*0.032,tint,Color(GOLD,tint.a),j>0)
	elif not side.is_zero_approx():
		var light := Color(tint,tint.a*0.28)
		_line(tail,head,0.165,light)
		_line(tail,head,0.052,tint)
		_strip(tail-UP*0.034,tail+UP*0.034,tint,tint,false)
		_strip(head-UP*0.034,head+UP*0.034,tint,tint,true)
		if f.label in ["spear","bow","crossbow","throwing"]:
			for i: int in [-1,1]:
				_line(head-forward*0.23+side*i*0.09,head,0.06,tint,0.1)
		elif f.label=="gun" and not _quiet:
			_impact(source+forward*0.58,tint,age)
	if not _quiet and f.label.is_empty():
		_impact(head,tint,age)

# A folded kite catches two tones of light. The same shape becomes a
# leaf, a lick of fire or a fleck of light depending on its orientation.
func _kite(base: Vector3, mid: Vector3, tip: Vector3, span: Vector3, tint: Color) -> void:
	var edge := Color(tint,tint.a*0.35)
	var center := Color(tint.lerp(CORE,0.68),tint.a)
	_strip(base,mid-span,edge,edge,false)
	_strip(mid+span,tip,center,center,true)

func _bloom(p: Vector3, radius: float, age: float, tint: Color) -> void:
	var opening := smoothstep(0.0,0.53,age)
	var lift := smoothstep(0.18,1.0,age)
	var foot := p+UP*0.04
	_ring(foot,radius,0.14,Color(tint,0.6*tint.a),Color(tint,0))
	for i: int in 8:
		var ray := _dir(TAU*i/8.0+0.22)
		var side := UP.cross(ray)
		var edge := foot+ray*radius
		var base := foot+ray*0.29
		var mid := base.lerp(edge,0.48)+UP*(0.035+opening*0.13)
		_kite(base,mid,edge,side*(0.04+0.14*opening),tint)
		# Curl a second wreath of leaves up from the ground.
		if i%2==0 and not _quiet:
			var stem := foot+ray*(0.55+0.23*opening)+UP*(lift*1.42)
			stem += side*0.27*sin(age*PI)
			var tip := stem+UP*0.27+side*0.12
			_kite(stem,stem.lerp(tip,0.56)+ray*0.045,tip,(side-ray)*0.07,tint)

func _bastion(p: Vector3, radius: float, age: float, tint: Color) -> void:
	var rise := (0.32+0.68*smoothstep(0.0,0.25,age))*(1.0-smoothstep(0.68,1.0,age)*0.8)
	var hot := Color(CORE,tint.a)
	for i: int in 6:
		var ray := _dir(i*TAU/6.0+PI/12.0)
		var side := UP.cross(ray)
		var base := p+ray*radius*0.68
		var half := side*radius*0.23
		var height := rise*(0.53+0.1*(i%2))
		# Separated shield plates leave the fighter's stance visible.
		for j: int in [-1,0,1]:
			var corner := base+half*j+ray*(0.06 if j==0 else 0.0)
			var crest := corner+UP*(height+(0.16*rise if j==0 else 0.0))
			_strip(corner,crest,Color(tint,0),Color(tint,tint.a*0.46),j!=-1)
		var peak := base+ray*0.06+UP*(height+0.16*rise)
		for sign_x: int in [-1,1]:
			_line(peak,base+half*sign_x+UP*height,0.044,hot,0.52)
		var sway := 0.086*sin(age*10.0+i*2.0)
		var crown := peak+UP*(0.13+0.28*rise)+side*sway
		_kite(peak-UP*0.16,peak+UP*0.07-side*sway,crown,side*0.107,tint)

func _repel(p: Vector3, radius: float, age: float, tint: Color) -> void:
	var distance := radius*(1.0-0.81*pow(1.0-age,3.0))
	var light := Color(tint.lerp(Color.WHITE,0.76),tint.a)
	for i: int in 8:
		var angle := (i+0.5)*TAU/8.0
		var ray := _dir(angle)
		var side := UP.cross(ray)
		var head := p+ray*distance+UP*0.17
		# Broken arcs and outward arrows distinguish a push from a strike zone.
		for j: int in 5:
			var v := _dir(angle+(j-2)*0.103)
			var rim := p+v*(distance*0.88)+UP*0.15
			_strip(rim,rim-v*0.31,tint,Color(tint,0.0),j>0)
		for sign_x: int in [-1,1]:
			_line(head,head-ray*0.19+side*sign_x*0.17,0.066,light,0.28)

func _shade(p: Vector3, target: Vector3, radius: float, age: float, tint: Color) -> void:
	var axis := p.direction_to(target)
	if axis.is_zero_approx():
		axis = Vector3.RIGHT
	var side := UP.cross(axis)
	var reach := smoothstep(0.0,0.71,age)
	var arc := sin(age*PI)
	var head := p.lerp(target,reach*0.89)+UP*(0.79+arc*0.69)+side*arc*radius
	var pale := Color(tint.lerp(Color.WHITE,0.72),tint.a)
	# Twin ribbons join a faceted cowl. Its hollow center opens toward the
	# fixed isometric camera, with two pinpricks hanging under the hood.
	for sign_x: int in [-1,1]:
		for i: int in 9:
			var t := float(i)/8.0
			var curl := side*sign_x*(0.16+sin(t*PI)*0.12)
			var knot := (p+UP*0.79).lerp(head,t)+curl*t-UP*(0.21+0.12*sin(t*PI))
			var width := 0.015+t*0.13
			_strip(knot+UP*width,knot-UP*width,Color(tint,tint.a*t),Color(tint,0.0),i>0)
	var across := Vector3(0.7071,0,-0.7071)
	var high := Vector3(-0.42,0.804,-0.42)
	var dark := Color(INK,0.89*tint.a)
	var hub := _points.size()
	_points.append(head)
	_tints.append(dark)
	for i: int in 8:
		var theta := TAU*i/8.0
		var v := across*cos(theta)+high*sin(theta)
		_points.append(head+v*0.18)
		_tints.append(dark)
		_faces.append(hub)
		_faces.append(hub+1+i)
		_faces.append(hub+1+(i+1)%8)
	for i: int in 9:
		var theta := TAU*i/8.0
		var v := across*cos(theta)+high*sin(theta)
		_strip(head+v*0.17,head+v*0.26+high*0.055,pale,Color(tint,tint.a*0.33),i>0)
	for sign_x: int in [-1,1]:
		var eye := head+across*sign_x*0.069
		_kite(eye-high*0.061,eye,eye+high*0.047,across*0.031,pale)

func _sorcery(f: Dictionary) -> void:
	var age := clampf(1.0-f.time/maxf(f.life,0.001),0.0,1.0)
	var tint := Color(f.hue,1.0-smoothstep(0.53,1.0,age))
	var pose := 0.46 if _quiet else age
	var p := _at(f.p)
	match f.label:
		"healer": _bloom(p,f.radius,pose,tint)
		"warden": _bastion(p,f.radius,pose,tint)
		"vector": _repel(p,f.radius,pose,tint)
		"echo": _shade(p,_at(f.q),f.radius,pose,tint)

func _guard(s: State) -> void:
	var p := _at(s.pos)
	var tint := FX.ICE if s.battle.parry>0 else GOLD
	var face := s.facing.angle()
	for i: int in 17:
		var angle := i/8.0-1.0
		var q := p+_dir(face+angle*0.94)*0.64
		var reach := 1.05-angle*angle*0.24
		_strip(q+UP*reach,q+UP*0.21,Color(tint,0.44),Color(tint,0.02),i>0)
	for i: int in 17:
		var angle := i/8.0-1.0
		var q := p+_dir(face+angle*0.94)*0.64+UP*(1.05-angle*angle*0.24)
		_strip(q,q-UP*0.052,tint,tint,i>0)

func _combatant(m: Dictionary) -> void:
	if m.tell>0:
		_warning(m)
	if m.stun>0 or m.chill>0 or m.root>0:
		var tint := FX.ICE if m.root<=0 else FX.ROOT
		_ring(_at(m.p),0.46,0.047,tint,tint)
	if m.get("spirit_count",0)>0:
		var center := _at(m.p,1.34)+Vector3(-0.42,0,0.42)
		for i: int in 4:
			var ray := _dir((0.0 if _quiet else m.age*5.0)+i*PI*0.5)*0.16
			_line(center+ray,center+UP*0.25,0.11,FX.ROOT,0.08)
			_line(center+ray,center-UP*0.25,0.11,FX.ROOT,0.08)

# Short ballistic drops on a living target. Only the existing injury clock
# drives this batch. A blocked or entirely absorbed hit never starts it.
func _drops(origin: Vector3, facing: Vector2, elapsed: float) -> void:
	if _quiet or elapsed<0.0 or elapsed>=0.16:return
	var sight:=facing.angle()
	for i in range(6):
		var dir:=_dir(sight+sin(i*2.4)*.94)
		var velocity:=dir*(1.15+.32*i)+UP*(1.36-.31*i)
		var point:=origin+velocity*elapsed-UP*(4.9*elapsed*elapsed)
		var tail:=point-(velocity-UP*(9.8*elapsed))*.021
		var alpha:=.87*(1.0-smoothstep(.072,.16,elapsed))
		var shade:=Color("ac2435" if i%2==0 else "651524",alpha)
		_line(point,tail,.032+.004*(i%3),shade,.16)

func sync(s: State, reduced: bool) -> void:
	_quiet = reduced
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		_view_axis = camera.global_basis.z
		_across = camera.global_basis.x
	if _batch.get_surface_count():
		_batch.clear_surfaces()
	_points.clear()
	_tints.clear()
	_faces.clear()
	var b := s.battle
	# Same transparent surface, so submit the spells before hostile tells.
	for f: Dictionary in b.get("fx",[]):
		if f.style=="sorcery":
			_sorcery(f)
	if b.get("guard",false):
		_guard(s)
	if b.get("immune",0.0)>0 or b.get("shield",0)>0:
		_ring(_at(s.pos),0.54,0.047,FX.ICE,FX.ICE)
	if b.get("windup",0.0)>0:
		var wind := 1.0-clampf(float(b.windup)/maxf(b.windup_total,0.001),0,1)
		var source := _at(s.pos,1.12)+_at(b.direction,0.0)*0.67
		var color := FX.ICE if s.weapon in Catalog.MAGIC else GOLD
		_ring(source,0.20-wind*0.13,0.045,color,CORE)
	for f: Dictionary in b.get("fx",[]):
		var age := clampf(1.0-f.time/maxf(f.life,0.001),0,1)
		var tint := Color(f.hue,minf(1.0,(1.0-age)*3.0))
		match f.style:
			"arc": _slash(f,age,tint,b.get("heavy",false))
			"spark": _contact(f,age,tint)
			"bolt": _bolt(f,age,tint)
			"burst":
				var radius: float = f.radius*(1.0 if _quiet else 1.0-0.65*(1.0-age)*(1.0-age))
				_ring(_at(f.p),radius,minf(0.34,radius),tint,Color(tint,0.0))
			"haul":
				if age < 0.58 and not _quiet:
					var u := age/0.58
					var gem := _at(Vector2(f.p).lerp(f.q,u),0.48+1.33*sin(PI*u))
					_line(gem-UP*0.15,gem+UP*0.15,0.09,tint)
					_line(gem-Vector3.RIGHT*0.12,gem+Vector3.RIGHT*0.12,0.07,CORE)
	if not reduced:
		if b.get("hurt",0.0)>0.0:
			var injury: Dictionary = b.get("injury",{})
			_drops(_at(injury.get("point",s.pos),.96),injury.get("axis",-s.facing),.20-float(b.hurt))
		for mob: Dictionary in b.get("mobs",[]):
			if mob.get("hurt",0.0)<=0.0 or s.pos.distance_squared_to(mob.p)>100:continue
			# Legacy and companion injuries have no dedicated weapon event.
			if CHEST.has(mob.name) and mob.age-mob.get("recoil",{}).get("age",-1.)>.23:
				_drops(_at(mob.p,CHEST[mob.name]),s.pos.direction_to(mob.p),.16-float(mob.hurt))
	# Put hostile warnings above glints and footprints in the same transparent batch.
	for m: Dictionary in b.get("mobs",[]):
		if s.pos.distance_squared_to(m.p)<256.0:
			_combatant(m)
	if _faces.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_COLOR] = _tints
	arrays[Mesh.ARRAY_INDEX] = _faces
	_batch.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)

static func _caption(canvas: Node2D, point: Vector2, line: String, tint: Color, px: int,
		occupied: Array[Rect2], bounds: Rect2, plaque: bool = false) -> void:
	if line.is_empty() or tint.a<0.05 or not bounds.grow(24).has_point(point):
		return
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var box := Rect2(point-Vector2(width*0.5+4,px),Vector2(width+8,px+7))
	box.position.x = clampf(box.position.x,4,bounds.end.x-box.size.x-4)
	for i: int in 6:
		var lift := 0.0
		for other: Rect2 in occupied:
			if box.intersects(other):
				lift = maxf(lift,box.end.y-other.position.y+2)
		if lift==0 or box.position.y-lift<3:
			break
		box.position.y -= lift
	occupied.append(box)
	if plaque:
		canvas.draw_rect(box,Color(INK,tint.a*0.78))
	var base := (box.position+Vector2(4,px+1)).round()
	canvas.draw_string_outline(font,base,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,Color(INK,tint.a))
	canvas.draw_string(font,base,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

const GRADE_INK := {"E":Color("#d1ebe1"),"D":Color("#8ff3c4"),"C":Color("#96d8ff"),
	"B":Color("#deb0ff"),"A":Color("#ffca72"),"S":Color("#ff9788")}

static func grade_for(m: Dictionary) -> String:
	return Catalog.threat_grade(m.name,m.elite!="",m.get("sentinel",false))

# Fit the grade and warning on opposite ends. Reserve both before placing
# damage receipts so a critical number cannot obscure a simultaneous tell.
static func meter_bounds(center: Vector2,width: float,unit: float,warning: bool,
		occupied: Array[Rect2],bounds: Rect2) -> Rect2:
	var left := width*0.5+(23.0 if warning else 3.0)*unit
	var right := width*0.5+25.0*unit
	var margin := 11.0*unit
	var at := Vector2(clampf(center.x,bounds.position.x+left,bounds.end.x-right),
		clampf(center.y,bounds.position.y+margin,bounds.end.y-margin))
	var group := Rect2(at-Vector2(left,margin),Vector2(left+right,margin*2))
	for i in 6:
		var lift := 0.0
		for other: Rect2 in occupied:
			if group.intersects(other):
				lift = maxf(lift,group.end.y-other.position.y+1)
		if lift==0 or group.position.y-lift<bounds.position.y: break
		group.position.y -= lift
	occupied.append(group)
	at.y = group.get_center().y
	return Rect2((at-Vector2(width*0.5,3*unit)).round(),Vector2(width,roundf(5*unit)))

static func _grade(canvas: Node2D,m: Dictionary,bar: Rect2,unit: float) -> void:
	var letter := grade_for(m)
	var tone: Color = GRADE_INK.get(letter,CORE)
	var at := (bar.get_center()+Vector2(bar.size.x*.5+11*unit,0)).round()
	var font := ThemeDB.fallback_font
	var px := roundi(15*unit)
	var span := 20.0*unit
	canvas.draw_circle(at,span*.5,INK)
	canvas.draw_arc(at,span*.465,0,TAU,20,tone,1.25*unit,true)
	var offset := Vector2(-span*.5,(font.get_ascent(px)-font.get_descent(px))*.5)
	canvas.draw_string(font,(at+offset).round(),letter,HORIZONTAL_ALIGNMENT_CENTER,span,px,tone)

func _meter(canvas: Node2D, m: Dictionary, camera: Camera3D, occupied: Array[Rect2],
		bounds: Rect2, unit: float) -> void:
	var raider := str(m.id).begins_with("field/raid/")
	if m.hp>=m.max_hp and not m.active and not raider and not m.titan and m.elite=="" and not m.get("sentinel",false):
		return
	var altitude := float(TALL.get(m.name,HEIGHT.get(m.kind,1.8)))*(1.5 if m.titan else 1.0)
	var anchor := camera.unproject_position(_at(m.p,altitude+0.17))
	if not bounds.grow(36).has_point(anchor):
		return
	var width := roundf((94 if m.titan else 54)*unit)
	var center := anchor-Vector2(0,9*unit)
	var warning: bool = m.tell>0
	var hp_rect := meter_bounds(center,width,unit,warning,occupied,bounds)
	var border := HOT if warning else (GOLD if m.titan or m.elite!="" else Color("#775260"))
	var bar := hp_rect.grow(2*unit)
	_grade(canvas,m,bar,unit)
	canvas.draw_rect(bar.grow(1),INK)
	canvas.draw_rect(bar,border,false,1.0)
	canvas.draw_rect(hp_rect,Color("#492638"))
	var value := hp_rect
	value.size.x *= clampf(m.hp/maxf(1.0,m.max_hp),0,1)
	var ink := FX.ROOT if m.poison>0 else Color("#ef5d51")
	if m.hurt>0 and not _quiet:
		ink = ink.lerp(CORE,clampf(m.hurt/0.16,0,1)*0.76)
	canvas.draw_rect(value,ink)
	canvas.draw_line(value.position,value.position+Vector2(value.size.x,0),Color(CORE,0.62),1)
	if warning:
		# Same remaining fraction as the 3D zone, legible above a busy melee.
		var length := hp_rect.size.x*clampf(m.tell/maxf(0.001,m.tell_total),0.0,1.0)
		var bot := bar.get_center()+Vector2(0,bar.size.y*0.5+2*unit)
		canvas.draw_line(bot-Vector2(length*0.5,0),bot+Vector2(length*0.5,0),CORE,2*unit)
		var mark := bar.get_center()-Vector2(width*0.5+13*unit,0)
		canvas.draw_circle(mark,9.0*unit,INK)
		canvas.draw_circle(mark,7.5*unit,HOT)
		canvas.draw_line(mark-Vector2(0,5)*unit,mark+Vector2(0,1)*unit,INK,2.6*unit)
		canvas.draw_circle(mark+Vector2(0,4)*unit,1.38*unit,INK)
	elif m.expose>0:
		for j: int in [0,1]:
			var pad := Rect2(Vector2(hp_rect.position.x+(width-10*unit)*j,bar.end.y+1),Vector2(10,2)*unit)
			canvas.draw_rect(pad,FX.ICE)
	if m.get("bleed",0)>0:
		for n: int in int(m.wounds):
			canvas.draw_rect(Rect2(bar.position+Vector2(3+n*5,-5)*unit,Vector2(3,4)*unit),FX.WOUND)
	var title: String = m.name if m.titan else m.elite
	if m.get("sentinel",false):
		title = (title+" Sentinel").strip_edges()
	if raider:
		title = ("Raider "+title).strip_edges()
	if title:
		_caption(canvas,bar.get_center()-Vector2(0,14*unit),title,FX.SUN,roundi(14*unit),occupied,bounds,true)

func overlay(canvas: Node2D, s: State, camera: Camera3D) -> void:
	var b := s.battle
	if b.get("mobs",[]).is_empty() and b.get("fx",[]).is_empty() and int(b.get("echo",0))==0:
		return
	var unit := 1.14 if OS.has_feature("mobile") else 1.0
	var bounds := canvas.get_viewport_rect()
	var origin := camera.unproject_position(_at(s.pos))
	var crown := camera.unproject_position(_at(s.pos,1.91))
	var occupied: Array[Rect2] = [Rect2(crown-Vector2(15,1),Vector2(30,origin.y-crown.y+1))]
	for m: Dictionary in b.get("mobs",[]):
		_meter(canvas,m,camera,occupied,bounds,unit)
	if int(b.get("echo",0))>0:
		for i in 3:
			var midpoint := (origin+Vector2((i-1)*12,12)*unit).round()
			var color := FX.ICE if b.echo==3 else GOLD
			var shape := PackedVector2Array()
			for v: Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
				shape.append(midpoint+v*4.5*unit)
			canvas.draw_colored_polygon(shape.slice(0,4),color if i<b.echo else INK)
			canvas.draw_polyline(shape,INK if i<b.echo else Color(GOLD,0.68),1.6,true)
	for f: Dictionary in b.get("fx",[]):
		if f.style not in ["text","haul"]:
			continue
		var age := clampf(1.0-f.time/maxf(f.life,0.001),0,1)
		var tint := Color(f.hue,minf(1.0,(1.0-age)*3))
		var haul: bool = f.style=="haul"
		var crit: bool = f.label.ends_with("!")
		var px := roundi((15 if haul else (23 if crit else 18))*unit)
		var rise := 12.0 if _quiet else 3.0+26.0*(1.0-pow(1.0-age,2.0))
		var point := camera.unproject_position(_at(f.p,2.07))-Vector2(0,rise*unit)
		_caption(canvas,point,f.label,tint,px,occupied,bounds,haul)
