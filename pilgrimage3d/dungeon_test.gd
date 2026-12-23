extends SceneTree
## Exercise live puzzle signals without reading player data.
const Props = preload("res://pilgrimage3d/dungeon.gd")
const State = preload("res://core/state.gd")
const Rooms = preload("res://world/rooms.gd")
const World = preload("res://world/world.gd")
const Puzzle = preload("res://world/puzzles.gd")
var checks := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	var s := State.new()
	var puzzle := Puzzle.new()
	s.mode = "dungeon"
	s.flags = {"mine_ruleset":1,"ritual":true}
	s.difficulty = 0
	var mine := World.new()
	s.place = "dungeon0"
	for floor_no in range(1,6):
		s.floor_no = floor_no
		mine.configure(s)
		var before := hash(mine.interior.cells)
		var details := Props.dressing(mine,s)
		check(details.get_child_count()==2,"batched mining equipment")
		check(before==hash(mine.interior.cells),"railway preserves existing collision")
		details.free()
	for region in 7:
		s.region = region
		s.place = "dungeon%d"%region
		for i in range(1,6):
			s.floor_no = i
			for a: Dictionary in Rooms.new(s).anchors:
				s.flags.erase(puzzle._key(s))
				var node := Props.make(a,s)
				check(node.get_child_count()>0,"mesh missing "+a.id)
				Props.sync(node,a,s,Vector3.ZERO,0.0)
				match a.kind:
					"shrine": check(node.get_node("Sealed").visible,"closed shrine")
					"stairs": check(node.get_node("Seal").visible,"barred passage")
					"treasure": check(node.get_node("Lock").visible,"closed coffer")
					"mine_station":
						if i==2: check(node.get_node("Blocked").visible,"closed valve")
						if i==3: check(not node.get_node("Fluid1").visible,"empty vat")
				s.elapsed += 0.65
				s.flags[puzzle._key(s)+"/rule"] = puzzle._rule(s)
				s.flags[puzzle._key(s)] = puzzle._goal(puzzle._rule(s),puzzle._number(s))
				s.claimed["%s:%d:0"%[s.place,i]] = true
				Props.sync(node,a,s,Vector3.ONE,0.61)
				match a.kind:
					"shrine": check(node.get_node("Awake").visible,"woken shrine")
					"stairs": check(node.get_node("Portal").visible,"awake passage")
					"treasure": check(not node.get_node("Lock").visible,"claimed coffer")
					"mine_station":
						if i==2: check(node.get_node("Flow").visible,"live flow")
						if i==3: check(node.get_node("Fluid1").visible,"full vat")
				s.claimed.clear()
				node.free()
	for kind: String in ["gate","ruin","rift","dungeon","shadow","exit"]:
		for region in 7:
			var a := {"kind":kind,"id":kind+str(region) if kind!="exit" else "shadow_exit","region":region}
			s.unlocked = 0
			s.flags.reduced = false
			var node := Props.make(a,s)
			var surfaces := node.find_children("*","GeometryInstance3D",true,false)
			check(surfaces.size()>0,"outdoor mesh "+kind)
			s.unlocked = 7
			s.flags.reduced = true
			Props.sync(node,a,s,Vector3.ZERO,0)
			check(surfaces==node.find_children("*","GeometryInstance3D",true,false),"preserve cutaway surfaces "+kind)
			if kind in ["gate","shadow","rift","exit"]:
				var veil := node.find_child("Veil",true,false) as MeshInstance3D
				check(veil!=null and veil.material_override.get_shader_parameter("motion")==0.0,"still portal "+kind)
			node.free()
	print("Dungeon landmarks ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
