extends RefCounted
## Explicit saves. No mutation of the running game on load and no object decoding.

const State = preload("res://core/state.gd")
const History = preload("res://sync/history.gd")
const World = preload("res://world/world.gd")
const Atlas = preload("res://world/terrain.gd")
const Patterns = preload("res://arena/patterns.gd")
const Stock = preload("res://craft/stock.gd")
const Gear = preload("res://craft/gear.gd")
const Book = preload("res://craft/book.gd")
const Rift = preload("res://beyond/rift.gd")
const Glyphs = preload("res://mark/glyphs.gd")
const Lessons = preload("res://mark/attunement.gd")
const Kitchen = preload("res://kitchen/kitchen.gd")
const SLOT_COUNT := 12
const Crossings = preload("res://world/crossings.gd")
const RECEIPT := &"_edilas_archive_receipt"
const FORMAT := 1
# Format 2 stores a compressed, bounded survey only when it saves space.
const COMPACT_FORMAT := 2
const COMPACT_AT := 32768
const GENERATOR := Atlas.VERSION
const CONTENT := 1
const MAGIC := 0x4c494445 # EDIL, little endian
const HEADER := 24
const DIGEST := 32
const LIMIT := 16 * 1024 * 1024
const MAX_SEQUENCE := 0x7ffffffffffffffe
const MODES := ["field", "shadow_field", "room", "dungeon", "arena"]
const ENDINGS := ["", "paradise", "sacrifice", "ascension"]
# Required mutable containers created by the domain start() methods.
const TABLES := {
	"flags": ["eco", "beyond"],
	"story": ["arrivals", "clears", "leaves", "ruins", "spirit"],
	"mark": ["stats", "skills", "mastery", "training", "stances", "wins", "imprints",
		"board", "pacts", "daily", "bonus"],
	"social": ["bonds", "talk", "gift", "done", "decisions", "declined", "injury",
		"market", "inn", "sites", "projects"],
	"battle": ["cleared", "by_kind", "escrow", "lairs", "dormant"],
	"craft": ["jobs", "mastery", "buffs", "plots", "hens", "chests", "hoppers",
		"rot", "paid", "prints", "print_rot"]
}

var error: String = ""
var warning: String = ""
var conflict := false
var _directory: String = ""
var _strict: bool
var _types: Dictionary[String, int] = {}
var _budget: int
var _char_budget: int
var _world := World.new()
# Only digests live here. The active State is mutable and cannot be a cache.
var _verified: Dictionary[int, PackedByteArray] = {}

func _init(folder: String = "slots", require_session: bool = false) -> void:
	_strict = folder == "slots" or require_session
	if not folder.is_empty() and folder.replace("-", "_").is_valid_ascii_identifier():
		_directory = "user://" + folder
	# State declares all persistent fields before the first transient (messages).
	for prop: Dictionary in State.new().get_property_list():
		if prop.name == "messages":
			break
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_types[String(prop.name)] = prop.type

func _begin(slot: int) -> bool:
	conflict = false
	error = ""
	warning = ""
	if _directory.is_empty():
		error = "Invalid save folder."
	elif slot < 1 or slot > SLOT_COUNT:
		error = "Choose a slot from 1 to %d." % SLOT_COUNT
	return error.is_empty()

func _path(slot: int, copy: int) -> String:
	return _directory.path_join("%d.%d.edilas" % [slot, copy])

func occupied(slot: int) -> bool:
	if not _begin(slot):
		return false
	for copy: int in 2:
		var path := _path(slot, copy)
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			return true
	return false

func _modified(slot: int) -> int:
	var latest := 0
	for copy: int in 2:
		var path := _path(slot, copy)
		if FileAccess.file_exists(path):
			latest = maxi(latest, FileAccess.get_modified_time(path))
	return latest

