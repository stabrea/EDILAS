extends RefCounted
## Haven's houses. The three-tile base, south threshold and local roof colours
## follow world/terrain.gd and the original village in art/atelier/structures.mjs.
## Every style shares its geometry between villages, with one opaque surface
## for the structure and one for the amber light behind the glazing.

const Threshold = preload("res://pilgrimage3d/threshold.gd")
const TILES := ["47638c","77405f","67404d","338085","bb654a","593e80","39a282"]
const RENDER := ["d49761","b78772","af8483","a5b5a0","dca270","ad92aa","ffe2a3"]
const DARK := Color("302331")
const IRON := Color("403b49")
const BARK := Color("573336")
const OAK := Color("94543a")
const BIRCH := Color("d99455")
const STONE := Color("87808a")
const BRASS := Color("e8ae55")
const AMBER := Color("ffb648")
const CREAM := Color("ffe4a2")
const CLOTH := Color("ae3341")

static var _library: Dictionary = {}
# Keep the finish in the otherwise unused opacity byte. All triangles are
# opaque, including the lamp cores and the light behind the window frames.
enum Finish { PLAIN, WOOD, LIME, CLAY, METAL, GLASS, LAMP, STONEWORK }
static var _finish: ShaderMaterial

static func make(anchor: Dictionary) -> Node3D:
	var kind := str(anchor.get("art",anchor.get("id","home")))
	if kind.begins_with("town"):
		kind = "town"
	var region := clampi(int(anchor.get("region",0)),0,TILES.size()-1) if kind=="town" else 0
	var dye:=int(anchor.get("dye",-1))
	var key := kind+str(region)+"/"+str(dye)
	if _finish == null:
		_materials()
	# Northgate porches also use the home art, but have their own layouts.
	if kind=="home" and anchor.get("id","")=="home":
		var farmhouse := Threshold.new()
		farmhouse.name = "House_home"
		if not _library.has("farmhouse"):
			_library.farmhouse = Builder.new().farmhouse(_finish)
		farmhouse.assemble(_library.farmhouse)
		return farmhouse
	if not _library.has(key):
		var builder := Builder.new()
		builder.house(kind,region,dye)
		var mesh := ArrayMesh.new()
		builder.body.bake(mesh,_finish)
		builder.glass.bake(mesh,_finish)
		_library[key] = mesh
	var building := MeshInstance3D.new()
	building.name = "House_"+key
	building.mesh = _library[key]
	return building

static func _materials() -> void:
	# One small repeating field. Red follows growth rings, green is the
	# broad fired variation across a roof, blue carries the grit and pores.
	var grain := Image.create(96,96,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 88723
	for y: int in 96:
		var v := y*TAU/96.0
		var streak := rng.randf_range(-.12,.12)
		for x: int in 96:
			var u := x*TAU/96.0
			var curl := sin(2*u+.84*cos(3*v))
			var rings := .5+streak+.34*sin(v*11+curl*2.8+.48*sin(5*u))
			var wash := .5+.19*cos(4*u+curl+3*v)+.17*sin(v*7-2*u)+.11*sin(u*11+9*v)
			grain.set_pixel(x,y,Color(rings,wash,rng.randf()))
	grain.generate_mipmaps()
	_finish = ShaderMaterial.new()
	_finish.shader = preload("res://pilgrimage3d/house_finish.gdshader")
	_finish.set_shader_parameter("grain",ImageTexture.create_from_image(grain))

class Surface:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedVector2Array()
	var c := PackedColorArray()
	var indices := PackedInt32Array()

	func push(p: Vector3, normal: Vector3, tint: Color, uv: Vector2) -> void:
		v.append(p)
		n.append(normal)
		c.append(tint)
		t.append(uv)

	func face(a: Vector3,b: Vector3,d: Vector3,e: Vector3,tint: Color,upper: Color = Color.TRANSPARENT,finish := Finish.PLAIN) -> void:
		var i := v.size()
		var axis := (b-a).cross(e-a).normalized()
		var top := tint if upper.a==0 else upper
		var u := Vector2.RIGHT
		var w := Vector2.DOWN
		# Run grain along the long edge of posts, boards and diagonal braces.
		if finish == Finish.WOOD:
			var dx := a.distance_to(b)
			var dy := a.distance_to(e)
			u = (Vector2.DOWN if dy>dx else Vector2.RIGHT)*dx
			w = (Vector2.RIGHT if dy>dx else Vector2.DOWN)*dy
		tint.a = float(finish)/8.0
		top.a = tint.a
		push(a,axis,tint,Vector2.ZERO)
		push(b,axis,tint,u)
		push(d,axis,top,u+w)
		push(e,axis,top,w)
		indices.append_array(PackedInt32Array([i,i+2,i+1,i,i+3,i+2]))

	func triangle(a: Vector3,b: Vector3,d: Vector3,tint: Color,finish := Finish.PLAIN) -> void:
		var i := v.size()
		var normal := (b-a).cross(d-a).normalized()
		tint.a = float(finish)/8.0
		push(a,normal,tint,Vector2.ZERO)
		push(b,normal,tint,Vector2.RIGHT)
		push(d,normal,tint,Vector2(0.5,1))
		indices.append_array(PackedInt32Array([i,i+2,i+1]))

	func bake(dest: ArrayMesh,material: Material) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_TEX_UV] = t
		arrays[Mesh.ARRAY_INDEX] = indices
		dest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		dest.surface_set_material(dest.get_surface_count()-1,material)

