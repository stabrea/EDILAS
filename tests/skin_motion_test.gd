extends SceneTree
## Read back the same indexed geometry, weights, inverse bind poses and
## current bone poses given to the renderer. This runs without a display.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Body = preload("res://pilgrimage3d/hero_skin.gd")
var checks := 0
var errors := 0
var max_flex := 0.0
var min_radius := INF
var weighted := [0,0]
var peak := [0,0]

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors<10: printerr("FAIL skin ",label)

func _point(data: Array,rig: Body,skin: Skin,i: int) -> Vector3:
	var point: Vector3 = data[Mesh.ARRAY_VERTEX][i]
	var result := Vector3.ZERO
	for offset in range(i*4,i*4+4):
		var w: float = data[Mesh.ARRAY_WEIGHTS][offset]
		if w==0.0: continue
		var b: int = data[Mesh.ARRAY_BONES][offset]
		result += (rig.get_bone_global_pose(skin.get_bind_bone(b))*skin.get_bind_pose(b)*point)*w
	return result

func _probe(data: Array,target: int) -> int:
	var best := -1
	var strength := 0.0
	for i in data[Mesh.ARRAY_BONES].size():
		if data[Mesh.ARRAY_BONES][i]!=target: continue
		var w: float = data[Mesh.ARRAY_WEIGHTS][i]
		var front: float = data[Mesh.ARRAY_VERTEX][i/4].z
		if w>strength or (best>=0 and w==strength and front>data[Mesh.ARRAY_VERTEX][best].z):
			best = i/4
			strength = w
	return best

func _check_fit(hero: Hero,detail: bool) -> void:
	var coat := hero._body.get_node("Tunic") as MeshInstance3D
	var rig := coat.get_node(coat.skeleton) as Body
	var skin := coat.skin
	var data := coat.mesh.surface_get_arrays(0)
	var count: int = data[Mesh.ARRAY_VERTEX].size()
	var shared := 0
	check(rig!=null and rig.is_visible_in_tree() and coat.is_visible_in_tree(),"visible skin")
	check(skin.get_bind_count()==rig.get_bone_count(),"each bone bound")
	for b in skin.get_bind_count():
		var rest := rig.get_bone_global_rest(skin.get_bind_bone(b))
		check((rest*skin.get_bind_pose(b)).is_equal_approx(Transform3D.IDENTITY),"bind in spine frame")
	for i in count:
		var total := 0.0
		var live := 0
		for offset in range(i*4,i*4+4):
			var w: float = data[Mesh.ARRAY_WEIGHTS][offset]
			total += w
			if w>0.001: live+=1
		check(absf(total-1.0)<0.0001,"weights sum to one")
		if live>1: shared+=1
	check(shared>220,"multiple influences on moving vertices")
	weighted[int(detail)] = maxi(weighted[int(detail)],shared)
	var tris := 0
	for mesh: MeshInstance3D in hero.find_children("*","MeshInstance3D",true,false):
		tris += mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	peak[int(detail)] = maxi(peak[int(detail)],tris)
	check(tris<=(22000 if detail else 6500),"triangle budget "+str(tris))
	for link in rig._limbs:
		var pivot := _probe(data,link.hinge)
		var muscle := _probe(data,link.muscle)
		check(pivot>=0 and muscle>=0,"both corrective bones influence visible mesh")
		if pivot<0 or muscle<0: continue
		link.lower.rotation = Vector3.ZERO
		rig.sync_pose()
		var neutral := _point(data,rig,skin,muscle)
		var center := rig.get_bone_global_pose(link.hinge).origin
		var radius := center.distance_to(_point(data,rig,skin,pivot))
		link.lower.rotation.x = -2.15 if link.arm else 2.15
		rig.sync_pose()
		var change := neutral.distance_to(_point(data,rig,skin,muscle))
		var retained := center.distance_to(_point(data,rig,skin,pivot))/radius
		max_flex = maxf(max_flex,change)
		min_radius = minf(min_radius,retained)
		check(change>0.004 and change<0.035,"loaded muscle contour "+str(change))
		check(retained>0.88 and retained<1.11,"fold radius retained")
		var socket := rig.global_transform*rig.get_bone_global_pose(link.end)
		check(socket.origin.distance_to(link.tip.global_position)<0.00001,"wrist or ankle on socket")

