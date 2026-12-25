extends SceneTree
## Test the menu with a new controller and a separate save namespace.
const App = preload("res://main.gd")
const Bookmark = preload("res://sync/copy_bookmark.gd")
var failures:=0
var checks:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	create_timer(30).timeout.connect(func()->void:quit(3))
	run.call_deferred()

func check(v:bool,why:String)->void:
	checks+=1
	if not v:
		failures+=1
		printerr("FAIL imported Continue ",why)

func create_game(home:String)->App:
	var g:=App.new()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g._home_archive=App.Archive.new(home,true)
	g._title()
	return g

func run()->void:
	var key:=Crypto.new().generate_random_bytes(12).hex_encode()
	var main:="sync_test_continue_"+key
	var folder:="sync_branch_"+key
	var store:=App.Archive.new(main,true)
	var copy:=App.Archive.new(folder,true)
	var normal:=App.Session.new()
	normal.begin(1,6161,1)
	normal.s.gold=41
	check(store.write(normal.s),"main saved")
	var t:=App.Transfer.new()
	var original:=t.read_record(main,1)
	var source:=App.Session.new()
	source.begin(2,9191,1)
	source.s.gold=102
	check(copy.write(source.s),"branch saved")
	var first:=create_game(main)
	check(first._continue_preview.get("slot",0)==1 and not first._continue_preview.has("folder"),"import does not take over")
	first._action("transfer")
	first._select("open_transfer:"+folder+":2")
	check(first.s and first.s.seed_value==9191,"branch chosen")
	first.s.gold+=8
	check(first.save(false),"branch progress")
	await first.music.shutdown()
	first.queue_free()
	await process_frame
	var second:=create_game(main)
	check(second._continue_preview.get("folder","")==folder and second._continue_preview.location.begins_with("Copy"),"new instance remembers chosen copy")
	second._action("continue")
	check(second.s and second.s.gold==110 and second.archive._directory.ends_with(folder),"direct Continue restores progress")
	check(second.pages.archive==second.archive and second.save(false),"copy save target")
	second._title()
	second._action("records")
	check(second.folio._source_data.rows[0].id=="resume_copy","visible in Records")
	second._select("resume_copy")
	check(second.s and second.s.gold==110,"records shortcut")
	second._title()
	var changed:=copy.read_slot(2)
	changed.gold=111
	check(copy.write(changed),"another client changed branch")
	second._action("continue")
	check(not second.s and second.stack==["root:load"],"stale preview safely rejected")
	second._select("load:1")
	check(second.s and second.s.gold==41,"choosing original works")
	second._title()
	check(not second._continue_preview.has("folder") and second._continue_preview.slot==1,"main reselected")
	check(t.read_record(main,1)==original and copy.read_slot(2).gold==111,"no cross writes")
	for path in ["../slots","sync_branch_../../x","slots","sync_branch_abcd",folder]:
		var f:=FileAccess.open(Bookmark._path(store),FileAccess.WRITE)
		f.store_line(path)
		f.store_line("2")
		f.store_line("0".repeat(32))
		f.close()
		check(Bookmark.preview(store).get("slot",99)==0,"bad pointer ignored")
	check(Bookmark.preview(App.Archive.new("sync_test_other_"+key,true)).is_empty(),"namespace isolation")
	await second.music.shutdown()
	second.queue_free()
	await process_frame
	print("Imported Continue ",checks," checks ",failures," failures")
	quit(int(failures!=0))
