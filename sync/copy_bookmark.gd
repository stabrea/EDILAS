extends RefCounted
## A local pointer to the imported journey the player actually chose.
## The exported bytes never carry this preference. No slot is replaced.
const Archive = preload("res://core/archive.gd")
const History = preload("res://sync/history.gd")
const State = preload("res://core/state.gd")
const PICK := {"location":"Choose a record","slot":0}
const PREFIX := "sync_branch_"

static func _path(home:Archive)->String:
	return "user://last_copy_"+home._directory.get_file()+".cfg"

static func _folder_ok(folder:String)->bool:
	var tail:=folder.trim_prefix(PREFIX)
	return folder.begins_with(PREFIX) and tail.length()==24 and tail.is_valid_hex_number(false) and folder.is_valid_ascii_identifier()

static func choose(home:Archive,active:Archive,state:State)->void:
	if not home or not active or not state:return
	var file:=_path(home)
	if active==home:
		if FileAccess.file_exists(file):DirAccess.remove_absolute(file)
		return
	var name:=active._directory.get_file()
	var trail:=History.get_trail(state)
	if not _folder_ok(name) or trail.is_empty():return
	var tmp:=file+".writing"
	var output:=FileAccess.open(tmp,FileAccess.WRITE)
	if not output:return
	output.store_line(name)
	output.store_line(str(state.slot))
	output.store_line(str(trail.back().journey))
	output.flush()
	var complete:=output.get_error()==OK
	output.close()
	if complete:DirAccess.rename_absolute(tmp,file)

static func preview(home:Archive)->Dictionary:
	if not home:return {}
	var file:=_path(home)
	if not FileAccess.file_exists(file):return {}
	var input:=FileAccess.open(file,FileAccess.READ)
	if not input or input.get_length()>480:return PICK.duplicate()
	var folder:=input.get_line()
	var number:=input.get_line()
	var journey:=input.get_line()
	input.close()
	var slot:=number.to_int()
	if not _folder_ok(folder) or str(slot)!=number or slot<1 or slot>Archive.SLOT_COUNT or journey.length()!=32:
		return PICK.duplicate()
	var db:=Archive.new(folder,true)
	var state:=db.read_slot(slot)
	var trail:=History.get_trail(state)
	if not state or not db.warning.is_empty() or trail.is_empty() or trail.back().journey!=journey:return PICK.duplicate()
	return {"slot":slot,"location":"Copy · "+Archive.area_label(state,false),"folder":folder,"digest":db._verified[slot]}

static func open(home:Archive,shown:Dictionary)->Archive:
	var fresh:=preview(home)
	if not fresh.has("folder") or fresh!=shown:return null
	return Archive.new(fresh.folder,true)