# Test deformed edges under the hem directly against the first two
# rows of linen panels through a stride, including the rear silhouette.
func _linen_walk(hero: Hero,detail: bool,pace: float) -> void:
	var coat := hero._body.get_node("Tunic") as MeshInstance3D
	var rig := coat.get_node(coat.skeleton) as Body
	var data := coat.mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var rest: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var n := 24 if detail else 12
	var skin := coat.skin
	var edges := PackedInt32Array()
	var thigh := [rig.find_bone("ThighRight"),rig.find_bone("ThighLeft")]
	for i in range(0,indices.size(),3):
		var a := indices[i]
		if rest[a].y<-.20 or data[Mesh.ARRAY_BONES][a*4] not in thigh: continue
		for j in 3:
			var b := indices[i+j]
			var c := indices[i+(j+1)%3]
			if b<c:
				edges.append(b)
				edges.append(c)
	check(not edges.is_empty(),"trouser edges found")
	hero._gait.reset()
	for step in 20:
		var t := step*0.06
		hero.position.z = t*pace
		hero.pose(t,1.0,"walk",0)
		hero.trail_pose(t,1.0,0,0,-1,false)
		rig.sync_pose()
		var posed := {}
		for j in 3*n: posed[j] = _point(data,rig,skin,j)
		for j in edges:
			if not posed.has(j): posed[j] = _point(data,rig,skin,j)
		var crossings := 0
		for j in range(0,edges.size(),2):
			var a: Vector3 = posed[edges[j]]
			var b: Vector3 = posed[edges[j+1]]
			for k in range(0,12*n,3):
				if Geometry3D.segment_intersects_triangle(a,b,posed[indices[k]],posed[indices[k+1]],posed[indices[k+2]])!=null:
					crossings+=1
		check(crossings==0,"linen crossings "+str([pace,step,detail,hero._width,crossings]))
	hero.position.z = 0

func _run() -> void:
	var hero := Hero.new()
	root.add_child(hero)
	for detail: bool in [false,true]:
		for preset in Hero.Appearance.PRESETS.size():
			var look := Hero.Appearance.preset(preset)
			hero.configure(look,detail)
			_check_fit(hero,detail)
			hero.configure(look,detail,true)
			if preset<3:
				_linen_walk(hero,detail,1.55)
				_linen_walk(hero,detail,4.10)
			check(hero._geo.sleepwear and hero._hands[0].is_visible_in_tree(),"sleepwear retains hand")
			for socket: MeshInstance3D in [hero._shoulders[0],hero._elbows[1],hero._thighs[0],hero._knees[1]]:
				check(socket.layers==0,"outer gear removed")
			hero.configure(look,detail)
			check(not hero._geo.sleepwear and hero._shoulders[0].layers!=0,"gear restored")
	var rig := hero._body.get_node("Anatomy") as Body
	hero.pose(3.0,1.0,"attack",0.54)
	hero._elbows[0].rotation.x = -1.72
	await process_frame
	await process_frame
	check(rig.get_bone_pose(rig.find_bone("ElbowRight")).is_equal_approx(hero._elbows[0].transform),"late override sampled")
	hero.free()
	print("Skin ",checks," checks, ",errors," failures, peak blended vertices ",weighted,
		", largest muscle displacement mm ",snappedf(max_flex*1000,0.01),
		", minimum sampled radius fraction ",snappedf(min_radius,0.001),", peak triangles ",peak)
	quit(int(errors>0))
