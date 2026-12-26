extends SceneTree

const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Build = preload("res://craft/building.gd")
const Art = preload("res://pilgrimage3d/blockart.gd")
const P := Vector2i(-6,7)
const WALL := "at:-6:7"
var g := Session.new()
var checks := 0
var failed := 0

func check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL masonry ",reason," ",g.s.messages.slice(-2))
		failed += 1

func choose(page: String, prefix: String) -> String:
	for row: Dictionary in g.craft.panel(g.s,page).rows:
		if row.id.begins_with(prefix):
			g.craft.act(g.s,row.id)
			return row.id
	check(false,"missing action "+prefix)
	return ""

func mesh() -> Mesh:
	var block := Art.make(g.s,P)
	var wall: Mesh = block.get_node("Wall").get_child(0).mesh
	block.free()
	return wall

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	g.begin(1,1927,1)
	var s := g.s
	var archive := Archive.new("test_masonry_"+str(OS.get_process_id()),true)
	s.pos = Vector2(P)+Vector2.DOWN
	check(g.craft.place_block(s,P,"wall"),"frame")
	var found := false
	for target: Dictionary in g.candidates():
		if target.kind == "block" and target.p == P:
			found = g.interact(target) == "go:craft:"+WALL
	check(found,"interaction opens wall")
	var first := mesh()
	var before := s.bag.duplicate()
	choose(WALL,"mason:bed:")
	check(s.bag == before and Build.brick_count(s,P) == -1,"missing mortar")
	choose("recipe:mortar","make:mortar:1:")
	check(s.count("mortar")==1 and s.count("herb")==before.herb-1 and s.count("stone")==before.stone-1,"mix mortar")
	choose(WALL,"mason:bed:")
	check(mesh()!=first and Build.brick_count(s,P)==0 and s.count("mortar")==0,"mortar bed")
	choose(WALL,"mason:finish:")
	check(Build.brick_count(s,P)==0,"missing bricks")
	s.pos=Vector2(7,-1)
	before=s.bag.duplicate()
	choose("recipe:fired_brick","make:fired_brick:1:")
	check(s.count("wood")==before.wood-1 and s.count("stone")==before.stone-3 and s.count("fired_brick")==0,"kiln cost")
	g.craft.tick(s,12.0)
	choose("recipes:furnace","claim:furnace")
	check(s.count("fired_brick")==42,"collect a firing")
	Build.finish_wall(s,P,"brick",s.craft.serial)
	check(s.count("fired_brick")==42,"remote laying rejected")
	s.pos=Vector2(P)+Vector2.DOWN
	var initial := Art.signature(s,P)
	var bed := mesh()
	var action := choose(WALL,"mason:brick:")
	g.craft.act(s,action)
	check(s.count("fired_brick")==41 and Build.brick_count(s,P)==1,"stale order spends once")
	check(initial!=Art.signature(s,P) and mesh().get_faces().size()>bed.get_faces().size(),"individual brick geometry")
	choose(WALL,"mason:course:")
	check(Build.brick_count(s,P)==3,"first row")
	choose(WALL,"mason:course:")
	check(Build.brick_count(s,P)==7,"staggered row")
	check(archive.write(s),"save partial wall "+archive.error)
	var restored := archive.read_slot(1)
	if not restored:
		printerr("FAIL partial save ",archive.error)
		quit(1)
		return
	g.restore(restored)
	s=g.s
	check(Build.brick_count(s,P)==7 and s.count("fired_brick")==35,"restored balance")
	choose(WALL,"mason:finish:")
	check(Build.brick_count(s,P)==42 and s.count("fired_brick")==0 and s.blocked(P),"complete and solid")
	var bare := mesh()
	before=s.bag.duplicate()
	choose(WALL,"mason:sage:")
	var painted := mesh()
	check(painted==mesh() and bare!=painted and painted.get_faces()==bare.get_faces(),"reuse painted geometry")
	check(painted.surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=bare.surface_get_arrays(0)[Mesh.ARRAY_COLOR],"paint changes colors")
	check(s.count("herb")==before.herb-1 and Build.wash(s,P)=="sage","herb cost")
	Build.finish_wall(s,P,"sage",s.craft.serial)
	check(s.count("herb")==before.herb-1,"same paint never spends twice")
	choose(WALL,"mason:rose:")
	check(s.count("berry")==before.berry-1 and Build.wash(s,P)=="rose","repaint")
	check(g.craft.place_block(s,P,"roof") and g.craft.place_block(s,P,"remove"),"roof still works")
	check(archive.write(s),"save finished wall")
	restored=archive.read_slot(1)
	check(restored!=null and Art.signature(restored,P)==Art.signature(s,P),"restored paint")
	check(g.craft.place_block(s,P,"remove"),"salvage")
	check(s.count("fired_brick")==42 and s.count("mortar")==1 and s.count("berry")==before.berry-1,"return materials once, pigment spent")
	check(g.craft.place_block(s,P,"wall") and mesh()==first and Build.wash(s,P)=="","fresh frame")
	choose(WALL,"mason:bed:")
	var last := mesh().get_faces().size()
	for step in Build.BRICKS:
		choose(WALL,"mason:brick:")
		var faces := mesh().get_faces().size()
		check(faces>last and s.count("fired_brick")==Build.BRICKS-step-1,"single step "+str(step+1))
		last=faces
	check(mesh()==bare,"manual and bulk layouts match")
	check(s.trade({},{"stone":1}),"chalk")
	choose(WALL,"mason:chalk:")
	check(Build.wash(s,P)=="chalk" and s.count("stone")==0,"white finish")
	check(g.craft.undo(s) and s.count("mortar")==1 and s.count("fired_brick")==42 and Build.wash(s,P)=="","undo fully laid wall")
	print("Masonry ",checks," checks, ",failed," failures")
	quit(int(failed>0))
