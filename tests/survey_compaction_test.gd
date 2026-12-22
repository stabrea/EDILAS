extends SceneTree
const Archive = preload("res://core/archive.gd")
const Legacy = preload("res://tests/fixtures/archive_legacy.gd")
const State = preload("res://core/state.gd")
var n := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	n += 1
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	quit(1)
	var folder := "survey_proto_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var db := Archive.new(folder)
	var s := State.new()
	s.slot = 1
	s.visited = {Vector2i(-2147483648, 2147483647):false, "landmark":true, &"named":false}
	check(db.write(s), "write legacy")
	var path0: String = db._path(1,0)
	var path1: String = db._path(1,1)
	var old := FileAccess.get_file_as_bytes(path0)
	check(old.decode_u16(4) == 1, "small stays v1")
	for i: int in 33000:
		s.visited[Vector2i(i - 5000, i % 33 - 17)] = i % 2 == 0
	check(db.write(s), "write compact")
	var packed := FileAccess.get_file_as_bytes(path1)
	check(packed.decode_u16(4) == 2, "large uses v2")
	var read := Archive.new(folder).read_slot(1)
	check(read != null and read.visited == s.visited, "mixed signed coordinates, keys and false values roundtrip")
	var legacy := Legacy.new(folder)
	check(legacy.read_slot(1) == null and legacy.error.contains("version"), "legacy blocks future format")
	check(not legacy.write(State.new()), "legacy write blocked")
	check(FileAccess.get_file_as_bytes(path0) == old and FileAccess.get_file_as_bytes(path1) == packed, "legacy preserved both generations")
	var data: Dictionary = bytes_to_var(packed.slice(Archive.HEADER,-Archive.DIGEST))
	var mark: Dictionary = data.visited
	for invalid: Variant in [null, {}, {"length":0,"bytes":mark.bytes}, {"length":Archive.LIMIT + 1,"bytes":mark.bytes}, {"length":-1,"bytes":mark.bytes}, {"length":"1","bytes":mark.bytes}, {"length":mark.length,"bytes":"bad"}, {"length":mark.length,"bytes":PackedByteArray()}, {"length":mark.length,"bytes":mark.bytes,"extra":true}]:
		data.visited = invalid
		var altered := db._encode(1,3,var_to_bytes(data),Archive.COMPACT_FORMAT)
		check(db._hydrate(altered,1) == null,"reject malformed marker")
	data.visited = {"length":var_to_bytes([1,2]).size(),"bytes":var_to_bytes([1,2]).compress(FileAccess.COMPRESSION_FASTLZ)}
	check(db._hydrate(db._encode(1,3,var_to_bytes(data),Archive.COMPACT_FORMAT),1) == null,"reject non-dictionary survey")
	data.visited = {"length":var_to_bytes({Vector2i(-4,-5):4}).size(),"bytes":var_to_bytes({Vector2i(-4,-5):4}).compress(FileAccess.COMPRESSION_FASTLZ)}
	check(db._hydrate(db._encode(1,3,var_to_bytes(data),Archive.COMPACT_FORMAT),1) == null,"reject non-boolean survey")
	packed[Archive.HEADER+5] ^= 1
	var f := FileAccess.open(path1, FileAccess.WRITE)
	f.store_buffer(packed)
	f.close()
	var recovered := Archive.new(folder)
	var fallback := recovered.read_slot(1)
	check(fallback != null and fallback.visited.size() == 3 and not recovered.warning.is_empty(),"damaged v2 recovers v1")
	check(FileAccess.get_file_as_bytes(path0) == old,"recovery preserved v1")
	print("Survey prototype checks %d, failures %d" % [n,failures])
	if failures == 0:
		for path: String in [path0,path1]:
			DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(db._directory)
	quit(0 if failures == 0 else 1)
