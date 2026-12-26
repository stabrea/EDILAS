extends SceneTree
const Session = preload("res://core/session.gd")
const Water = preload("res://journey/waterworks.gd")
const Archive = preload("res://core/archive.gd")
const Home = preload("res://craft/home.gd")
var game := Session.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL irrigation ",label)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	game.begin(1,1927,1)
	var s := game.s
	s.weather = "clear"
	var p := Vector2i(-6,7)
	var q := p+Vector2i.RIGHT
	var r := p+Vector2i.UP
	s.pos=Vector2(p)+Vector2.DOWN
	for cell: Vector2i in [p,q,r]:
		s.blocks[cell]=["garden"]
		s.craft.plots[cell]={"stage":1,"wet":false,"crop":"carrot","growth":0}
	Home.garden(s,p,"water")
	check(s.craft.plots[p].wet,"starter can works before the quest")
	var archive := Archive.new("test_irrigation",true)
	check(archive.write(s),"watering checkpoint")
	var restored := archive.read_slot(1)
	if restored==null:quit(1);return
	game.restore(restored)
	s=game.s
	Home.garden(s,q,"water")
	check(not s.craft.plots[q].wet,"starter fill spent across plots and saves")
	s.pos=Vector2(3,2)
	game.interact(game.world.lookup("well"))
	game.water.act(s,"pail:draw:0")
	game.water.act(s,"pail:sip:1")
	check(Water.amount(s)==7,"sip")
	Home.garden(s,q,"water")
	check(Water.amount(s)==7 and not s.craft.plots[q].wet,"remote denied")
	s.pos=Vector2(p)+Vector2.DOWN
	Home.garden(s,p,"water")
	check(Water.amount(s)==7,"wet plot does not empty the pail")
	var panel := game.craft.panel(s,"at:-5:7")
	check(panel.rows.any(func(row:Dictionary)->bool:return row.id.begins_with("water:") and row.detail.contains("7")),"show pail cost")
	Home.garden(s,q,"water")
	check(s.craft.plots[q].wet and Water.stage(s)==Water.EMPTY and Water.amount(s)==0,"single partial pail applied")
	Home.garden(s,r,"water")
	check(not s.craft.plots[r].wet,"no double spending")
	game.move_to("room","home",0,1,Vector2(-4,-2))
	game.water.act(s,"pail:pour:2")
	check(Water.stage(s)==Water.EMPTY and Water._record(s).rev==3,"no stale washbasin transfer")
	game.move_to("field","",0,1,Vector2(p)+Vector2.DOWN)
	s.flags[Water.LEDGER]={"step":Water.BASIN,"day":1,"rev":5,"ladles":7}
	s.blocks[r]=["garden","roof"]
	Home.garden(s,r,"water")
	check(not s.craft.plots[r].wet and Water.amount(s)==7,"cannot drain remote bowl")
	s.weather="rain"
	s.day+=1
	Home.day(s)
	check(not s.craft.plots[r].wet,"rain blocked by roof")
	Home.garden(s,r,"water")
	check(s.craft.plots[r].wet and Water.amount(s)==7,"rain replenishes garden can, no theft")
	s.craft.plots[r].wet=false
	Home.day(s)
	Home.garden(s,r,"water")
	check(not s.craft.plots[r].wet,"no second catch on same day")
	s.tile_fn=func(cell:Vector2i)->Dictionary:return {"ground":"water" if cell==r+Vector2i.RIGHT else "grass"}
	Home.garden(s,r,"water")
	check(s.craft.plots[r].wet and Water.amount(s)==7,"river irrigation at edge")
	print("Irrigation ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