# Select a main record without touching its timestamp or keeping live state on
# the title screen. Ties can occur when older saves were copied together.
func continue_preview(preferred: int = 0) -> Dictionary:
	var selected := preferred if preferred > 0 and occupied(preferred) else 0
	if selected == 0:
		var latest := -1
		for slot: int in range(1, SLOT_COUNT + 1):
			if not occupied(slot):
				continue
			var modified := _modified(slot)
			if modified > latest:
				latest = modified
				selected = slot
			elif modified == latest:
				selected = 0
		if latest < 0:
			return {}
	if selected > 0:
		var state := read_slot(selected)
		if state:
			return {"slot":selected, "location":area_label(state), "digest":_verified[selected]}
	# Do not silently load a different journey if the newest one is damaged.
	return {"slot":0, "location":"Choose a record"}

func resume_preview(preview: Dictionary) -> State:
	var slot := int(preview.get("slot", 0))
	var state := read_slot(slot)
	if state != null and _verified[slot] != preview.get("digest"):
		error = "The checkpoint changed. Choose a record to continue."
		return null
	return state

func summary(slot: int) -> String:
	if not occupied(slot):
		return "Empty" if error.is_empty() else error
	var state := read_slot(slot)
	if state == null:
		return error
	var path := "Ch. %d" % state.chapter if state.ending.is_empty() else state.ending.capitalize()
	return "%sDay %d · %s · %s" % ["Recovered · " if warning else "", state.day, path, area_label(state, false)]

static func area_label(state: State, full: bool = true) -> String:
	var area: String = state.place.capitalize() if not state.place.is_empty() else [
		"Haven", "Rotwood", "Ashlands", "Drowned Depths", "Bone Wastes", "Void", "EDILAS"
	][state.region]
	if state.mode == "dungeon":
		if state.place.begins_with("dungeon"):
			area = Atlas.DUNGEONS[int(state.place.trim_prefix("dungeon"))]
		elif state.place == "strata":
			area = World.strata_name(state.floor_no)
		if full:
			return area.trim_prefix("The ") + " · Floor %d" % state.floor_no
		area += " · F%d" % state.floor_no
	elif state.mode == "arena":
		area = str(Patterns.FOES[state.place][0])
	elif state.mode == "room":
		if Crossings.STOPS.has(state.place):
			return Crossings.title(state.place)
		area = "Haven · " + str({"home":"Farmhouse", "tavern":"Rusty Tankard", "shop":"Martha’s shop"}.get(state.place,area))
	return area

func read_slot(slot: int) -> State:
	if not _begin(slot):
		return null
	var pick := _current(slot)
	if pick.is_empty() and error.is_empty():
		error = "Empty slot."
	return pick.get("state")

# Ordinary reads, exports and writes continue to reject a tied pair. Only an
# explicit, strict review asks for both independently validated snapshots.
func conflicting_records(slot: int) -> Array[Dictionary]:
	var pair: Array[Dictionary] = []
	if _begin(slot) and _strict:
		_current(slot,true,pair)
	return pair

# A stranded staging file might be the last copy of a different journey.
# Unlike occupied(), an empty destination for recovery must exclude these too.
func recovery_empty(slot: int, own_stage: String = "") -> bool:
	if not _strict or slot<1 or slot>SLOT_COUNT or _directory.is_empty():
		return false
	var root := DirAccess.open("user://")
	var folder := DirAccess.open(_directory)
	if not root or root.is_link(_directory.get_file()) or not folder:
		return false
	for i in 2:
		var path := _path(slot,i)
		for file: String in [path,path+".writing"]:
			if folder.is_link(file.get_file()) or DirAccess.dir_exists_absolute(file):
				return false
			if file!=own_stage and FileAccess.file_exists(file):
				return false
	return true

