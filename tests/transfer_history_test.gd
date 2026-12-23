extends SceneTree
## Disposable records, with an intentionally blocked write and a stale editor.
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
const History = preload("res://sync/history.gd")
const Pages = preload("res://ui/pages.gd")
const Controls = preload("res://ui/controls.gd")
var n := 0
var fails := 0

func expect(value: bool, label: String) -> void:
	n+=1
	if not value:
		fails+=1
		printerr("FAIL history ",label)

func branch_row(pages: Pages,id: String) -> String:
	for row: Dictionary in pages.make(null,"transfer").rows:
		if row.id==id:return row.detail
	return ""

func _initialize() -> void:
	quit(1)
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		return
	var name := Crypto.new().generate_random_bytes(12).hex_encode()
	var original := "sync_test_original_"+name
	var copy := "sync_branch_"+name
	var reader := Transfer.new()
	var main := Archive.new(original,true)
	var remote := Archive.new(copy,true)
	var game := Session.new()
	var pages := Pages.new()
	pages.controls = Controls.new()
	pages.archive = main
	game.begin(2,1927,1)
	var state := game.s
	var flags := var_to_bytes(state.flags)
	expect(main.write(state),"first save")
	var root_trail := History.get_trail(state)
	expect(root_trail.size()==1 and History.valid(root_trail),"root is recorded")
	expect(var_to_bytes(state.flags)==flags,"live flags do not change")
	var bytes := reader.read_record(original,2)
	expect(bytes==FileAccess.get_file_as_bytes(main._path(2,0)),"exact export")
	expect(reader.import_bytes(bytes,copy,3),"copy to new slot")
	var branch := remote.read_slot(3)
	var entry := "open_transfer:"+copy+":3"
	expect(History.compare(root_trail,History.get_trail(branch))=="same","retargeted copy keeps the revision")
	expect(branch_row(pages,entry).contains("Same copy as Record 02"),"same in transfer sheet")
	expect(remote.write(branch),"resave")
	expect(History.compare(root_trail,History.get_trail(branch))=="same","unchanged contents stay the same")
	var other := Session.new()
	other.begin(2,1927,1)
	var other_db := Archive.new("sync_test_other_"+name,true)
	expect(other_db.write(other.s),"separate file")
	expect(History.compare(root_trail,History.get_trail(other.s))=="unrelated","two identical worlds do not share identity")
	var stale := remote.read_slot(3)
	branch.gold+=3
	var blocked := ProjectSettings.globalize_path(remote._path(3,0)+".writing")
	expect(DirAccess.make_dir_absolute(blocked)==OK,"block staging")
	expect(not remote.write(branch) and History.get_trail(branch)==root_trail,"failed write consumes no revision")
	expect(DirAccess.remove_absolute(blocked)==OK,"release own staging obstruction")
	expect(remote.write(branch),"advance remote")
	expect(not remote.write(stale) and History.get_trail(stale)==root_trail,"stale state cannot advance")
	var child := History.get_trail(remote.read_slot(3))
	expect(History.compare(root_trail,child)=="newer","descendant")
	expect(History.compare(child,root_trail)=="older","ancestor")
	expect(branch_row(pages,entry).contains("Later save than Record 02"),"later in transfer sheet")
	state.gold+=40
	expect(main.write(state),"advance local")
	expect(History.compare(History.get_trail(state),child)=="parallel","recognise divergent saves")
	expect(branch_row(pages,entry).contains("Separate paths"),"show conflict")
	expect(not reader.import_bytes(bytes,copy,2),"no replacement")
	expect(remote.read_slot(3).gold==branch.gold,"other path retained")
	var duplicate := copy+"b"
	expect(reader.import_bytes(bytes,duplicate,1),"players may keep another copy")
	expect(branch_row(pages,"open_transfer:"+duplicate+":1").contains("Earlier save than Record 02"),"different destination older save")
	for i in History.KEEP+2:
		state.gold+=1
		expect(main.write(state),"bounded progress")
	var trimmed := History.get_trail(main.read_slot(2))
	expect(trimmed.size()==History.KEEP,"bounded trail")
	expect(History.compare(trimmed,child)=="unknown","no guesses past retained ancestry")
	expect(branch_row(pages,entry).contains("order unknown"),"unknown on transfer sheet")
	var later := copy+"c"
	expect(reader.import_bytes(reader.read_record(original,2),later,4),"re-export after pruning")
	expect(branch_row(pages,"open_transfer:"+later+":4").contains("Same copy"),"unchanged import after truncation")
	# Simulate a file which predates lineage, then a legacy writer carrying
	# tags through a modification. Neither may look newer by guessing.
	var payload:Dictionary = bytes_to_var(bytes.slice(Archive.HEADER,-Archive.DIGEST))
	payload.flags.erase(History.FIELD)
	var legacy := main._encode(2,1,var_to_bytes(payload))
	var old := copy+"d"
	expect(reader.import_bytes(legacy,old,1),"accept a legacy file")
	var a := History.get_trail(Archive.new(old,true).read_slot(1))
	expect(History.compare(root_trail,a)=="unrelated","legacy cannot claim a tagged world")
	var again := copy+"e"
	expect(reader.import_bytes(legacy,again,2),"same legacy file preserved twice")
	expect(History.compare(a,History.get_trail(Archive.new(again,true).read_slot(2)))=="same","exact old file correspondence")
	payload.flags[History.FIELD]=root_trail
	payload.gold+=1
	var stale_tags := main._encode(2,2,var_to_bytes(payload))
	expect(reader.import_bytes(stale_tags,copy+"f",2),"legacy stale metadata loads")
	expect(History.compare(root_trail,History.get_trail(Archive.new(copy+"f",true).read_slot(2)))=="unrelated","stale metadata cannot assert identical progress")
	var invalid := child.duplicate(true)
	invalid[1].parent=invalid[1].id
	expect(not History.valid(invalid) and History.compare(invalid,child)=="unknown","cycle rejected")
	expect(not History.valid({}) and not History.valid([null]),"bad shape")
	for v in [1,2,3,4,5,6]:
		var version := payload.duplicate(true)
		version.flags.world_generation = v
		expect(main._valid(version,2)==(v<=5),"generation "+str(v))
	for i in Archive.COMPACT_AT+1:
		state.visited[Vector2i(i,-i)] = true
	expect(main.write(state),"compact survey written")
	var compact := reader.read_record(original,2)
	expect(compact.decode_u16(4)==Archive.COMPACT_FORMAT,"compact envelope")
	expect(reader.import_bytes(compact,copy+"g",5),"compact import")
	var imported := Archive.new(copy+"g",true).read_slot(5)
	expect(History.compare(History.get_trail(state),History.get_trail(imported))=="same","compression independent")
	expect(imported.visited==state.visited and imported.flags==state.flags,"all data retained")
	print("History ",n," checks, ",fails," failures")
	quit(1 if fails else 0)
