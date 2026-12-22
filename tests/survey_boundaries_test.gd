extends SceneTree
const Archive = preload("res://core/archive.gd")
const Legacy = preload("res://tests/fixtures/archive_legacy.gd")
const State = preload("res://core/state.gd")
var checks := 0
var failures := 0
var folder := "survey_boundaries_" + Crypto.new().generate_random_bytes(12).hex_encode()
var db := Archive.new(folder)
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label + " (" + db.error + ")")
func put(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		check(false,"fixture open")
		return
	check(f.store_buffer(bytes),"fixture write")
	f.close()
func fixture(slot: int) -> State:
	var s := State.new()
	s.slot = slot
	return s
func _initialize() -> void:
	quit(1)
	var s := fixture(1)
	for i: int in 32767:
		s.visited[Vector2i(i-2000, i%91-45)] = i%2 == 0
	check(db.write(s),"32767 save")
	var a: String = db._path(1,0)
	var b: String = db._path(1,1)
	var first := FileAccess.get_file_as_bytes(a)
	check(first.decode_u16(4) == 1,"32767 remains v1")
	var stale := db.read_slot(1)
	s.visited[Vector2i(-5000,-5000)] = false
	check(db.write(s),"32768 save")
	var second := FileAccess.get_file_as_bytes(b)
	check(second.decode_u16(4) == 2,"32768 uses v2")
	check(not db.write(stale),"stale session blocked")
	var old := Legacy.new(folder)
	check(old.read_slot(1) == null and old.error.contains("version"),"legacy blocks v2 newer")
	check(not old.write(fixture(1)),"legacy cannot write with v2 newer")
	check(FileAccess.get_file_as_bytes(a) == first and FileAccess.get_file_as_bytes(b) == second,"legacy preserves v2 newer")
	var other := fixture(2)
	other.gold = 217
	check(db.write(other),"second slot created")
	var other_path: String = db._path(2,0)
	var other_bytes := FileAccess.get_file_as_bytes(other_path)
	var stage: String = a + ".writing"
	put(stage, first)
	var reloaded := Archive.new(folder).read_slot(1)
	check(reloaded != null and reloaded.visited == s.visited,"interrupted stage ignored")
	reloaded.visited.clear()
	check(db.write(reloaded),"write v1 newer")
	var third := FileAccess.get_file_as_bytes(a)
	check(third.decode_u16(4) == 1,"newest now v1")
	check(Legacy.new(folder).read_slot(1) == null,"legacy blocks v2 older")
	check(FileAccess.get_file_as_bytes(other_path) == other_bytes,"other slot untouched")
	var packed: Dictionary = bytes_to_var(second.slice(Archive.HEADER,-Archive.DIGEST))
	var marker: Dictionary = packed.visited.duplicate(true)
	var bytes: PackedByteArray = marker.bytes
	var bads: Array[Dictionary] = [
		{"length":marker.length, "bytes":bytes.slice(0,bytes.size()-1)},
		{"length":marker.length+1, "bytes":bytes},
		{"length":marker.length-1, "bytes":bytes},
		{"length":64, "bytes":PackedByteArray([1,2,3,4,5])}
	]
	for bad: Dictionary in bads:
		packed.visited = bad
		var malformed := db._encode(1,4,var_to_bytes(packed),Archive.COMPACT_FORMAT)
		check(db._envelope(malformed,1) and db._hydrate(malformed,1) == null,"reject bad compressed stream or length with valid digest")
	var nested: Variant = true
	for _i: int in 40:
		nested = {"nested":nested}
	var encoded := var_to_bytes({"landmark":nested})
	packed.visited = {"length":encoded.size(),"bytes":encoded.compress(FileAccess.COMPRESSION_FASTLZ)}
	check(db._hydrate(db._encode(1,4,var_to_bytes(packed),Archive.COMPACT_FORMAT),1) == null,"reject nested survey value")
	var corrupt := second.duplicate()
	corrupt[Archive.HEADER+3] ^= 1
	put(b,corrupt)
	var fallback := Archive.new(folder)
	var state := fallback.read_slot(1)
	check(state != null and state.visited.is_empty() and not fallback.warning.is_empty(),"corrupt v2 recovers newest valid v1")
	state.gold = 222
	check(fallback.write(state) and fallback.read_slot(1).gold == 222,"save after recovery")
	check(FileAccess.get_file_as_bytes(other_path) == other_bytes,"other slot survives recovery")
	# A legal, highly compressible survey whose serialized form exceeds LIMIT.
	var huge := fixture(3)
	check(db.write(huge),"prior save for large survey")
	var huge_path: String = db._path(3,0)
	var prior := FileAccess.get_file_as_bytes(huge_path)
	for i: int in 32768:
		huge.visited[("%05d" % i) + "x".repeat(505)] = true
	check(var_to_bytes(huge.visited).size() > Archive.LIMIT,"fixture exceeds uncompressed bound")
	check(not db.write(huge) and db.error.contains("Survey exceeds"),"oversized survey rejected explicitly")
	check(FileAccess.get_file_as_bytes(huge_path) == prior and not FileAccess.file_exists(db._path(3,1)),"oversized attempt preserves prior generation")
	check(FileAccess.get_file_as_bytes(other_path) == other_bytes,"oversized attempt leaves other slot alone")
	print("Survey boundary checks: %d, failures: %d" % [checks, failures])
	if failures == 0:
		for path: String in [a,b,stage,other_path,db._path(2,1),huge_path,db._path(3,1)]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(db._directory)
	quit(0 if failures == 0 else 1)
