extends SceneTree
## Does not start or save a game. Validates the atlases on disk, runtime textures
## and the same timing/index logic used by Actors.draw_actor.

const Actors = preload("res://actors/actors.gd")
const Atlas = preload("res://actors/atlas.gd")
const Species = preload("res://actors/species.gd")
const Catalog = preload("res://combat/catalog.gd")
var _actors := Actors.new()
var _failures: int = 0
var _frames: int = 0
var _bytes: int = 0

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_failures += 1

func _source_png(name: String) -> Image:
	var source := Image.new()
	var bytes := FileAccess.get_file_as_bytes("res://actors/" + name + ".png")
	_check(source.load_png_from_buffer(bytes) == OK, "Source PNG decode " + name)
	return source

func _sheet(name: String, expected_groups: int) -> void:
	var family := "corrupted" if name.begins_with("region") else name
	var def: Array = Atlas.SHEETS[name] if family == name else Actors.REGIONAL_CELL + [Species.COUNTS[int(name.right(1))]]
	var size := Vector2i(def[0], def[1])
	var anchor := Vector2i(def[3], def[4])
	var cols := int(def[2])
	var count := int(def[5])
	var dims := Vector2i(size.x * cols, size.y * ceili(count / float(cols)))
	var sprite := _actors._texture(name)
	_check(sprite != null and sprite.get_size() == Vector2(dims), name + " runtime texture mismatch. Reimport the PNG.")
	var image := _source_png(name)
	_check(image != null and image.get_size() == dims, name + " source dimensions")
	if image == null:
		return
	_check(Rect2i(Vector2i.ZERO, size).has_point(anchor), name + " invalid pivot")
	var schedule: Array = Atlas.CLIPS[family]
	_check(int(schedule[0]) * expected_groups == count, name + " group count")
	var used: Dictionary = {}
	for group: int in range(expected_groups):
		for state: String in schedule[1]:
			var clip: Array = schedule[1][state]
			var frames := int(clip[1])
			for idx: int in range(frames):
				var time := (idx + 0.5) / float(frames)
				if state == "idle" and frames == 4 and family != "corrupted":
					time = [0.0, 0.4, 0.8, 0.98][idx]
				var actual := Actors._index(family, group, state, time)
				var expected := group * int(schedule[0]) + int(clip[0]) + idx
				_check(actual == expected and expected < count and not used.has(actual), "%s %d %s sample %d" % [name, group, state, idx])
				used[actual] = true
				var origin := Vector2i(expected % cols, floori(expected / float(cols))) * size
				var occupied := image.get_region(Rect2i(origin, size)).get_used_rect()
				_check(occupied.has_area() and Rect2i(Vector2i.ONE, size - 2 * Vector2i.ONE).encloses(occupied), "%s empty or touching edge %d" % [name, expected])
			_check(Actors._index(family, group, state, 1.0) == group * int(schedule[0]) + int(clip[0]) + frames - 1, name + " last frame")
	_check(used.size() == count, name + " incomplete frame coverage")
	_frames += count
	_bytes += dims.x * dims.y * 4

func _weapon_readability() -> void:
	# Compare pixel payloads on the contact frame. Deliberate pose holds
	# elsewhere in the clip are allowed.
	var sources: Dictionary[String, Image] = {}
	for page: String in Atlas.PAGES:
		sources[page] = _source_png(page)
	for dir: int in 8:
		var seen: Dictionary = {}
		for id: String in Atlas.WEAPONS:
			var page := Actors.page_for(id)
			var kit := Actors.kit_for(id, dir)
			var contact := Actors._index(page, kit, "attack", 0.5)
			var spec: Array = Atlas.SHEETS[page]
			var cols := int(spec[2])
			var frame := Vector2i(spec[0], spec[1])
			var offset := frame * Vector2i(contact % cols, floori(contact / float(cols)))
			var key: int = hash(sources[page].get_region(Rect2i(offset,frame)).get_data())
			_check(not seen.has(key), "Identical contact at %d for %s and %s" % [dir, id, seen.get(key, "")])
			seen[key] = id
			for fps: int in [30, 60, 120]:
				var previous := -1
				for tick: int in range(fps + 1):
					var time := float(tick) / fps
					var cell := Actors._index(page, kit, "attack", time)
					_check(cell >= previous, "Nonmonotonic attack " + id)
					if is_equal_approx(time, 0.5):
						_check(cell == contact, "Contact drift " + id)
					previous = cell

func _initialize() -> void:
	var compass := [Vector2.DOWN, Vector2(1,1), Vector2.RIGHT, Vector2(1,-1), Vector2.UP, Vector2(-1,-1), Vector2.LEFT, Vector2(-1,1)]
	for i: int in range(8):
		_check(Actors.octant(compass[i]) == i, "compass %d" % i)
	_check(Actors.octant(Vector2.ZERO) == 0, "idle facing")
	_sheet("pilgrim", 8)
	for page: String in Atlas.PAGES:
		_sheet(page, 6 * 8)
	var kits: Dictionary = {}
	for weapon: String in Atlas.WEAPONS:
		for dir: int in range(8):
			var page := Actors.page_for(weapon)
			var group := Actors.kit_for(weapon, dir)
			var key := "%s.%d" % [page, group]
			_check(group >= 0 and group < 48 and not kits.has(key), "Bad weapon mapping " + key)
			kits[key] = weapon
	for id: String in Catalog.WEAPONS:
		_check(id in Atlas.WEAPONS, "No art for " + id)
	_check(kits.size() == 144, "Expected 18 weapons with eight directions")
	_weapon_readability()
	_sheet("haven", Atlas.PEOPLE.size() * 8)
	_sheet("staff", Atlas.STAFF.size() * 8)
	_sheet("guests", Atlas.GUESTS.size())
	_sheet("duel", Atlas.DUELISTS.size() * 2)
	_sheet("corrupted", Atlas.KINDS.size() * 8)
	var species_locations: Dictionary = {}
	for species: String in Catalog.SPECIES:
		_check(Species.INDEX.has(species), "Missing regional actor " + species)
		var selection: Array = Species.INDEX[species]
		var key := Vector2i(selection[0], selection[1])
		_check(not species_locations.has(key), "Duplicate actor lookup " + species)
		species_locations[key] = species
	for region: int in Species.COUNTS.size():
		var groups := int(Species.COUNTS[region] / 17.0)
		for index: int in range(int(groups / 4.0)):
			_check(species_locations.has(Vector2i(region, index)), "Orphan regional sprite")
		_sheet("region%d" % region, groups)
	var seen: Dictionary = {}
	var portraits := _source_png("portraits")
	for person: String in Actors.PORTRAITS:
		var face := _actors.portrait(person) as AtlasTexture
		_check(face != null and face.get_size() == Vector2(64, 64) and _actors.portrait(person) == face, person + " portrait cache")
		var key: int = hash(portraits.get_region(Rect2i(face.region)).get_data())
		_check(not seen.has(key), "Duplicate portrait " + person)
		seen[key] = true
	_bytes += portraits.get_size().x * portraits.get_size().y * 4
	print("ACTORS frames=%d portraits=%d uncompressed_rgba_bytes=%d failures=%d" % [_frames, seen.size(), _bytes, _failures])
	quit(1 if _failures > 0 else 0)
