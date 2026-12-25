extends SceneTree
## A synthetic Android-style export against a related Mac slot. No native dialogs.
const App=preload("res://main.gd")
const Review=preload("res://sync/record_review.gd")
var checks:=0
var errors:=0
var game:=App.new()

func _initialize() -> void:
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		quit(2)
		return
	create_timer(18.0).timeout.connect(func()->void:quit(2))
	run.call_deferred()

func expect(value:bool,why:String) -> void:
	checks+=1
	if not value:
		errors+=1
		printerr("FAIL compare ",why)

func branches() -> Array:
	return Array(DirAccess.open("user://").get_directories()).filter(func(d:String)->bool:return d.begins_with("sync_branch_"))

func run()->void:
	game.testing=true
	root.add_child(game)
	await process_frame
	var key:="sync_test_journey_"+Crypto.new().generate_random_bytes(8).hex_encode()
	var db:=App.Archive.new(key,true)
	var sim:=App.Session.new()
	sim.begin(2,61877,1)
	sim.s.gold=146
	expect(db.write(sim.s),"synthetic save")
	var transfer:=App.Transfer.new()
	var data:=transfer.read_record(key,2)
	var file:=ProjectSettings.globalize_path("user://"+key+"/EDILAS-pilgrimage.edilas")
	var out:=FileAccess.open(file,FileAccess.WRITE)
	out.store_buffer(data)
	out.close()
	sim.s.gold=205
	expect(db.write(sim.s),"local progress")
	var bytes:=transfer.read_record(key,2)
	var before:=branches()
	game._home_archive=db
	game.archive=db
	game.pages.archive=db
	game._title()
	game._action("transfer")
	expect(game.pages.make(null,"transfer").rows.any(func(row):return row.id=="single_file"),"desktop offers a file")
	for invalid:String in ["relative.edilas","res://fake.edilas",file+".bak",file+".missing.edilas"]:
		game._transfer_mode="single_file"
		game._transfer_file_selected(invalid)
		expect(not game._file_review.pending() and branches()==before,"bad selection")
	game._transfer_mode="single_file"
	game._transfer_dialog_cancelled()
	game._transfer_file_selected(file)
	expect(not game._file_review.pending(),"late result after cancellation")
	var review:=Review.new()
	var broken:=data.duplicate()
	broken[broken.size()-1]^=1
	for invalid:PackedByteArray in [PackedByteArray(),broken,data.slice(0,75)]:
		expect(review.stage(invalid,db)!="" and not review.pending(),"invalid bytes never staged")
	game._transfer_mode="single_file"
	game._transfer_file_selected(file)
	await process_frame
	var desc:=game._file_review.panel()
	expect(desc.body.contains("Earlier save than Record 02") and desc.body.contains("146g") and desc.body.contains("205g"),"both progress summaries")
	expect(game.stack.back()=="root:review_file" and branches()==before and transfer.read_record(key,2)==bytes,"preview is read-only")
	var stale:String=desc.rows[0].id
	game._back()
	expect(not game._file_review.pending() and branches()==before,"cancel clears preview")
	game._transfer_mode="single_file"
	game._transfer_file_selected(file)
	await process_frame
	var action:String=game._file_review.panel().rows[0].id
	game._select(stale)
	expect(branches()==before and game._file_review.pending(),"stale confirmation")
	# A file swap while reading the panel must not change the bytes approved.
	out=FileAccess.open(file,FileAccess.WRITE)
	out.store_buffer(broken)
	out.close()
	game._select(action)
	var after:=branches()
	expect(after.size()==before.size()+1 and game.stack.back()=="root:transfer","one new branch")
	game._select(action)
	expect(branches().size()==after.size() and transfer.read_record(key,2)==bytes,"no duplicate or overwrite")
	for d:String in after:
		if before.has(d):continue
		var copied:=App.Archive.new(d,true).read_slot(1)
		expect(copied!=null and copied.gold==146 and copied.seed_value==61877,"exact approved snapshot reopens")
	expect(FileAccess.get_file_as_bytes(file)==broken,"source file untouched")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Record review ",checks," checks, ",errors," failures")
	quit(int(errors>0))