func write(s: State, empty_only: bool = false) -> bool:
	if s == null:
		error = "No active pilgrimage."
		warning = ""
		return false
	if not _begin(s.slot):
		return false
	var data: Dictionary = {}
	for key: String in _types:
		data[key] = s.get(key)
	if not _valid(data, s.slot):
		error = "Invalid game state. Previous save retained."
		return false
	# Build a detached trail. The live state advances only after verification.
	var trail: Array = []
	if _strict and _budget>256 and _char_budget>8192:
		trail = History.prepare(s,data)
		if not trail.is_empty():
			data.flags = data.flags.duplicate()
			data.flags[History.FIELD] = trail
	var format := FORMAT
	if data.visited.size() >= COMPACT_AT:
		var original := var_to_bytes(data.visited)
		if original.size() > LIMIT:
			error = "Survey exceeds this edition's size limit. Previous save retained."
			return false
		var compressed := original.compress(FileAccess.COMPRESSION_FASTLZ)
		if not compressed.is_empty() and compressed.size() < original.size():
			data.visited = {"length":original.size(), "bytes":compressed}
			format = COMPACT_FORMAT
	var payload := var_to_bytes(data)
	if not trail.is_empty() and payload.size()+HEADER+DIGEST>LIMIT:
		# The optional history must never crowd out a valid expedition.
		data.flags.erase(History.FIELD)
		trail = []
		payload = var_to_bytes(data)
	if payload.is_empty() or payload.size() + HEADER + DIGEST > LIMIT:
		error = "Save too large or invalid. Previous save retained."
		return false
	var prior := _current(s.slot, false)
	if not error.is_empty():
		return false
	# Reject a stale or retargeted session. NG+ begins with a new State in an empty slot.
	if s.has_meta(RECEIPT):
		if prior.is_empty() or s.get_meta(RECEIPT) != [_directory, prior.digest]:
			error = "This slot changed since loading. Its current save is protected."
			return false
	elif _strict and not prior.is_empty():
		error = "This slot already belongs to another pilgrimage."
		return false
	var next: int = prior.get("serial", 0) + 1
	if next > MAX_SEQUENCE:
		error = "Save generation limit reached."
		return false
	var target := _path(s.slot, 1 - int(prior.get("copy", 1)))
	var bytes := _encode(s.slot, next, payload, format)
	if DirAccess.make_dir_recursive_absolute(_directory) != OK:
		error = "Could not create save folder."
		return false
	# A staging file is never a load candidate. The latest good copy stays intact.
	var stage := target + ".writing"
	if empty_only and not recovery_empty(s.slot):
		error = "This record is no longer empty. Choose another."
		return false
	var out := FileAccess.open(stage, FileAccess.WRITE)
	if out == null:
		error = "Cannot open the staging file. Check available storage."
		return false
	var written := out.store_buffer(bytes)
	out.flush()
	var ok := written and out.get_error() == OK
	out.close()
	if not ok or not _verify(stage, bytes, s.slot):
		error = "Could not verify the staged save. Previous save retained."
		return false
	if empty_only and not recovery_empty(s.slot,stage):
		error = "Destination changed. Both originals are safe."
		return false
	if DirAccess.rename_absolute(stage, target) != OK:
		error = "Cannot commit the file. Previous save retained."
		return false
	if _bytes(target) != bytes:
		error = "Could not verify the committed save. Check storage before quitting."
		return false
	_verified[s.slot] = bytes.slice(-DIGEST)
	s.set_meta(RECEIPT, [_directory, _verified[s.slot]])
	if _strict:
		s.set_meta(History.META,trail)
	if OS.has_feature("web"):
		warning = "Saved in this browser. Private browsing may discard progress." if OS.is_userfs_persistent() else "Session only. This browser cannot retain saves."
	return true

