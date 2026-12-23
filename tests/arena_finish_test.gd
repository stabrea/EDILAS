extends SceneTree
## Exercise the real static sets, floor support and reduced-motion path without a save.
const Stage = preload("res://pilgrimage3d/arena_scenery.gd")
const Patterns = preload("res://arena/patterns.gd")
const FINISH := {
	"marcus":0, "steel":0, "grimm":0, "wanderer":0, "harvest":0,
	"slime":1, "blight":1, "stone":1, "herald":1,
	"wyrm":2, "kraken":3, "sovereign":4, "source":4
}
var checks := 0
var failures := 0
var peak_triangles := 0
var grain: Texture2D
var tints := {}

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL arena finish ",what)

func _lights(stage: Stage, id: String) -> void:
	var sun := stage.get_node("LateSun") as DirectionalLight3D
	var rim := stage.get_node("Rim") as DirectionalLight3D
	expect(sun.shadow_enabled and not rim.shadow_enabled, id+" single shadow pass")
	expect(sun.light_energy > 0 and rim.light_energy > 0 and sun.basis.z.dot(rim.basis.z)<0.65, id+" directional separation")
	if id in Stage.COURT:
		expect(sun.light_color.r>sun.light_color.b and rim.light_color.b>rim.light_color.r, id+" warm sun and cool rim")
	var lamps := stage.find_children("*","OmniLight3D",true,false)
	expect(not lamps.is_empty() and lamps.size()<=6, id+" bounded lamp count")
	stage.animate(0.8,1,true)
	var levels: Array[float] = []
	for lamp: OmniLight3D in lamps:
		levels.append(lamp.light_energy)
	stage.animate(2.1,1,true)
	for i: int in lamps.size():
		expect(is_equal_approx(levels[i],lamps[i].light_energy), id+" no reduced-motion flicker")

func _surface(body: MeshInstance3D, id: String) -> void:
	var stone := body.material_override as ShaderMaterial
	expect(stone!=null and stone.shader!=null,id+" surface shader")
	if not stone: return
	var tex := stone.get_shader_parameter("field") as Texture2D
	if not grain: grain=tex
	expect(tex!=null and tex==grain, id+" shared grain")
	expect(stone.get_shader_parameter("finish")==FINISH[id], id+" regional surface")
	var tint: Variant = stone.get_shader_parameter("ember_tint")
	expect(tint!=null,id+" glow color")
	if tint!=null: tints[tint]=true
	var contact := stone.get_shader_parameter("hollows") as Texture2D
	expect(contact!=null and contact.get_size()==Vector2(Stage.MASK_SIZE), id+" one contact mask")
	if contact:
		var shade := contact.get_image()
		var clear := true
		var grounded := false
		for x in range(36,252):
			for y in range(40,57):
				if shade.get_pixel(x,y).r>0.01: clear=false
			for y in range(9,34):
				if shade.get_pixel(x,y).r>0.50:
					grounded=true
					break
		expect(grounded and clear, id+" anchored props, unobstructed centre")
	var data := body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var missing: Array[Vector3] = []
	for x: float in [0.04,0.5,0.96]:
		for z: float in [-0.73,0.0,0.73]:
			missing.append(Vector3(Stage.MID*2*x,0.055,z))
	var flat := 0
	var bevel := 0
	for i in range(0,indices.size(),3):
		var a := indices[i]
		if absf(points[a].y)>0.08: continue
		if normals[a].y>0.99:
			flat+=1
			for j in range(missing.size()-1,-1,-1):
				var hit: Variant = Geometry3D.ray_intersects_triangle(missing[j],Vector3.DOWN,points[a],points[indices[i+1]],points[indices[i+2]])
				if hit!=null and hit.y>=-0.08: missing.remove_at(j)
		elif normals[a].y>0.1 and absf(points[a].z)<2.0:
			bevel+=1
	expect(flat>400, id+" floor normals")
	expect(missing.is_empty(), id+" unsupported feet "+str(missing))
	if id!="wyrm":
		expect(bevel>100, id+" relieved paving edges")

func _initialize() -> void:
	for id: String in Patterns.FOES:
		var stage := Stage.new()
		stage.configure(id)
		var parts := stage.find_children("*","MeshInstance3D",true,false)
		_lights(stage,id)
		_surface(stage.get_node("Masonry"),id)
		stage.animate(2.9,1,false)
		stage.sync_terrain({"id":id,"phase":1,"duel":id in Patterns.DUELS,"erased":0})
		expect(parts==stage.find_children("*","MeshInstance3D",true,false), id+" reuses scenery")
		var surfaces := 0
		var triangles := 0
		for part: MeshInstance3D in parts:
			surfaces+=part.mesh.get_surface_count()
			for surface in part.mesh.get_surface_count():
				triangles+=part.mesh.surface_get_array_index_len(surface)/3
		peak_triangles=maxi(peak_triangles,triangles)
		expect(surfaces<=8 and triangles>0 and triangles<=27000,id+" scenery budget "+str(triangles))
		stage.free()
	expect(tints.size()>=5,"distinct arena palettes")
	print("Arena finishes ",Patterns.FOES.size()," scenes, peak ",peak_triangles," triangles, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
