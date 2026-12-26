extends RefCounted
## A moving window on a fixed world-space grid. The surrounding terrain is
## sampled again only after a 12 m walk. The mesh and the boots both use the
## same triangle diagonal. No accumulated distance, history or per-seed cache.
const SIDE:=65
const HALF:=32
const PITCH:=2.0
const STEP:=6
const Walk=preload("res://world/moon_walk.gd")
var tile:=Vector2i.MAX
var world_seed:=0
var noise:=FastNoiseLite.new()
var points:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
const FACES:=[Vector3(1.,0.,0.),Vector3(.309,0.,.951),Vector3(-.809,0.,.588),Vector3(-.809,0.,-.588),Vector3(.309,0.,-.951)]
var builds:=0

func _init()->void:
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency=.018
	noise.fractal_octaves=3
	noise.fractal_gain=.39
	points.resize(SIDE*SIDE)
	colors.resize(SIDE*SIDE)
	normals.resize(SIDE*SIDE)
	for z:int in SIDE-1:
		for x:int in SIDE-1:
			var a:=z*SIDE+x
			indices.append_array(PackedInt32Array([a,a+1,a+SIDE,a+1,a+SIDE+1,a+SIDE]))

func height(p:Vector2)->float:
	var r:=p.length()
	if r<=11.0:return 0.0
	# Uplift above the landing shelf drops to a basin below the far ridge.
	var rise:=smoothstep(11.,19.,r)
	var ridge:=(2.84+.61*sin(p.x*.38+p.y*.21))*(1.-smoothstep(19.,28.,r))
	var swell:=noise.get_noise_2d(p.x,p.y)*5.1
	var ice:=.46*sin(.19*p.x+.27*p.y)+.29*cos(.38*p.x-.16*p.y)
	# One impact per geological sector. The ejecta cannot reach a sector
	# boundary. Even at negative coordinates, neighbouring samples agree.
	var sector:=Vector2i((p/32.).floor())
	var bits:=hash(Vector3i(sector.x,sector.y,world_seed))
	var center:=Vector2(sector)*32.+Vector2(13.+float(bits&7)*.85,13.+float((bits>>3)&7)*.85)
	var radius:=6.+float((bits>>6)&7)*.40
	if sector==Vector2i(-1,-1):
		center=Vector2(-10,-24)
		radius=6.
	var d:=p.distance_to(center)/radius
	var impact:=.93*(1.-smoothstep(.0,.37,absf(d-.92)))-2.12*(1.-smoothstep(.25,.93,d))
	var y:=rise*(ridge+ice+swell*lerpf(.28,1.,smoothstep(17.,35.,r))+impact)
	# Survey equipment stands on level sockets, independent of the seed.
	var relay:=p.distance_to(Vector2(Walk.SITES[0]))
	var crown:=p.distance_to(Vector2(Walk.SITES[1]))
	y=lerpf(-2.35,y,smoothstep(2.,6.2,relay))
	return lerpf(2.15,y,smoothstep(3.5,10.,crown))

func rebuild(seed_value:int,p:Vector2)->bool:
	var origin:=Vector2i((p/(PITCH*STEP)).round())*STEP
	if tile==origin and seed_value==world_seed:return false
	var reuse:=tile!=Vector2i.MAX and seed_value==world_seed
	world_seed=seed_value
	noise.seed=seed_value
	var offset:=origin-tile if reuse else Vector2i.ZERO
	reuse=reuse and absi(offset.x)<SIDE and absi(offset.y)<SIDE
	# Read the old window in the direction of travel to avoid a second copy.
	for i:int in points.size():
		var ix:=points.size()-1-i if offset.y*SIDE+offset.x<0 else i
		var x:=ix%SIDE
		var z:=floori(float(ix)/SIDE)
		var prev:=ix+offset.y*SIDE+offset.x
		if reuse and x+offset.x>=0 and x+offset.x<SIDE and z+offset.y>=0 and z+offset.y<SIDE:
			points[ix]=points[prev]
			colors[ix]=colors[prev]
			continue
		var q:=Vector2(origin+Vector2i(x-HALF,z-HALF))*PITCH
		var h:=height(q)
		points[ix]=Vector3(q.x,h-.036,q.y)
		var band:=.18*sin(q.x*.48+q.y*.71)+.16*cos(q.y*.87-q.x*.16)
		var tone:=Color("406080").lerp(Color("aecada"),clampf(.47+h*.157+band,.0,1.))
		colors[ix]=tone.lerp(Color("206582"),smoothstep(1.,2.29,-h))
	for i:int in points.size():
		var x:=i%SIDE
		var u:=points[i+int(x<SIDE-1)]-points[i-int(x>0)]
		var v:=points[i+SIDE if i<SIDE*(SIDE-1) else i]-points[i-SIDE if i>=SIDE else i]
		normals[i]=v.cross(u).normalized()
	tile=origin
	builds+=1
	return true

func surface()->ArrayMesh:
	# Scatter low fragments of ejecta on a world-locked six-metre lattice.
	# All facets share the terrain draw. Their roots follow the local slope.
	var vertices:=points.duplicate()
	var shading:=normals.duplicate()
	var shades:=colors.duplicate()
	var faces:=indices.duplicate()
	var start:=(tile-Vector2i(HALF,HALF))
	for z:int in range(posmod(-start.y,3),SIDE,3):
		for x:int in range(posmod(-start.x,3),SIDE,3):
			var ix:=x+z*SIDE
			var p:=points[ix]
			if p.length_squared()<150.:continue
			var bits:=hash(Vector3i(start.x+x,start.y+z,world_seed))
			var r:=.072+.012*float(bits&15)
			var n:=normals[ix]
			var base:=vertices.size()
			var tint:=Color("87e8f0") if bits&16 else Color("213257")
			vertices.append(p+n*r+Vector3(.031,0.,.043))
			shading.append(n)
			shades.append(tint.lightened(.26))
			for j:int in 5:
				var edge:Vector3=FACES[j]
				vertices.append(p+edge.slide(n)*r*1.72-n*.053)
				shading.append((edge+n).normalized())
				shades.append(tint)
				faces.append(base)
				faces.append(base+1+j)
				faces.append(base+1+(j+1)%5)
	var data: Array=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=shading
	data[Mesh.ARRAY_COLOR]=shades
	data[Mesh.ARRAY_INDEX]=faces
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func ground(p:Vector2)->float:
	var q:=p/PITCH-Vector2(tile)+Vector2.ONE*HALF
	var base:=q.floor()
	var i:=int(base.x)+SIDE*int(base.y)
	var f:=q-base
	if f.x+f.y<=1.:
		return points[i].y*(1.-f.x-f.y)+points[i+1].y*f.x+points[i+SIDE].y*f.y+.036
	return points[i+SIDE+1].y*(f.x+f.y-1.)+points[i+SIDE].y*(1.-f.x)+points[i+1].y*(1.-f.y)+.036