func _sha(bytes: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()

func _encode(slot: int, serial: int, payload: PackedByteArray, format: int = FORMAT) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(HEADER)
	buf.encode_u32(0, MAGIC)
	buf.encode_u16(4, format)
	buf.encode_u16(6, GENERATOR)
	buf.encode_u16(8, CONTENT)
	buf.encode_u16(10, slot)
	buf.encode_u64(12, serial)
	buf.encode_u32(20, payload.size())
	buf.append_array(payload)
	buf.append_array(_sha(buf))
	return buf

func _bytes(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		error = "Save file inaccessible. Slot protected."
		return PackedByteArray()
	var length := file.get_length()
	if length > LIMIT:
		error = "Save exceeds this edition's size limit. Slot protected."
		return PackedByteArray()
	var buf := file.get_buffer(length)
	if buf.size() != length or file.get_error() != OK:
		error = "Incomplete read. Slot protected."
		return PackedByteArray()
	return buf

func _verify(path: String, expected: PackedByteArray, slot: int) -> bool:
	var actual := _bytes(path)
	return actual == expected and _envelope(actual, slot) and _hydrate(actual, slot) != null

func _envelope(buf: PackedByteArray, slot: int) -> bool:
	if buf.size() < HEADER + DIGEST or buf.decode_u32(0) != MAGIC:
		return false
	if buf.decode_u16(4) not in [FORMAT, COMPACT_FORMAT] or buf.decode_u16(6) != GENERATOR or buf.decode_u16(8) != CONTENT:
		error = "Incompatible save version. Slot protected."
		return false
	if buf.decode_u16(10) != slot:
		error = "Save belongs to a different slot. Slot protected."
		return false
	if buf.decode_u32(20) != buf.size() - HEADER - DIGEST:
		return false
	if buf.decode_u64(12) < 1 or buf.decode_u64(12) > MAX_SEQUENCE:
		return false
	return _sha(buf.slice(0, -DIGEST)) == buf.slice(-DIGEST)

func _hydrate(buf: PackedByteArray, slot: int) -> State:
	var decoded: Variant = bytes_to_var(buf.slice(HEADER, -DIGEST))
	if decoded is not Dictionary:
		return null
	if buf.decode_u16(4) == COMPACT_FORMAT:
		var packed: Variant = decoded.get("visited")
		if packed is not Dictionary or packed.size() != 2 or packed.get("length") is not int or packed.get("bytes") is not PackedByteArray:
			return null
		if packed.length < 1 or packed.length > LIMIT or packed.bytes.size() < 1 or packed.bytes.size() > LIMIT:
			return null
		var unpacked: PackedByteArray = packed.bytes.decompress(packed.length, FileAccess.COMPRESSION_FASTLZ)
		if unpacked.size() != packed.length:
			return null
		var visited: Variant = bytes_to_var(unpacked)
		if visited is not Dictionary:
			return null
		decoded.visited = visited
	if not _valid(decoded, slot):
		return null
	var candidate := State.new()
	if _strict:
		History.restore(candidate,decoded,buf.slice(-DIGEST))
	for key: String in _types:
		candidate.set(key, decoded[key])
	candidate.set_meta(RECEIPT, [_directory, buf.slice(-DIGEST)])
	return candidate

func _current(slot: int, loading: bool = true, pair: Array[Dictionary] = []) -> Dictionary:
	var records: Array[Dictionary] = []
	var broken := false
	for copy: int in 2:
		var path := _path(slot, copy)
		if DirAccess.dir_exists_absolute(path):
			error = "A folder blocks this save. Slot protected."
			return {}
		if not FileAccess.file_exists(path):
			continue
		var buf := _bytes(path)
		if not _envelope(buf, slot):
			if not error.is_empty():
				return {}
			broken = true
			continue
		records.append({"serial":buf.decode_u64(12), "copy":copy, "digest":buf.slice(-DIGEST), "buf":buf})
	if records.size() == 2 and records[0].serial < records[1].serial:
		records.reverse()
	# Restoring files from separate devices can produce two equally recent
	# outcomes. Protect both instead of letting filename order pick a winner.
	if records.size()==2 and records[0].serial==records[1].serial and records[0].digest!=records[1].digest:
		var intact: Array[Dictionary] = []
		for record: Dictionary in records:
			var candidate := _hydrate(record.buf, slot)
			if candidate:
				record.state = candidate
				intact.append(record)
		if intact.size()==2:
			conflict = true
			if _strict:
				for record: Dictionary in intact:
					pair.append({"state":record.state,"digest":record.digest})
			error = "Save conflict. Both copies have the same generation. Slot protected."
			return {}
		records = intact
		broken = true
	for record: Dictionary in records:
		# A write checks both on-disk digests. It can reuse a prior validation
		# of these exact bytes. A load always builds a new candidate.
		if not record.has("state") and (loading or _verified.get(slot) != record.digest):
			var candidate := _hydrate(record.buf, slot)
			if candidate == null:
				broken = true
				continue
			record.state = candidate
		_verified[slot] = record.digest
		if broken:
			warning = "One copy is damaged. Recovered the last verified save."
		record.erase("buf")
		return record
	if broken:
		error = "No intact save found. Slot protected."
	return {}

func _valid(data: Dictionary, slot: int) -> bool:
	if data.size() != _types.size():
		return false
	for key: String in _types:
		if not data.has(key) or typeof(data[key]) != _types[key]:
			return false
	_budget = 1000000
	_char_budget = LIMIT
	if not _safe(data, 0):
		return false
	if data.slot != slot or data.mode not in MODES or data.ending not in ENDINGS:
		return false
	var generation: Variant = data.flags.get("world_generation",1)
	if generation is not int or generation not in [1,2,3,4,5]:
		return false
	if not preload("res://community/forge_trade.gd").valid(data.flags):
		return false
	if not preload("res://craft/perishables.gd").valid(data):
		return false
	if not preload("res://community/science.gd").valid(data.flags):
		return false
	if not preload("res://community/relay_board.gd").valid(data.flags) or not preload("res://journey/contact.gd").valid(data.flags):
		return false
	if not preload("res://story/covenant.gd").valid(data.flags):
		return false
	if not preload("res://world/transit.gd").valid(data):
		return false
	if not Crossings.RainRoute.valid(data.flags) or not Crossings.MoonWalk.valid(data.flags):return false
	if data.place=="moon_walk" and data.flags.get("sky_destination",0)!=1:return false
	var sky: Variant = data.flags.get("sky_destination",0)
	if sky is not int or sky not in [0,1,2]:
		return false
	if data.minute < 0 or data.minute >= 1440 or data.day < 1 or data.elapsed < 0:
		return false
	if data.gold < 0 or data.xp < 0 or data.level < 1 or data.level > 50:
		return false
	if data.difficulty < 0 or data.difficulty > 2 or data.cycle < 0:
		return false
	if data.region < 0 or data.region > 6 or data.unlocked < 0 or data.unlocked > 6:
		return false
	if data.floor_no < 1 or data.chapter < 1 or data.chapter > 7:
		return false
	if data.max_hp <= 0 or data.max_stamina <= 0 or data.hp < 0 or data.stamina < 0:
		return false
	if data.hp > data.max_hp or data.stamina > data.max_stamina:
		return false
	if not _valid_stacks(data.bag, Stock.CAPACITY):
		return false
	for coord: Variant in data.blocks:
		if coord is not Vector2i or data.blocks[coord] is not Array or data.blocks[coord].size() > 4:
			return false
		for block: Variant in data.blocks[coord]:
			if block is not String or block.is_empty():
				return false
	if not _travel_valid(data):
		return false
	if data.mode == "shadow_field":
		var branch: Variant = data.flags.get("beyond", {}).get("shadow_world")
		if not _shadow_valid(branch, true) or absf(data.pos.x) > 32.5 or absf(data.pos.y) > 32.5:
			return false
	if _strict or data.flags.has("ready"):
		return _ready(data)
	return true

func _valid_stacks(items: Dictionary, capacity: int) -> bool:
	for id: Variant in items:
		if id is not String or id.is_empty() or not Stock.valid_amount(items[id]):
			return false
	return Stock.slots(items) <= capacity

func _dungeon(place: String, floor_no: int) -> bool:
	if place == "strata":
		return floor_no >= 6 and floor_no <= _world.floors(place)
	if place not in ["rift", "shadow"]:
		var suffix := place.trim_prefix("dungeon")
		if not suffix.is_valid_int() or "dungeon%d" % int(suffix) != place:
			return false
		if int(suffix) < 0 or int(suffix) >= Atlas.DUNGEONS.size():
			return false
	return floor_no >= 1 and floor_no <= _world.floors(place)

func _location(mode: String, place: String, floor_no: int, region: int) -> bool:
	match mode:
		"field":
			return place.is_empty() and floor_no == 1
		"shadow_field":
			return place == "shadow_world" and floor_no == 1 and region == 5
		"room":
			if Crossings.STOPS.has(place):
				return region==0 and floor_no==1
			return place in ["home", "tavern", "shop"] and floor_no == 1
		"dungeon":
			if place == "strata" and World.strata_region(floor_no) != region:
				return false
			return _dungeon(place, floor_no)
	return false

func _travel_valid(data: Dictionary) -> bool:
	var frames: Dictionary = data.travel
	if frames.get("outside", Vector2.ZERO) is not Vector2:
		return false
	var region: Variant = frames.get("origin", 0)
	if region is not int or region < 0 or region > 6:
		return false
	for key: Variant in frames:
		if key is String and key.begins_with("floor:"):
			if frames[key] is not int or not _dungeon(key.trim_prefix("floor:"), frames[key]):
				return false
	if data.mode != "arena":
		return _location(data.mode, data.place, data.floor_no, data.region)
	if frames.get("encounter") is not Dictionary or data.place not in Patterns.FOES:
		return false
	var frame: Dictionary = frames.encounter
	if frame.get("mode") is not String or frame.get("place") is not String or frame.get("floor") is not int:
		return false
	if frame.get("region") is not int or frame.region != data.region:
		return false
	if frame.get("boss") != data.place or frame.get("pos") is not Vector2:
		return false
	if frame.get("again") is not bool or frame.get("hp") is not float or frame.get("energy") is not float:
		return false
	return frame.hp >= 0 and frame.energy >= 0 and _location(frame.mode, frame.place, frame.floor, frame.region)

func _shadow_valid(branch: Variant, active: bool = false) -> bool:
	if branch is not Dictionary or branch.get("version") != 1:
		return false
	for name: String in ["visited", "depleted", "claimed", "return"]:
		if branch.get(name) is not Dictionary:
			return false
	for p: Variant in branch.visited:
		if (p is not Vector2i and p is not String) or branch.visited[p] is not bool:
			return false
	for key: Variant in branch.depleted:
		if key is not String or branch.depleted[key] is not int or branch.depleted[key] < 0:
			return false
	for key: Variant in branch.claimed:
		if key is not String or branch.claimed[key] is not bool:
			return false
	if branch.get("shards",0) is not int or branch.get("shards",0) < 0 or branch.get("shards",0) > 4 or branch.get("studied",false) is not bool:
		return false
	var frame: Dictionary = branch["return"]
	if not frame.is_empty() or active:
		if frame.get("pos") is not Vector2 or not frame.pos.is_finite():
			return false
		if frame.get("region") is not int or frame.region < 0 or frame.region > 6:
			return false
	return true

func _exploration_valid(flags: Dictionary) -> bool:
	if flags.get("resume_story", "") is not String:
		return false
	# An older character may not have unlocked the deep lift.
	if flags.has("depths"):
		if flags.depths is not Dictionary or flags.depths.get("highest") is not int:
			return false
		var depth: Dictionary = flags.depths
		if depth.highest < 5 or depth.highest > _world.floors("strata") or depth.highest % 5 != 0:
			return false
		for name: String in ["found", "hauls", "restored", "proof", "sent"]:
			if depth.has(name) and depth[name] is not Dictionary:
				return false
		if depth.get("kit", "") is not String or depth.get("verdict", "") is not String:
			return false
		for n: Variant in depth.get("found", {}):
			if n is not int or not _dungeon("strata", n) or depth.found[n] is not String:
				return false
		for n: Variant in depth.get("hauls", {}):
			if n is not int or n < 10 or n > depth.highest or n % 5 != 0:
				return false
			if depth.hauls[n] not in ["sealed", "kept", "sent"]:
				return false
	for name: String in ["wards", "log", "learned", "cast"]:
		if flags.eco.get(name) is not Dictionary:
			return false
	var beyond: Dictionary = flags.beyond
	if beyond.has("shadow_world") and not _shadow_valid(beyond.shadow_world):
		return false
	for name: String in ["run", "ticket", "benefits", "finds", "settled", "stock", "badges", "receipt", "seals"]:
		if beyond.get(name) is not Dictionary:
			return false
	var tier: Variant = flags.get("rift_tier")
	if tier is not int or tier < 1 or tier > Rift.LIMIT:
		return false
	for entry: Dictionary in [beyond.run, beyond.ticket]:
		if entry.is_empty():
			continue
		if entry.get("id") is not String:
			return false
		if entry.id != "rift":
			if not _dungeon(entry.id, 1):
				return false
			continue
		if entry.get("risk") not in Rift.BURDENS or entry.get("gift") not in Rift.BOONS:
			return false
		if entry.get("tier") != tier or entry.get("timed") is not bool:
			return false
		if entry.get("left") is not float or entry.left < 0 or entry.left > Rift.CLOCK:
			return false
	return true

func _glyphs_valid(mark: Dictionary) -> bool:
	for key: String in ["glyphs", "sockets", "glyph_values"]:
		if mark.has(key) and mark[key] is not Dictionary:
			return false
	var known: Dictionary = mark.get("glyphs", {})
	for id: Variant in known:
		if id not in Glyphs.GLYPHS or known[id] != true:
			return false
	var equipped := {}
	for path: Variant in mark.get("sockets", {}):
		var id: Variant = mark.sockets[path]
		if path not in Glyphs.Book.STARS or id not in known or id in equipped:
			return false
		equipped[id] = true
	for id: Variant in mark.get("glyph_values", {}):
		var rank: Variant = mark.glyph_values[id]
		if id not in equipped or rank is not int or rank < 0 or rank > 3:
			return false
	return true

func _kitchen_valid(k: Variant) -> bool:
	if k is not Dictionary or k.get("pot") is not Dictionary or k.get("serial") is not int:
		return false
	for key: String in ["jars", "best"]:
		if k.get(key) is not Dictionary:
			return false
		for region: Variant in k[key]:
			if region is not int or region < 0 or region >= Kitchen.DISH.size():
				return false
			var amount: Variant = k[key][region]
			var limit := Kitchen.CAP if key == "jars" else Stock.QUALITY.size() - 1
			if amount is not int or amount < 0 or amount > limit:
				return false
	var pot: Dictionary = k.pot
	if pot.is_empty():
		return true
	if pot.get("region") is not int or not k.jars.has(pot.region):
		return false
	if pot.get("steps") is not int or pot.steps < 0 or pot.steps > 3:
		return false
	return pot.get("at") is Vector2i and pot.get("goal") is Vector2i and pot.get("extra") is bool and pot.get("hint") is bool

func _ready(data: Dictionary) -> bool:
	# Live sessions set this marker only once all domain initializers finish.
	if data.flags.get("ready") != true or data.weapon not in Stock.WEAPONS:
		return false
	for domain: String in TABLES:
		for key: String in TABLES[domain]:
			if data[domain].get(key) is not Dictionary:
				return false
	if data.story.get("song") is not int or data.story.get("seals") is not int:
		return false
	if data.social.market.get("volume") is not Dictionary or data.social.inn.get("stock") is not Dictionary:
		return false
	if data.flags.has("kitchen") and not _kitchen_valid(data.flags.kitchen):
		return false
	if not _glyphs_valid(data.mark) or not Lessons.valid(data.mark) or not _exploration_valid(data.flags):
		return false
	if data.battle.get("mobs") is not Array or data.battle.get("fx") is not Array:
		return false
	if data.craft.get("history") is not Array or data.craft.get("serial") is not int:
		return false
	if data.craft.get("turn") is not int or data.craft.turn < 0 or data.craft.turn > 3:
		return false
	if typeof(data.craft.get("pulse")) not in [TYPE_FLOAT, TYPE_INT] or data.craft.pulse < 0 or data.craft.pulse > 1:
		return false
	for chest: Variant in data.craft.chests.values():
		if chest is not Dictionary or not _valid_stacks(chest, Stock.CHEST):
			return false
	if not Gear.valid_snapshot(data.craft, data.bag, data.weapon):
		return false
	for key: Variant in data.craft.jobs:
		var job: Variant = data.craft.jobs[key]
		if job is not Dictionary or job.get("key") != key or job.get("output") is not Dictionary:
			return false
		if job.output.size() != 1 or job.get("inputs") is not Dictionary or job.get("done") is not bool:
			return false
		if job.get("station") not in Book.STATIONS or job.get("id") is not String:
			return false
		if typeof(job.get("seconds")) not in [TYPE_FLOAT, TYPE_INT] or job.seconds < 0:
			return false
		if job.get("version") is not int or not Stock.valid_amount(job.get("batch")):
			return false
		for source: Dictionary in [job.inputs, job.output]:
			for id: Variant in source:
				if id is not String or not Stock.valid_amount(source[id]):
					return false
	for pieces: Array in data.blocks.values():
		for part: String in pieces:
			if part not in Book.BLOCKS:
				return false
	if data.mode == "arena":
		var a: Dictionary = data.arena
		if a.get("id") != data.place or a.get("phase") is not int or a.get("zones") is not Array:
			return false
		# Validate against the score used by arena._advance. The Source has
		# a fourth phase and the other encounters have their own phase counts.
		if not Patterns.SCORES.has(a.id) or a.phase < 1 or a.phase > Patterns.SCORES[a.id].size():
			return false
		if a.get("times") is not Vector3:
			return false
		if a.get("state") is not String or a.get("move") is not String:
			return false
		for zone: Variant in a.zones:
			if zone is not Rect2:
				return false
	return true

func _survey(stamps: Dictionary) -> bool:
	# A chart can outgrow the rest of a long save. Its flat cells and landmark
	# IDs have a fixed shape so skip two recursive dispatches for every stamp.
	_budget -= 1 + 2 * stamps.size()
	if _budget < 0:
		return false
	for key: Variant in stamps:
		if stamps[key] is not bool:
			return false
		if key is Vector2i:
			continue
		if key is not String and key is not StringName:
			return false
		var n := String(key).length()
		_char_budget -= n
		if n > 65536 or _char_budget < 0:
			return false
	return true

func _safe(value: Variant, depth: int) -> bool:
	# Bounded even on cycles or many aliases. Never send engine objects to var_to_bytes.
	_budget -= 1
	if _budget < 0 or depth > 32:
		return false
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_VECTOR2I:
			return true
		TYPE_STRING, TYPE_STRING_NAME:
			var length := String(value).length()
			_char_budget -= length
			return length <= 65536 and _char_budget >= 0
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_VECTOR2, TYPE_VECTOR3, TYPE_RECT2:
			return value.is_finite()
		TYPE_COLOR:
			return is_finite(value.r) and is_finite(value.g) and is_finite(value.b) and is_finite(value.a)
		TYPE_DICTIONARY:
			for key: Variant in value:
				if typeof(key) not in [TYPE_INT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2I, TYPE_VECTOR2]:
					return false
				if not _safe(key, depth + 1):
					return false
				if depth == 0 and key == "visited":
					if not _survey(value[key]):
						return false
				elif not _safe(value[key], depth + 1):
					return false
		TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY:
			for entry: Variant in value:
				if not _safe(entry, depth + 1):
					return false
		_:
			return false
	return true
