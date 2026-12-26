extends SceneTree
## Synthetic visits and byte-level archive round trips, with no disk slots.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Pages = preload("res://ui/pages.gd")
const Home = preload("res://journey/homelife.gd")
const Props = preload("res://pilgrimage3d/props.gd")
const Field = preload("res://view/field.gd")
var checks := 0
var failures := 0

func expect(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL home ",msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := Session.new()
	var menu := Pages.new()
	game.begin(1,1927,1)
	var s := game.s
	var vault := Archive.new("test_home",true)
	expect(not Home.available(s) and Home.signature(s)=="","outdoor station unaffected")
	expect(not Home.change(s,"home_decor:quilt:2"),"outdoor change blocked")
	game.move_to("room","home",0,1,Vector2(-4,-2))
	var original := var_to_bytes(s.flags)
	expect(Home.available(s) and Home.quilt(s)==0 and Home.lit(s),"legacy defaults")
	var panel := menu.make(s,"rest")
	Home.decorate(s,panel)
	expect(panel.rows[0].id=="do:sleep" and panel.rows[-1].id=="back","sleep remains first")
	expect(panel.rows.size()==6,"all quilt and lamp choices")
	expect(panel.rows[1].id=="home_decor:lamps:off","switch off available")
	expect(var_to_bytes(s.flags)==original,"opening decorators never writes defaults")
	var immutable := var_to_bytes([s.gold,s.hp,s.max_hp,s.stamina,s.bag,s.blocks,s.craft,s.story,s.elapsed,s.day,s.social])
	var bed := game.world.lookup("bed")
	var lamp := {"art":"lamp","p":Vector2i(-3,-4)}
	var initial := Props.make(bed,"home")
	var signature := Home.signature(s)
	var forms: Array[Mesh] = []
	var triangles := 0
	for i in 3:
		var id := "home_decor:quilt:%d"%i
		if i!=0:
			expect(Home.change(s,id),"set bedding")
			expect(Home.signature(s)!=signature,"invalidate current decoration")
			signature=Home.signature(s)
		expect(not Home.change(s,id),"repeated request does not reset")
		var node := Props.make(bed,"home",s) as MeshInstance3D
		var repeat_node := Props.make(bed,"home",s) as MeshInstance3D
		var mesh := node.mesh
		expect(i!=0 or mesh==initial.mesh,"original quilt preserved")
		expect(not mesh in forms,"independent bed geometry")
		forms.append(mesh)
		expect(mesh==repeat_node.mesh,"shared cached bedding")
		expect(mesh.get_surface_count()==1 and node.get_child_count()==0,"one draw surface")
		var data: Array = mesh.surface_get_arrays(0)
		var count: int = data[Mesh.ARRAY_INDEX].size()/3
		triangles = maxi(triangles,count)
		expect(count<2900,"geometry budget")
		for vertex: Vector3 in data[Mesh.ARRAY_VERTEX]:
			if not vertex.is_finite():
				expect(false,"nonfinite bedding")
				break
		node.free()
		repeat_node.free()
	initial.free()
	var bright := Props.make(lamp,"home",s)
	expect(bright.has_node("Glow"),"lit lamp has glowing glass")
	expect(Home.change(s,"home_decor:lamps:off") and not Home.lit(s) and Home.signature(s)!=signature,"dark lamp change")
	expect(not Home.change(s,"home_decor:lamps:off"),"stale click does not relight")
	var dim := Props.make(lamp,"home",s)
	expect(not dim.has_node("Glow") and dim.mesh!=bright.mesh,"dark glass with no glow")
	bright.free()
	dim.free()
	expect(var_to_bytes([s.gold,s.hp,s.max_hp,s.stamina,s.bag,s.blocks,s.craft,s.story,s.elapsed,s.day,s.social])==immutable,"cosmetics independent of simulation")
	var flags := s.flags.duplicate(true)
	for malformed: String in ["","quilt:1","home_decor:quilt:-1","home_decor:quilt:3","home_decor:quilt:1:0","home_decor:lamps:toggle"]:
		expect(not Home.change(s,malformed) and s.flags==flags,"reject "+malformed)
	var data := {}
	for key: String in vault._types:
		data[key] = s.get(key)
	var encoded := vault._encode(1,1,var_to_bytes(data))
	expect(vault._envelope(encoded,1) and not vault._envelope(encoded,2),"slot-specific envelope")
	var reopened := vault._hydrate(encoded,1)
	expect(reopened!=null and Home.quilt(reopened)==2 and not Home.lit(reopened),"persisted ensemble")
	game.begin(2,1931,1)
	game.move_to("room","home",0,1,Vector2(-4,-2))
	expect(Home.lit(game.s) and Home.quilt(game.s)==0,"other slot defaults")
	game.s.flags[Home.QUILT] = "missing"
	game.s.flags[Home.LAMPS] = -1
	expect(Home.lit(game.s) and Home.quilt(game.s)==0,"malformed optional fields")
	if reopened:
		game.restore(reopened)
		game.s.hp = 19.0
		game.s.minute = 1234
		game.rest()
		expect(game.s.minute==420 and game.s.hp==game.s.max_hp and Home.quilt(game.s)==2 and not Home.lit(game.s),"sleep still heals and preserves preferences")
		game.s.pos = Vector2(4,-2)
		expect(not Home.available(game.s) and not Home.change(game.s,"home_decor:lamps:on"),"no remote changes")
		game.s.pos = Vector2(0,-3)
		expect(Home.available(game.s),"hearth in range")
		game.move_to("room","tavern",0)
		expect(Home.lit(game.s) and Home.signature(game.s)=="","tavern uses its own lamps")
		game.move_to("room","home",0,1,Vector2(-4,-2))
		expect(not Home.lit(game.s) and Home.change(game.s,"home_decor:lamps:on"),"home switches on again")
		await scene_check(game)
	print("Homelife ",checks," checks ",failures," failures. Largest bed ",triangles," triangles")
	quit(1 if failures else 0)

func scene_check(game: Session) -> void:
	var field := Field.new()
	field.use_3d = true
	field.bedside = true
	field.interaction_center = root.get_visible_rect().size*Vector2(.23,.5)
	root.add_child(field)
	field.bind(game.world,null,game.combat,game.craft,game.puzzle,game.cache_collected)
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	await process_frame
	var volume := field._scene
	var key := Vector2i(-3,-4)
	var b := volume._objects["bed"].node as MeshInstance3D
	var midnight := b.mesh
	expect(volume._objects[key].node.has_node("Glow"),"lit glass in actual room")
	var landing:=preload("res://pilgrimage3d/home_loft.gd").height(key) if game.s.flags.get("southbank",false) else 0.
	expect(is_equal_approx(volume._objects[key].node.position.y,landing),"lamp stands on the landing")
	var light := Vector3(-3,1.45+landing,-4)
	expect(volume._warm.has(light),"lamp casts local light")
	expect(field.project(Vector2(-5,-3)).x<root.get_visible_rect().size.x*.46,"quilt on visible side")
	var before := game.s.elapsed
	Home.change(game.s,"home_decor:lamps:off")
	Home.change(game.s,"home_decor:quilt:1")
	field.refresh(game.s,{},"",Vector2i.ZERO,true,false)
	await process_frame
	expect(game.s.elapsed==before,"room updates in paused frame")
	expect(volume._objects.bed.node.mesh!=midnight,"bed restyled on the spot")
	expect(not volume._objects[key].node.has_node("Glow"),"glass switched off in room")
	expect(not volume._warm.has(light),"world lamp switched off")
	expect(volume._objects.hearth.node.has_node("Hearthlight"),"fireplace remains on")
	Home.change(game.s,"home_decor:lamps:on")
	field.refresh(game.s,{},"",Vector2i.ZERO,true,true)
	await process_frame
	expect(volume._warm.has(light) and volume._objects[key].node.has_node("Glow"),"reduced motion relight")
	field.queue_free()
	await process_frame
