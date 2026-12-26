extends SceneTree
## A new Story bag, actual category switches and one exact serving.
const Pack = preload("res://ui/pack_panel.gd")
const Session = preload("res://core/session.gd")
const Folio = preload("res://ui/folio.gd")
const Icons = preload("res://icons/icons.gd")
const Actors = preload("res://actors/actors.gd")
var page:=Folio.new()
var actions:Array[String]=[]
var checks:=0
var failures:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		printerr("FAIL Hearth pack ",label)
		failures+=1

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func settle()->void:
	for i in 6:await process_frame

func tile(id:String)->Button:
	for b:Button in page.rows:
		if b.get_meta("id")==id:return b
	return null

func choose(id:String)->void:
	var b:=tile(id)
	expect(b!=null,"missing "+id)
	if b!=null:b.pressed.emit()

func run()->void:
	var session:=Session.new()
	session.begin(1,1927,0)
	var s:=session.s
	var host:=Control.new()
	host.size=Vector2(1280,720)
	root.add_child(host)
	host.add_child(page)
	page.setup(Icons.new(),Actors.new())
	page.set_touch_mode(true)
	page.selected.connect(func(id:String):actions.append(id))
	# Android's 1280×600 display has a 128 px inset. On a 720-tall
	# canvas that leaves 1382.4 units. Three rows previously alternated
	# between overflowing and fitting each time the bar appeared.
	for screen in [Vector2(1280,600),Vector2(1536,720),Vector2(1371,720),Vector2(1382.4,720),Vector2(1388,720)]:
		host.size=screen
		page.open_panel("craft:bag",session.craft.panel(s,"bag"),1.5)
		await settle()
		var test_pack:=page.book as Pack
		var grid_size:=test_pack.grid.size
		var bar:=test_pack.scroll.get_v_scroll_bar()
		var shown:=bar.visible
		await process_frame
		expect(test_pack.size==screen.floor() and test_pack.grid.size==grid_size and bar.visible==shown,"settled viewport "+str(screen))
		expect(test_pack.rows[0].custom_minimum_size.y>0 and test_pack.grid.columns==4,"stable cell sizing "+str(screen))
		page.close()
	host.size=Vector2(1280,720)
	page.open_panel("craft:bag",session.craft.panel(s,"bag"),1.)
	await settle()
	var pack:=page.book as Pack
	expect(pack.size==host.size,"landscape fills available safe area")
	expect(pack.grid.columns==4,"four items per row")
	for slot:Button in pack.rows:
		if slot.entry.has("category"):
			expect(slot.art!=null and slot.art.resource_path.begins_with("res://art/hearth_pack/") and slot.art.get_size()==Vector2.ONE*448,"mesh render "+str(slot.entry.id))
	var old:=var_to_bytes([s.bag,s.craft,s.hp,s.stamina])
	choose("page:uses:berry")
	expect(pack._facts==PackedInt32Array([4,10,3]) and pack._stats.visible and pack.commit.text=="Eat","nutrition")
	pack.details.pressed.emit()
	expect(pack._detail.visible and pack._extra.visible and not pack._stats.visible,"full berry uses")
	pack.details.pressed.emit()
	expect(not pack._detail.visible and pack._medallion.visible and not pack._extra.visible and actions.is_empty(),"closed details")
	pack.tabs.buttons[3].pressed.emit()
	await settle()
	pack=page.book
	choose("page:uses:wood")
	expect(not pack._stats.visible and not pack._detail.visible,"material summary")
	pack.details.pressed.emit()
	expect(pack._detail.text.contains("Prospector Pick") and pack._detail.text.contains("Iron 0/3"),"ingredient availability")
	pack.commit.pressed.emit()
	expect(actions==["page:uses:wood"],"real recipe route")
	actions.clear()
	expect(old==var_to_bytes([s.bag,s.craft,s.hp,s.stamina]),"inspection never spends")
	page.close()
	expect(s.trade({},{"stew":1,"stew@2":1,"tonic":1}),"test bag")
	page.open_panel("craft:bag",session.craft.panel(s,"bag"),1.)
	await settle()
	pack=page.book
	choose("page:eat:stew")
	expect(pack._caption.text=="Haven root stew" and pack._facts==PackedInt32Array([38,55,15]) and pack._summary.text=="+2 armor for 4 min","stew matches real recipe")
	pack.tabs.buttons[1].pressed.emit()
	await settle()
	pack=page.book
	choose("page:eat:stew@2")
	expect(pack._facts==PackedInt32Array([57,66,23]),"graded serving")
	pack.commit.pressed.emit()
	expect(actions==["eat:stew@2"],"specific graded command")
	expect(session.craft.act(s,actions[0])=="back" and s.count("stew@2")==0 and s.count("stew")==1,"only the chosen serving was used")
	actions.clear()
	page.open_panel("craft:bag",session.craft.panel(s,"bag"),1.)
	await settle()
	pack=page.book
	choose("page:eat:stew")
	expect(pack.commit.text=="Compare","role conflict is visible")
	pack.commit.pressed.emit()
	expect(actions==["page:eat:stew"] and s.count("stew")==1,"confirmation to replace effect")
	choose("page:eat:tonic")
	expect(pack.commit.text=="Drink" and pack._facts==PackedInt32Array([18,5,12]),"tonic label and stats")
	page.close()
	host.queue_free()
	await process_frame
	print("Hearthside pack ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
