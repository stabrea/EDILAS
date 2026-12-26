extends RefCounted
## Opt-in local export and import to a fresh, separate branch.
## Transfer metadata is advisory. Every successful import is a separate copy.
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const History = preload("res://sync/history.gd")
var error := ""

func _name_ok(name: String, prefix: String) -> bool:
	return name.begins_with(prefix) and name.length() > prefix.length() and name.length() <= 96 and name.is_valid_ascii_identifier()

func read_record(source_folder: String, slot: int) -> PackedByteArray:
	error = ""
	if not (source_folder == "slots" or _name_ok(source_folder,"sync_test_") or _name_ok(source_folder,"sync_branch_")) or slot < 1 or slot > Archive.SLOT_COUNT:
		error = "Choose a valid source slot."
		return PackedByteArray()
	var db := Archive.new(source_folder,true)
	var record: Dictionary = db._current(slot)
	if not db.error.is_empty() or record.is_empty():
		error = "Source record unavailable or invalid: " + db.error
		return PackedByteArray()
	if not db.warning.is_empty():
		error = "Source has a damaged generation. Resolve recovery before export."
		return PackedByteArray()
	var bytes: PackedByteArray = db._bytes(db._path(slot,int(record.copy)))
	if not db.error.is_empty() or not db._envelope(bytes,slot) or db._hydrate(bytes,slot) == null or bytes.slice(-Archive.DIGEST) != record.digest:
		error = "Source changed or failed validation."
		return PackedByteArray()
	return bytes

func export_record(source_folder: String, slot: int, output_folder: String) -> bool:
	if not output_folder.is_absolute_path() or output_folder.simplify_path() != output_folder:
		error = "Choose a new absolute output folder."
		return false
	var bytes := read_record(source_folder,slot)
	if bytes.is_empty():
		return false
	var dir := output_folder
	if DirAccess.make_dir_absolute(dir) != OK:
		error = "Output folder exists or cannot be created."
		return false
	var path := dir.path_join("pilgrimage.edilas")
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file == null:
		error = "Cannot write export."
		return false
	var wrote := file.store_buffer(bytes)
	file.flush()
	var ok := wrote and file.get_error() == OK
	file.close()
	if not ok or FileAccess.get_file_as_bytes(path) != bytes:
		error = "Export verification failed."
		return false
	return true

func read_export(input_folder: String) -> PackedByteArray:
	error = ""
	if not input_folder.is_absolute_path() or input_folder.simplify_path()!=input_folder:
		error = "Choose an exported folder."
		return PackedByteArray()
	var source := Archive.new("sync_test_reader",true)
	var bytes := source._bytes(input_folder.path_join("pilgrimage.edilas"))
	if not source.error.is_empty() or bytes.size()<Archive.HEADER+Archive.DIGEST:
		error = "Export cannot be read."
		return PackedByteArray()
	return bytes

func import_record(input_folder: String, destination_folder: String, destination_slot: int) -> bool:
	if not (_name_ok(destination_folder,"sync_test_") or _name_ok(destination_folder,"sync_branch_")) or destination_slot < 1 or destination_slot > Archive.SLOT_COUNT:
		error = "Choose a new branch with a valid slot."
		return false
	var bytes := read_export(input_folder)
	return not bytes.is_empty() and import_bytes(bytes,destination_folder,destination_slot)

func import_bytes(bytes: PackedByteArray, destination_folder: String, destination_slot: int) -> bool:
	error = ""
	if not (_name_ok(destination_folder,"sync_test_") or _name_ok(destination_folder,"sync_branch_")) or destination_slot < 1 or destination_slot > Archive.SLOT_COUNT or bytes.size() < Archive.HEADER + Archive.DIGEST or bytes.size() > Archive.LIMIT:
		error = "Invalid record or branch."
		return false
	var source := Archive.new("sync_test_reader",true)
	var original_slot := int(bytes.decode_u16(10))
	if original_slot < 1 or original_slot > Archive.SLOT_COUNT or not source._envelope(bytes,original_slot):
		error = "Export envelope invalid or incompatible."
		return false
	var state: State = source._hydrate(bytes,original_slot)
	if state == null:
		error = "Export content invalid."
		return false
	# A fresh exclusive directory avoids overwriting an existing archive or staging file.
	var destination := ProjectSettings.globalize_path("user://" + destination_folder)
	if DirAccess.make_dir_absolute(destination) != OK:
		error = "Destination folder already exists or cannot be created."
		return false
	state.remove_meta(Archive.RECEIPT)
	state.slot = destination_slot
	var db := Archive.new(destination_folder,true)
	if not db.write(state):
		error = "Import failed: " + db.error
		return false
	var check: State = Archive.new(destination_folder,true).read_slot(destination_slot)
	if check == null or check.slot != destination_slot:
		error = "Imported record could not be reopened."
		return false
	return true

# Summaries compare the branch a player is about to open with their main
# record first, or with a second import if no main record matches.

static func comparison(reference: Array, incoming: Array, caption: String) -> String:
	match History.compare(reference,incoming):
		"same": return "Same copy as "+caption
		"newer": return "Later save than "+caption
		"older": return "Earlier save than "+caption
		"parallel": return "Separate paths · compare "+caption
		"unknown": return "Shared journey · order unknown"
	return ""

static func tag(trail: Array) -> String:
	if trail.is_empty(): return "Unmarked"
	return "Journey "+str(trail.back().journey).left(6).to_upper()