class Builder:
	var body := Surface.new()
	var glass := Surface.new()
	var frame := Basis.IDENTITY
	var rng := RandomNumberGenerator.new()
	var roof: Color
	var plaster: Color
	var eave: float
	var rise: float

	func style(kind: String,region: int,dye: int) -> void:
		rng.seed = 253+region*12+kind.length()
		var hall := kind=="town"
		roof = Color(TILES[region]) if hall else Color({"shop":"398378","tavern":"ac433a"}.get(kind,"be643e"))
		plaster = Color(RENDER[region]) if hall else Color({"shop":"edc188","tavern":"dc9f67"}.get(kind,"ebba7f"))
		if dye>=0:
			roof=Color(TILES[dye])
			plaster=Color(RENDER[(dye+3)%7])
		eave = 2.7 if hall else (2.58 if kind=="tavern" else 2.42)
		rise = 1.45 if hall else (1.02 if kind=="shop" else 1.26)

	func house(kind: String,region: int,dye: int=-1) -> void:
		style(kind,region,dye)
		var hall := kind=="town"
		box(Vector3(0,eave*0.5,0),Vector3(2.78,eave,2.78),plaster,Finish.LIME)
		box(Vector3(0,0.19,0),Vector3(2.91,0.38,2.91),IRON)
		wall(false,kind)
		door(kind)
		lamp(0.6,1.9)
		if kind=="tavern" or kind=="shop":
			signboard(kind=="tavern")
		frame = Basis(Vector3.UP,PI/2.0)
		wall(true,kind)
		gable(hall)
		if kind=="shop":
			awning()
		if kind=="tavern":
			pane(0,1.22,1.416,.61,1.12)
			for s: float in [-1,1]:
				banner(.57*s,.368,CLOTH)
			lamp(-1.265,1.72)
		elif hall:
			banner(0.0,0.64,roof.darkened(0.15))
		frame = Basis.IDENTITY
		shingles()
		if kind=="tavern":
			dormer()
		chimney(Vector3(0.88 if kind=="tavern" else -0.86,eave+rise, -0.43))
		if hall:
			standard()

	# Surface winding is clockwise in Godot. Build in wall-local coordinates.
	func surface_type(col: Color,finish: int) -> int:
		if finish != Finish.PLAIN:
			return finish
		if col == BARK or col == OAK or col == BIRCH:
			return Finish.WOOD
		if col == BRASS or col == IRON:
			return Finish.METAL
		return Finish.PLAIN

	func prism(p: Vector3,u: Vector3,v: Vector3,w: Vector3,col: Color,finish: int) -> void:
		var a := frame*p
		var x := frame*u
		var y := frame*v
		var z := frame*w
		var dark := col.darkened(0.12)
		finish = surface_type(col,finish)
		body.face(a-x-y+z,a+x-y+z,a+x+y+z,a-x+y+z,col,Color.TRANSPARENT,finish)
		body.face(a+x-y-z,a-x-y-z,a-x+y-z,a+x+y-z,col,Color.TRANSPARENT,finish)
		body.face(a+x-y+z,a+x-y-z,a+x+y-z,a+x+y+z,dark,Color.TRANSPARENT,finish)
		body.face(a-x-y-z,a-x-y+z,a-x+y+z,a-x+y-z,dark,Color.TRANSPARENT,finish)
		body.face(a-x+y+z,a+x+y+z,a+x+y-z,a-x+y-z,col.lightened(0.08),Color.TRANSPARENT,finish)
		body.face(a-x-y-z,a+x-y-z,a+x-y+z,a-x-y+z,col.darkened(0.24),Color.TRANSPARENT,finish)

	func box(p: Vector3,d: Vector3,col: Color,finish := Finish.PLAIN) -> void:
		prism(p,Vector3.RIGHT*d.x*.5,Vector3.UP*d.y*.5,Vector3.BACK*d.z*.5,col,finish)

	func beam(a: Vector3,b: Vector3,width: float,col: Color) -> void:
		var u := (b-a).normalized()
		var w := Vector3.BACK if absf(u.z)<0.98 else Vector3.RIGHT
		var v := w.cross(u).normalized()
		prism((a+b)*.5,(b-a)*.5,v*width*.5,u.cross(v)*width*.5,col,Finish.PLAIN)

	func flat(x: float,y: float,z: float,w: float,h: float,col: Color,finish := Finish.PLAIN) -> void:
		var surface := glass if finish==Finish.LAMP else body
		surface.face(frame*Vector3(x-w*.5,y-h*.5,z),frame*Vector3(x+w*.5,y-h*.5,z),
			frame*Vector3(x+w*.5,y+h*.5,z),frame*Vector3(x-w*.5,y+h*.5,z),col,Color.TRANSPARENT,surface_type(col,finish))

	# A dark mortar bed sits behind the stones. Only the outward bevels
	# and faces are needed, so every course still fits the same mesh.
	func stone(x0: float,x1: float,y: float,col: Color) -> void:
		var a := frame*Vector3(x0,y-.084,1.456)
		var b := frame*Vector3(x1,y-.084,1.456)
		var c := frame*Vector3(x1-.012,y+.082,1.456)
		var d := frame*Vector3(x0+.01,y+.082,1.456)
		var p := a+frame*Vector3(.018,.01,.023)
		var q := b+frame*Vector3(-.018,.01,.023)
		var r := c+frame*Vector3(-.012,-.018,.023)
		var t := d+frame*Vector3(.012,-.018,.023)
		body.face(p,q,r,t,col.darkened(.11),col,Finish.STONEWORK)
		body.face(a,b,q,p,col.darkened(.31))
		body.face(b,c,r,q,col.darkened(.12))
		body.face(c,d,t,r,col.lightened(.11))
		body.face(d,a,p,t,col.darkened(.18))

	func foundation() -> void:
		# Two staggered courses of dressed stone. Gaps reveal the dark mortar.
		for course: int in 2:
			var step := 2.9/7.0
			for i: int in range(-course,7):
				var a := maxf(-1.45,-1.45+(float(i)+course*.5)*step)
				var b := minf(1.45,-1.45+(float(i+1)+course*.5)*step)
				stone(a+.007,b-.007,0.095+0.187*course,STONE.darkened(rng.randf_range(0,.24)))

	func wall(side: bool,kind: String,open_lane := false) -> void:
		var top := eave-0.15
		if not open_lane: foundation()
		for h: float in [0.41,top]:
			if open_lane and h<1.0: continue
			box(Vector3(0,h,1.388),Vector3(2.9,.14,.12),BARK)
			flat(0,h+.032,1.45,2.90,.024,OAK)
		for x: float in [-1.36,-0.57,0.57,1.36]:
			box(Vector3(x,(top+.36)*.5,1.41),Vector3(.11,top-.26,.13),BARK)
			flat(x-.024,(top+.36)*.5,1.478,.022,top-.26,OAK)
			box(Vector3(x,.46,1.42),Vector3(.15,.13,.15),IRON)
			flat(x,.47,1.498,.045,.044,BRASS)
		for s: float in [-1,1]:
			beam(Vector3(s*1.34,top-.54,1.416),Vector3(s*.93,top,1.416),.09,BARK)
			beam(Vector3(s*.57,top-.36,1.416),Vector3(s*.86,top,1.416),.065,OAK)
			box(Vector3(s*.97,top-.035,1.53),Vector3(.08,.14,.3),BARK)
			if not (side and kind=="shop"):
				pane(s*.963,1.17,1.416,.49,.94)
				if kind=="home":
					flowers(s*.963)
		if side and kind=="home":
			pane(0,1.25,1.416,.62,1.09)
			ivy()

	# A trained vine marks the farmhouse from the road. Its two branches
	# follow the side posts, leaving the central pane and path clear.
	func ivy() -> void:
		for s: float in [-1,1]:
			var length := 13 if s>0 else 9
			var a := Vector3(.55*s,.52,1.534)
			for i: int in length:
				var turn := float(i)/length
				var b := Vector3(s*(.55+.037*sin(i*1.28)-.44*smoothstep(.62,1,turn)),
						.52+turn*(1.82 if s>0 else 1.39),1.538)
				var d := 1 if i%2==0 else -1
				var middle := b+Vector3(.083*d,.018,.027)
				var out := Vector3(.023*d,.083,0)
				var tip := b+Vector3(.161*d,-.09,.048)
				var green := Color("327051").lerp(Color("9eaf47"),float((7*i+2)%11)*.078)
				var low := frame*(middle-out*d)
				var high := frame*(middle+out*d)
				body.face(frame*b,low,frame*tip,high,green.darkened(.26),green)
				if i>0:
					var strip := Vector3.RIGHT*.017
					body.face(frame*(a-strip),frame*(a+strip),frame*(b+strip),frame*(b-strip),Color("3f5734"))
				if i in [3,8,10]:
					facet(b+Vector3.BACK*.066,Vector3(.059,.057,.06),CLOTH if i==3 else CREAM)
				a = b

	func pane(x: float,y: float,z: float,w: float,h: float) -> void:
		# Recessed mullioned glass, brighter along the top and warm at the foot.
		box(Vector3(x,y,z),Vector3(w+.08,h+.055,.085),BARK)
		var p := z+.046
		flat(x,y,p,w-.008,h-.035,DARK)
		glass.face(frame*Vector3(x-w*.40,y-h*.43,p+.003),frame*Vector3(x+w*.40,y-h*.43,p+.003),
				frame*Vector3(x+w*.40,y+h*.42,p+.003),frame*Vector3(x-w*.40,y+h*.42,p+.003),Color("e48927"),CREAM,Finish.GLASS)
		flat(x,y,p+.014,.035,h,BARK)
		box(Vector3(x,y+.083*h,p+.023),Vector3(w,.037,.029),OAK)
		for s: float in [-1,1]:
			# Projecting jambs and canted lintels give the glass a deep reveal.
			box(Vector3(x+w*.45*s,y-.084*h,p+.024),Vector3(.046,h*.81,.067),OAK)
			beam(Vector3(x+w*.45*s,y+.30*h,p+.024),Vector3(x+w*.23*s,y+.44*h,p+.024),.058,OAK)
		box(Vector3(x,y+.45*h,p+.025),Vector3(w*.51,.056,.065),BIRCH)
		box(Vector3(x,y-h*.5,p+.016),Vector3(w+.16,.066,.158),OAK)
		flat(x,y-h*.5+.014,p+.098,w+.157,.022,BIRCH)

	func flowers(x: float) -> void:
		box(Vector3(x,.614,1.495),Vector3(.56,.14,.164),OAK)
		box(Vector3(x,.682,1.51),Vector3(.60,.045,.192),BARK)
		for i: int in 6:
			var root := Vector3(x-.22+i*.088,rng.randf_range(.705,.76),rng.randf_range(1.49,1.57))
			var green := Color("54834a").darkened(rng.randf_range(0,.31))
			for s: float in [-1,1]:
				var tip := Vector3(s*.094,.084,.078)
				var leaf := Vector3(.056,-.036*s,0)
				body.face(frame*root,frame*(root+tip*.5+leaf),frame*(root+tip),
					frame*(root+tip*.5-leaf),green,green.lightened(.18))
			facet(root+Vector3(0,.088,.058),Vector3(.057,.047,.05),[CREAM,CLOTH,AMBER][i%3])
			if i%2==0:
				var drape := root+Vector3(0,-.03,.131)
				body.triangle(frame*drape,frame*(drape+Vector3(.038,-.112,.042)),frame*(drape+Vector3(.082,0,0)),green)

	# A small cut jewel, blossom or piece of fruit. Share the same six points
	# so there is no extra node, draw or texture for these details.
	func facet(at: Vector3,r: Vector3,col: Color) -> void:
		var crown := frame*(at+Vector3.UP*r.y)
		var base := frame*(at-Vector3.UP*r.y)
		var sides := [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]
		for i in 4:
			var a: Vector3 = frame*(at+sides[i]*r)
			var b: Vector3 = frame*(at+sides[(i+1)%4]*r)
			body.triangle(crown,a,b,col.lightened(.24 if i==3 else .09))
			body.triangle(base,b,a,col.darkened(.18))

	func steps() -> void:
		for i: int in 3:
			box(Vector3(0,.061+.108*i,1.64-.12*i),Vector3(1.28-.11*i,.115,.29),STONE.darkened(.21-.067*i),Finish.STONEWORK)

	func door(kind: String) -> void:
		steps()
		box(Vector3(0,1.18,1.42),Vector3(1.05,1.89,.13),BARK)
		flat(0,1.19,1.49,.92,1.78,DARK)
		leaf(kind)
		jamb()

	func leaf(kind: String,foot := .316) -> void:
		var height := 1.596-foot
		var paint := OAK.lerp(roof,.43 if kind=="home" else .82)
		for i: int in 6:
			var x := (float(i)-2.5)*.149
			flat(x,foot+height*.5,1.494,.135,height,paint.darkened(.11+float(i%3)*.055),Finish.WOOD)
			flat(x-.057,foot+height*.5,1.496,.017,height,paint.lightened(.075),Finish.WOOD)
		for h: float in [.45,1.21,1.55]:
			box(Vector3(0,h,1.504),Vector3(.9,.058,.042),IRON)
			for x: float in [-.387,.387]:
				flat(x,h,1.528,.039,.04,BRASS)
		flat(.31,1.014,1.502,.13,.216,IRON)
		facet(Vector3(.31,1.02,1.555),Vector3(.071,.072,.065),BRASS)

	func jamb() -> void:
		for i: int in 6:
			var x := (float(i)-2.5)*.149
			flat(x,1.74,1.496,.13,.30,AMBER,Finish.LAMP)
			flat(x,1.95,1.496,.13,.092,CREAM,Finish.LAMP)
		for s: float in [-1,1]:
			box(Vector3(.49*s,1.147,1.49),Vector3(.095,1.71,.09),OAK)
			beam(Vector3(.49*s,1.91,1.5),Vector3(.275*s,2.116,1.5),.117,OAK)
		box(Vector3(0,2.116,1.495),Vector3(.605,.12,.122),OAK)
		facet(Vector3(0,2.114,1.56),Vector3(.081,.115,.06),BRASS)

	func lamp(x: float,y: float) -> void:
		var p := Vector3(x,y,1.655)
		box(Vector3(x,y+.25,1.54),Vector3(.054,.061,.36),IRON)
		box(p,Vector3(.18,.37,.16),DARK)
		for sign_x: float in [-1,1]:
			flat(x+sign_x*.04,y,1.741,.067,.262,CREAM,Finish.LAMP)
		flat(x,y+.07,1.743,.16,.022,IRON)
		for dy: float in [-.16,.16]:
			box(p+Vector3.UP*dy,Vector3(.23,.044,.204),BRASS)
		glass.face(frame*(p+Vector3(.093,-.13,.06)),frame*(p+Vector3(.093,-.13,-.06)),
			frame*(p+Vector3(.093,.13,-.06)),frame*(p+Vector3(.093,.13,.06)),AMBER,CREAM,Finish.LAMP)

	func gable(hall: bool) -> void:
		var y := eave+rise
		body.triangle(frame*Vector3(-1.41,eave-.06,1.402),frame*Vector3(1.41,eave-.06,1.402),frame*Vector3(0,y,1.402),plaster.darkened(.13),Finish.LIME)
		for x: float in [-1.07,-.78,-.49,.49,.78,1.07]:
			var h := rise*(1.0-absf(x)/1.48)
			box(Vector3(x,eave+h*.5-.10,1.42),Vector3(.077,h,.08),BARK)
		for sign_x: float in [-1,1]:
			beam(Vector3(sign_x*1.39,eave-.135,1.427),Vector3(0,y-.082,1.427),.098,BARK)
		box(Vector3(0,eave-.045,1.417),Vector3(2.70,.119,.16),OAK)
		if hall:
			clock_face(eave+.49)
		else:
			pane(0,eave+rise*.32,1.419,.48,rise*.49)

	func clock_face(y: float) -> void:
		for ring: int in 3:
			var r := .418-.048*ring
			var center := Vector3(0,y,1.468+ring*.01)
			for i: int in 20:
				var a := i*TAU/20
				var b := (i+1)*TAU/20
				body.triangle(frame*center,frame*(center+Vector3(cos(a)*r,sin(a)*r,0)),frame*(center+Vector3(cos(b)*r,sin(b)*r,0)),[BARK,BRASS,CREAM][ring])
		for i: int in 12:
			flat(.267*cos(i*TAU/12),y+.267*sin(i*TAU/12),1.497,.041,.05,BARK)
		for v: Vector3 in [Vector3(-.133,.117,0),Vector3(.169,.12,0)]:
			var p := Vector3(0,y,1.507)
			beam(p,p+v,.034,DARK)

	func shingles() -> void:
		# Pitched ridge along X. The lower edge of each overlapping tile steps
		# outward, so morning light and shadow actually follow the shingle rows.
		var peak := eave+rise+.026
		for side: float in [-1,1]:
			var peak_p := Vector3(0,peak,0)
			var edge := Vector3(0,eave-.17,1.61*side)
			var up_slope := peak_p-edge
			var right := Vector3.RIGHT*side
			var n := right.cross(up_slope).normalized()
			var half := 1.63*right
			body.face(edge-half,edge+half,peak_p+half,peak_p-half,roof.darkened(.56))
			beam(edge-half,edge+half,.132,BARK)
			beam(edge-half+n*.044,edge+half+n*.044,.077,BIRCH)
			for sign_x: float in [-1,1]:
				var offset := half*sign_x
				beam(edge+offset,peak_p+offset,.14,BARK)
				beam(edge+offset+n*.073,peak_p+offset+n*.073,.067,BIRCH)
			var rows := 9 if side>0 else 6
			var step := 3.16/10.0
			for j: int in rows:
				for i: int in range(-(j%2),10):
					var start := maxf(-1.58,(float(i)+float(j%2)*.5)*step-1.58)
					var end := minf(1.58,(float(i+1)+float(j%2)*.5)*step-1.58)
					var root := edge+up_slope*(float(j)/rows)+n*rng.randf_range(.038,.06)
					var a := root+right*(start+.009)
					var b := root+right*(end-.009)
					var tilt := up_slope/float(rows)-n*.024
					var tile := roof.lerp(CREAM,rng.randf_range(.015,.11)).darkened(rng.randf_range(.015,.167))
					# The lower lip catches the sun. Occlusion under the next
					# row stays readable when the camera pulls back.
					var lip := tilt*.115+n*.009
					if side < 0:
						body.face(a+lip,b+lip,b+tilt,a+tilt,tile,tile.darkened(.30),Finish.CLAY)
						continue
					# A hand-pressed roll along one side, with a clipped foot.
					# Keep the eave uneven without lifting the tile off its bed.
					var shoulder := a.lerp(b,.74+.045*sin(3*i+j))
					var crest := n*(.012+.004*cos(i+4*j))
					var left := a+right*.013
					var right_end := b-right*.016+tilt*(.032*sin(i*7+j))
					body.face(a+lip,shoulder+lip+crest,shoulder+tilt+crest,a+tilt,tile,tile.darkened(.30),Finish.CLAY)
					body.face(shoulder+lip+crest,b+lip,b+tilt,shoulder+tilt+crest,tile.darkened(.12),tile.darkened(.38),Finish.CLAY)
					var nose := shoulder+lip+crest
					body.triangle(left,right_end,nose,tile.lightened(.09),Finish.CLAY)
					body.triangle(left,nose,a+lip,tile.lightened(.16),Finish.CLAY)
					body.triangle(right_end,b+lip,nose,tile.lightened(.04),Finish.CLAY)
					body.face(left-n*.048,right_end-n*.048,right_end,left,tile.darkened(.47))
			if side>0:
				facet(edge+half+Vector3(.036,.084,.022),Vector3(.087,.197,.092),BRASS)
		ridge(peak)

	func ridge(peak: float) -> void:
		# Overlapping roll caps. Dark flashing remains visible at the joints.
		box(Vector3(0,peak+.026,0),Vector3(3.32,.084,.17),BARK)
		var cap := [Vector3(0,-.019,.129),Vector3(0,.09,.086),Vector3(0,.134,0),
			Vector3(0,.09,-.086),Vector3(0,-.019,-.129)]
		for i: int in 12:
			var a := Vector3(-1.677+i*.28,peak,0)
			var b := a+Vector3(.267,0,0)
			var clay := roof.lightened(.068+float(i%3)*.049)
			for j: int in 4:
				var near: Vector3 = cap[j]
				var far: Vector3 = cap[j+1]
				body.face(a+near,b+near,b+far,a+far,clay,clay.lightened(.103),Finish.CLAY)
				body.triangle(b,b+far,b+near,clay.darkened(.24))
		for s: float in [-1,1]:
			facet(Vector3(1.641*s,peak+.126,0),Vector3(.098,.196,.119),BRASS)

	func dormer() -> void:
		# The inn's loft faces the lane. Each lean-to meets the pitch of the
		# terracotta roof, with a dark flashing seam at the valley.
		var x := -.34
		var y := eave+rise+.092
		var z := 1.192
		var fascia := Vector3(x,y,z)
		box(fascia+Vector3(0,-.81,-.343),Vector3(.9,.667,.686),plaster,Finish.LIME)
		body.triangle(fascia+Vector3(-.455,-.49,0),fascia+Vector3(.455,-.49,0),fascia,plaster,Finish.LIME)
		for side: float in [-1,1]:
			var p := fascia+Vector3(.46*side,-.49,.023)
			box(p+Vector3(0,-.34,0),Vector3(.08,.713,.081),BARK)
			beam(fascia+Vector3(0,0,.023),p,.074,BARK)
			var ridge := fascia+Vector3(0,0,.135)
			var slope := Vector3(.577*side,-.545,0)
			var normal := Vector3(.545*side,.577,0).normalized()
			var length := Vector3.BACK*side
			for i: int in 4:
				var row := ridge+slope*(float(i)/4.0)
				for j: int in 5:
					var a := row-Vector3.BACK*(.25*j+.124)-length*.12
					var b := a+length*.24
					var step := slope*.25+normal*.014
					body.face(a,b,b+step,a+step,roof.darkened(.21),roof.lightened(.04+.045*float(j%3)),Finish.CLAY)
			beam(ridge,ridge+slope,.094,OAK)
			beam(ridge+normal*.04,ridge+slope+normal*.04,.038,BRASS)
			beam(ridge+slope,ridge+slope-Vector3.BACK*.87,.085,BARK)
		box(fascia+Vector3(0,.018,-.506),Vector3(.122,.105,1.31),roof.lightened(.18))
		pane(x,y-.721,z+.028,.528,.63)
		box(fascia+Vector3(0,-1.12,.028),Vector3(1.047,.097,.089),BARK)

	func chimney(p: Vector3) -> void:
		box(p-Vector3.UP*.103,Vector3(.35,1.63,.399),IRON)
		for i: int in 8:
			var tint := STONE.darkened(.068*float((i*7)%4))
			box(p+Vector3.UP*(i*.148-.436),Vector3(.386,.137,.432),tint,Finish.STONEWORK)
			var x := .073 if i%2 else -.054
			flat(p.x+x,p.y+i*.148-.436,p.z+.218,.013,.125,IRON)
			# Return the mortar joints around the east face, offset each course.
			var line := p+Vector3(.194,i*.148-.436,-x)
			body.face(line+Vector3(0,-.063,.009),line+Vector3(0,-.063,-.009),
				line+Vector3(0,.063,-.009),line+Vector3(0,.063,.009),IRON)
		box(p+Vector3.UP*.697,Vector3(.512,.093,.506),STONE)
		box(p+Vector3.UP*.747,Vector3(.417,.015,.417),DARK)
		for side: float in [-1,1]:
			box(p+Vector3(.20*side,.789,0),Vector3(.084,.105,.476),STONE.lightened(.14))
			box(p+Vector3(0,.789,.201*side),Vector3(.316,.105,.079),STONE.lightened(.09))

	func banner(x: float,w: float,col: Color) -> void:
		var y := eave-.32
		var h := eave-1.24
		box(Vector3(x,y,1.598),Vector3(w+.15,.044,.04),BRASS)
		for i: int in 4:
			var left := x + w*(i-2)*.25
			var right := left+w*.25
			var near := 1.586+.015*(i%2)
			var far := 1.601-.015*(i%2)
			body.face(frame*Vector3(left,y-h,near),frame*Vector3(right,y-h,far),
				frame*Vector3(right,y,1.587),frame*Vector3(left,y,1.587),col.lightened(.06),col.darkened(.18))
		body.triangle(frame*Vector3(x-w*.5,y-h,1.585),frame*Vector3(x,y-h-.19,1.589),frame*Vector3(x+w*.5,y-h,1.585),col)
		var p := Vector3(x,y-h*.56,1.613)
		for s: float in [-1,1]:
			flat(x+s*w*.445,y-h*.5,1.605,.022,h,BRASS)
			for d: float in [-1,1]:
				beam(p+Vector3(.282*w*s,0,0),p+Vector3(0,.26*h*d,0),.031,BRASS)
		flat(x,p.y,1.63,.047,.162,CREAM)

	func signboard(inn: bool) -> void:
		var p := Vector3(-1.10,1.52,1.73)
		box(Vector3(p.x,2.094,1.565),Vector3(.089,.072,.477),BARK)
		box(Vector3(p.x,2.094,p.z),Vector3(.456,.057,.06),IRON)
		beam(Vector3(p.x,1.917,1.426),Vector3(p.x,2.065,1.691),.057,OAK)
		for s: float in [-1,1]:
			box(p+Vector3(.17*s,.397,0),Vector3(.024,.38,.024),IRON)
			facet(p+Vector3(.17*s,.568,0),Vector3.ONE*.053,BRASS)
		box(p,Vector3(.65,.53,.09),BIRCH)
		flat(p.x,p.y,p.z+.048,.583,.47,BARK)
		if inn:
			flat(p.x+.099,p.y,p.z+.055,.193,.223,BRASS)
			flat(p.x+.103,p.y,p.z+.064,.091,.12,BARK)
			flat(p.x-.053,p.y-.021,p.z+.069,.234,.275,AMBER)
			flat(p.x-.053,p.y+.115,p.z+.076,.266,.084,CREAM)
			flat(p.x-.079,p.y+.161,p.z+.076,.154,.048,CREAM)
			flat(p.x-.053,p.y-.147,p.z+.076,.264,.047,CREAM)
			flat(p.x-.081,p.y-.035,p.z+.077,.038,.142,CREAM)
		else:
			flat(p.x,p.y+.06,p.z+.057,.221,.197,BRASS)
			flat(p.x,p.y+.067,p.z+.064,.134,.111,BARK)
			flat(p.x,p.y-.047,p.z+.068,.338,.212,BRASS)
			flat(p.x,p.y-.021,p.z+.077,.338,.033,BARK)

	func awning() -> void:
		for i: int in 9:
			var x := (float(i)-4)*.273
			var tint := CREAM if i%2 else Color("268076")
			var width := Vector3(.1365,0,0)
			var root := Vector3(x,2.073,1.395)
			var bow := Vector3(x,1.972,1.643)
			var edge := Vector3(x,1.77,1.817)
			body.face(frame*(bow-width),frame*(bow+width),frame*(root+width),frame*(root-width),tint,tint.darkened(.21))
			body.face(frame*(edge-width),frame*(edge+width),frame*(bow+width),frame*(bow-width),tint.lightened(.14),tint)
			var last := edge-width-Vector3.UP*.101
			for j: int in 4:
				var n := (j+1)*.25
				var next := edge+width*(2*n-1)-Vector3.UP*(.101+sin(n*PI)*.087)
				var tip := Vector3.UP*.023
				body.face(frame*last,frame*next,frame*(edge+width*(2*n-1)),
					frame*(edge+width*(2*n-1.5)),tint.darkened(.13),tint)
				body.face(frame*(last+Vector3.BACK*.004),frame*(next+Vector3.BACK*.004),
					frame*(next+tip+Vector3.BACK*.004),frame*(last+tip+Vector3.BACK*.004),BRASS)
				last = next
		for s: float in [-1,1]:
			box(Vector3(s*1.144,.935,1.569),Vector3(.058,1.866,.058),OAK)
		box(Vector3(0,.441,1.478),Vector3(2.426,.73,.212),BARK)
		box(Vector3(0,.818,1.52),Vector3(2.496,.107,.31),BIRCH)
		for i: int in 5:
			var root := Vector3((float(i)-2)*.453,.915,1.528)
			box(root+Vector3(0,-.46,.014),Vector3(.43,.525,.175),OAK.darkened(.081+.06*(i%2)))
			flat(root.x,.649,1.635,.422,.036,BIRCH)
			flat(root.x,.251,1.635,.424,.069,BARK)
			flat(root.x,.461,1.636,.399,.077,IRON)
			for s: float in [-1,1]:
				flat(root.x+.155*s,.461,1.641,.042,.046,BRASS)
			box(root,Vector3(.43,.142,.268),OAK)
			for k: int in 5:
				var fruit := root+Vector3(.127*float(k%3-1),.111+rng.randf()*.043,.082 if k<3 else -.049)
				facet(fruit,Vector3.ONE*rng.randf_range(.079,.101),[AMBER,CLOTH,Color("91ac46")][i%3])

	func standard() -> void:
		var pole := Vector3(.628,eave+rise+.528,0)
		box(pole,Vector3(.059,1.155,.06),BRASS)
		box(pole+Vector3.UP*.605,Vector3.ONE*.128,CREAM)
		for i: int in 6:
			var a := pole+Vector3(.143*i,.482+.065*sin(i*1.3),.086*sin(i*.97))
			var b := pole+Vector3(.143*(i+1),.482+.065*sin((i+1)*1.3),.086*sin((i+1)*.97))
			body.face(a-Vector3.UP*.405,b-Vector3.UP*.405,b,a,roof.lightened(.048*float(i%3)))
			body.face(a-Vector3.UP*.415,b-Vector3.UP*.415,b-Vector3.UP*.37,a-Vector3.UP*.37,BRASS)

	# Bake once per section. All panels use the same material and grain map.
	func section(material: Material) -> ArrayMesh:
		var mesh := ArrayMesh.new()
		body.bake(mesh,material)
		if not glass.v.is_empty(): glass.bake(mesh,material)
		body = Surface.new()
		glass = Surface.new()
		return mesh

	func farmhouse(material: Material) -> Dictionary:
		style("home",0,-1)
		var parts := {}
		box(Vector3(0,.19,0),Vector3(2.91,.38,2.91),IRON)
		foundation()
		steps()
		# Leave the walking line between the two shoulders of the wall.
		for side: float in [-1,1]:
			box(Vector3(.943*side,.449,1.34),Vector3(.995,.138,.212),BARK)
			box(Vector3(.943*side,.525,1.34),Vector3(.995,.042,.232),OAK)
		# Keep the hinge side in the cut so the open door stays attached.
		box(Vector3(-.505,1.015,1.405),Vector3(.106,1.27,.155),BARK)
		for y: float in [.473,1.52]:
			box(Vector3(-.457,y,1.47),Vector3(.069,.112,.067),BRASS)
		box(Vector3(0,.396,1.385),Vector3(.894,.032,.172),BIRCH)
		box(Vector3(0,1.393,-1.32),Vector3(2.78,2.026,.14),plaster,Finish.LIME)
		box(Vector3(0,2.31,-1.252),Vector3(2.78,.156,.17),BARK)
		box(Vector3(0,.486,-1.235),Vector3(2.76,.16,.1),OAK)
		for side: float in [-1,1]:
			box(Vector3(side*.52,1.39,-1.247),Vector3(.09,2.02,.135),BARK)
			beam(Vector3(.52*side,1.913,-1.21),Vector3(.92*side,2.316,-1.21),.085,OAK)
			pane(.90*side,1.6,-1.212,.484,.709)
		parts.Footing = section(material)

		# The actual leaf rotates about the left pintle. The transom and
		# lintel remain part of the opening, leaving a clear aperture below.
		box(Vector3(0,1.0,1.456),Vector3(.887,1.182,.071),OAK)
		leaf("home",.419)
		parts.OakDoor = section(material)
		for side: float in [-1,1]:
			box(Vector3(.918*side,1.456,1.32),Vector3(.944,1.904,.14),plaster,Finish.LIME)
			for edge: float in [-1,1]:
				var x := .963*side+.304*edge
				box(Vector3(x,1.20,1.457),Vector3(.097,.862,.049),Color("29625a"),Finish.WOOD)
				for y: float in [.89,1.53]:
					box(Vector3(x,y,1.489),Vector3(.102,.055,.023),IRON)
					flat(x,y,1.503,.026,.027,BRASS)
		box(Vector3(0,2.0,1.32),Vector3(.916,.816,.14),plaster,Finish.LIME)
		box(Vector3(0,1.856,1.42),Vector3(1.05,.537,.13),BARK)
		flat(0,1.84,1.49,.92,.50,DARK)
		wall(false,"home",true)
		jamb()
		lamp(.6,1.9)
		for side: float in [-1,1]:
			frame = Basis(Vector3.UP,side*PI*.5)
			gable(false)
		frame = Basis.IDENTITY
		shingles()
		chimney(Vector3(-.86,eave+rise,-.43))
		parts.FrontAndRoof = section(material)

		for side: float in [-1,1]:
			frame = Basis(Vector3.UP,side*PI*.5)
			box(Vector3(0,1.4,1.32),Vector3(2.78,2.04,.14),plaster,Finish.LIME)
			wall(true,"home")
			box(Vector3(0,2.323,1.223),Vector3(2.71,.146,.177),BARK)
			box(Vector3(0,1.386,1.234),Vector3(.086,1.895,.119),OAK)
			parts["East" if side>0 else "West"] = section(material)

		frame = Basis.IDENTITY
		for i: int in 14:
			box(Vector3(0,.394,-1.235+.19*i),Vector3(2.76,.028,.184),
				Color("92583d").darkened(.041*((i*7)%4)),Finish.WOOD)
		box(Vector3(0,.416,.664),Vector3(.61,.016,1.24),Color("702935"))
		for side: float in [-1,1]:
			box(Vector3(.261*side,.43,.664),Vector3(.016,.013,1.203),BRASS)
			box(Vector3(0,.43,.664+.566*side),Vector3(.549,.013,.018),BRASS)
			box(Vector3(1.345*side,.463,0),Vector3(.19,.141,2.65),BARK)
			box(Vector3(1.345*side,.546,0),Vector3(.22,.035,2.65),OAK)
		parts.BoardsAndSills = section(material)
		return parts
