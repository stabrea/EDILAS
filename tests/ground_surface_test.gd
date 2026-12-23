extends SceneTree
## Fixed bends straddle zero so a chunk or sign change cannot move a shore.
const Terrain := preload("res://pilgrimage3d/terrain.gd")
const State := preload("res://core/state.gd")

class Bank extends RefCounted:
	var cells := {}
	var water := {"region":0,"ground":"water","solid":true}
	func tile(p: Vector2i) -> Dictionary:
		return cells.get(p,water)

var bank := Bank.new()
var state := State.new()
var failures := 0
var checks := 0

func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL surface ",label)

func cell(p: Vector2i,kind: int,mask: int) -> PackedColorArray:
	var slab := Terrain.build(bank,state,Rect2i(p,Vector2i.ONE)) as MeshInstance3D
	var data := slab.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var floor_colors := PackedColorArray()
	for i: int in uv.size():
		if int(uv[i].x)==kind:
			expect(int(uv[i].y)==mask,"shore bits at "+str(p)+" "+str(uv[i]))
			floor_colors.append(colors[i])
	expect(floor_colors.size()==4 and slab.mesh.get_surface_count()==1,"one floor quad at "+str(p))
	slab.free()
	return floor_colors

func _initialize() -> void:
	var land := {"region":0,"ground":"grass","solid":true}
	bank.cells[Vector2i.ZERO] = land
	cell(Vector2i.ZERO,Terrain.Kind.GRASS,240)
	for i: int in 4:
		var side: Vector2i = Terrain.DIRECTIONS[i]
		var before: Vector2i = Terrain.DIRECTIONS[(i+3)%4]
		cell(-side,Terrain.Kind.WATER,1<<i)
		cell(-side-before,Terrain.Kind.WATER,1<<(i+4))
	bank.cells[Vector2i.ZERO] = {"region":0,"ground":"road","solid":false}
	bank.cells[Vector2i.RIGHT] = {"region":0,"ground":"hazard","solid":true}
	cell(Vector2i.ZERO,Terrain.Kind.LANE,15|208)
	bank.cells.clear()
	bank.water.depth = 3
	bank.cells[Vector2i.LEFT] = {"region":0,"ground":"water","solid":true,"depth":1}
	var west := cell(Vector2i.LEFT,Terrain.Kind.WATER,0)
	var east := cell(Vector2i.ZERO,Terrain.Kind.WATER,0)
	if west.size()==4 and east.size()==4:
		expect(west[1]==east[0] and west[2]==east[3],"shared depth at both ends of seam")
		expect(absf(east[0].a-2.0/12.0)<0.005 and east[1].a==0.0,"depth reaches the channel")
	var surface := Terrain.build(bank,state,Rect2i(0,0,2,2)) as MeshInstance3D
	var original := surface.mesh
	var dry := surface.get_active_material(0) as ShaderMaterial
	expect(original.surface_get_array_len(0)==16 and original.surface_get_array_index_len(0)==24,"no extra water layers")
	expect(dry.get_shader_parameter("flow")==1.0,"moving water")
	state.mode = "field"
	state.flags.reduced = true
	for sky: String in ["storm","snow"]:
		state.weather = sky
		Terrain.apply_climate({Vector2i.ZERO:surface},state)
		var still := surface.get_active_material(0) as ShaderMaterial
		expect(still.get_shader_parameter("flow")==0.0 and original==surface.mesh,"still "+sky)
		expect(still.get_shader_parameter("rain" if sky=="storm" else "frost")==1.0,"weather "+sky)
		expect(still.get_shader_parameter("fleck")==dry.get_shader_parameter("fleck"),"shared texture "+sky)
	surface.free()
	print("Ground surfaces ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
