extends RefCounted
## The picker supplies a snapshot. Choosing a version never replaces a slot.
const Archive = preload("res://core/archive.gd")
const Transfer = preload("res://sync/transfer.gd")
const History = preload("res://sync/history.gd")
const State = preload("res://core/state.gd")
const HERE := {"older":"Newer here", "newer":"Earlier here", "parallel":"Different path",
	"unknown":"Order unknown", "same":"Already here"}
const ORDER := ["same","older","parallel","unknown","newer"]
var _bytes := PackedByteArray()
var _caption := ""
var _trail: Array = []
var _home := ""
var _matches: Array[Dictionary] = []
var _nonce := ""

func clear() -> void:
	_bytes = PackedByteArray()
	_caption = ""
	_trail = []
	_home = ""
	_matches.clear()
	_nonce = ""

static func _summary(data: State) -> String:
	return "%s  ·  Day %d  ·  Ch. %d  ·  Lv. %d  ·  %dg" % [Archive.area_label(data),data.day,data.chapter,data.level,data.gold]

func _visit(db: Archive, home: bool, found: Array[Dictionary]) -> void:
	for i in range(1,Archive.SLOT_COUNT+1):
		if not db.occupied(i):continue
		var saved := db.read_slot(i)
		if not saved or not db.warning.is_empty():continue
		var trail := History.get_trail(saved)
		if trail.is_empty() or trail.back().journey!=_trail.back().journey:continue
		var kind := History.compare(trail,_trail)
		if not HERE.has(kind):continue
		var folder := db._directory.get_file()
		var label := "Record %02d" % i if home else "Copy %s / %02d" % [folder.trim_prefix("sync_branch_").left(6).to_upper(),i]
		found.append({"folder":folder,"slot":i,"digest":db._verified[i],"kind":kind,"local":home,
			"label":label,"summary":_summary(saved),"comparison":Transfer.comparison(trail,_trail,label)})

func _scan() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if _trail.is_empty():return found
	# Use the same checks as the Records shelf. A file can match an import
	# even when the original slot has changed on another path.
	_visit(Archive.new(_home,true),true,found)
	var folders := DirAccess.open("user://")
	if folders:
		for folder: String in folders.get_directories():
			if folder.begins_with("sync_branch_") and folder.is_valid_ascii_identifier() and not folders.is_link(folder):
				_visit(Archive.new(folder,true),false,found)
	found.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		if a.kind!=b.kind:return ORDER.find(a.kind)<ORDER.find(b.kind)
		if a.local!=b.local:return a.local
		if a.folder!=b.folder:return a.folder<b.folder
		return a.slot<b.slot)
	return found

func stage(bytes: PackedByteArray, local: Archive) -> String:
	clear()
	var invalid := "This file isn’t a compatible EDILAS record."
	if bytes.size()<Archive.HEADER+Archive.DIGEST or bytes.size()>Archive.LIMIT:return invalid
	var src := Archive.new("sync_test_reader",true)
	var slot := int(bytes.decode_u16(10))
	if slot<1 or slot>Archive.SLOT_COUNT or not src._envelope(bytes,slot):return invalid
	var state := src._hydrate(bytes,slot)
	if not state:return invalid
	_home = local._directory.get_file()
	_trail = History.get_trail(state)
	_caption = _summary(state)
	_matches = _scan()
	_bytes = bytes.duplicate()
	_nonce = Crypto.new().generate_random_bytes(12).hex_encode()
	return ""

func pending() -> bool:
	return not _bytes.is_empty()

func _already_imported() -> bool:
	return _matches.any(func(m:Dictionary)->bool:return m.kind=="same" and not m.local)

func panel() -> Dictionary:
	var r := State.new()
	var rows: Array[Dictionary] = []
	var body := "No file selected."
	if pending():
		var same: bool = not _matches.is_empty() and _matches[0].kind=="same"
		body = Transfer.tag(_trail) if _matches.is_empty() else str(_matches[0].comparison)
		body += "\nIncoming  ·  "+_caption
		if same:
			body += "\nPlay the saved version without importing again."
		elif not _matches.is_empty():
			body += "\n%s here  ·  %s"%[_matches[0].label,_matches[0].summary]
		if not same:
			rows.append(r.row("confirm_copy:"+_nonce,"Keep a separate copy","Save the file and stay in Records.","book"))
			rows.append(r.row("play_copy:"+_nonce,"Keep and play","Continue from the incoming file. Local progress stays safe.","play"))
		for i in _matches.size():
			var saved := _matches[i]
			rows.append(r.row("play_here:%s:%d"%[_nonce,i],"Play "+saved.label,
				"%s  ·  %s"%[HERE[saved.kind],saved.summary],"play"))
		if same and not _already_imported():
			# A player can still deliberately branch an original record once.
			rows.append(r.row("confirm_copy:"+_nonce,"Keep a separate copy","Start another path from this record.","book"))
	rows.append(r.row("back","Cancel"))
	return {"title":"Compare records","body":body,"rows":rows}

func choose(id: String, local: Archive) -> Dictionary:
	if not pending() or _home!=local._directory.get_file():return {}
	var play := id=="play_copy:"+_nonce
	var save := id=="confirm_copy:"+_nonce
	var selected: Dictionary = {}
	for i in _matches.size():
		if id=="play_here:%s:%d"%[_nonce,i]:
			selected = _matches[i]
			break
	if selected.is_empty() and not (save or play):return {}
	if _scan()!=_matches:
		# The same file might already have arrived through another window.
		clear()
		return {"message":"Saved records changed. Compare the file again."}
	if not selected.is_empty():
		var source := local if selected.local else Archive.new(selected.folder,true)
		var state := source.resume_preview(selected)
		clear()
		if not state or not source.warning.is_empty():
			return {"message":"This record changed. Compare the file again."}
		return {"archive":source,"state":state}
	if _already_imported() or (play and not _matches.is_empty() and _matches[0].kind=="same"):return {}
	var copy := _bytes
	clear()
	var branch := "sync_branch_"+Crypto.new().generate_random_bytes(12).hex_encode()
	var transfer := Transfer.new()
	if not transfer.import_bytes(copy,branch,1):return {"message":transfer.error}
	if play:
		var source := Archive.new(branch,true)
		var state := source.read_slot(1)
		if state and source.warning.is_empty():return {"archive":source,"state":state}
		return {"message":"Saved separately. Check this copy in Transfer records."}
	return {"message":"Saved separately · Open copy "+branch.trim_prefix("sync_branch_").left(6).to_upper()}
