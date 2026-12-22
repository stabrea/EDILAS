extends SceneTree

const Icons = preload("res://icons/icons.gd")
const Index = preload("res://icons/regions.gd")
const Book = preload("res://craft/book.gd")
const WEAPONS := [
	"sword", "hammer", "bow", "staff", "spear", "dagger", "axe", "crossbow", "wand",
	"shield", "throwing", "whip", "claws", "scythe", "gun", "fists", "totem", "dual"
]
const UI := [
	"bag", "build", "craft", "mark", "map", "town", "gear", "journal", "settings", "save",
	"play", "heart", "gold", "quest", "day", "book", "key", "return", "arrow", "rest",
	"vine", "spore", "earth_shield", "slam", "dive", "phase"
]
var failures := PackedStringArray()
var lookup := Icons.new()

func check(ok: bool, problem: String) -> void:
	if not ok:
		failures.append(problem)

func _initialize() -> void:
	var first := lookup.get_icon("wood") as AtlasTexture
	if first == null:
		push_error("Missing atlas or wood icon")
		quit(1)
		return
	var image := first.atlas.get_image()
	var cells: Dictionary = {}
	var hashes: Dictionary = {}
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	for key: String in Index.REGIONS:
		var sprite := lookup.get_icon(key) as AtlasTexture
		if sprite == null:
			failures.append("Missing " + key)
			continue
		var region := Rect2i(sprite.region)
		check(region.size == Vector2i.ONE * Index.CELL, "Invalid dimensions for " + key)
		check(not cells.has(region), "Overlapping cell for " + key)
		cells[region] = key
		if not bounds.encloses(region):
			failures.append("Outside imported texture for " + key + ". Reimport the atlas.")
			continue
		var tile := image.get_region(region)
		var digest := hash(tile.get_data())
		check(not hashes.has(digest), "Duplicate sprite for " + key)
		hashes[digest] = key
		var used := tile.get_used_rect()
		check(used.has_area() and used.size.x >= 12 and used.size.y >= 12, "Empty or tiny " + key)
		var colors: Dictionary = {}
		for y: int in Index.CELL:
			for x: int in Index.CELL:
				var px := tile.get_pixel(x, y)
				if px.a > 0:
					colors[px.to_rgba32()] = true
		check(colors.size() >= 4, "Palette unexpectedly reduced for " + key)
		check(tile.get_pixel(0, 0).a == 0 and tile.get_pixel(Index.CELL-1, Index.CELL-1).a == 0, "Opaque background for " + key)
		check(lookup.get_icon(key + "@4") == sprite, "Quality lookup miss for " + key)
		check(lookup.get_icon(key) == sprite, "Repeated texture creation for " + key)
	for id: String in WEAPONS:
		check(Index.REGIONS.has(id) and lookup.get_icon(id) != null, "Missing unique equipment " + id)
	check(lookup.get_icon("shield") != lookup.get_icon("earth_shield"), "Shield and Imprint conflated")
	for key: String in UI:
		check(lookup.get_icon(key) != null, "Missing UI icon " + key)
	for key: String in Icons.ALIASES:
		check(lookup.get_icon(key) != null, "Invalid alias " + key)
	for id: String in Book.BLOCKS:
		check(lookup.get_icon(id) != null, "Missing block " + id)
		for item: String in Book.BLOCKS[id][1]:
			check(lookup.get_icon(item) != null, "Missing block material " + item)
	for id: String in Book.MEALS:
		check(Index.REGIONS.has(id) and lookup.get_icon(id) != null, "Missing recipe artwork " + id)
	for id: String in Book.RECIPES:
		check(lookup.get_icon(id) != null, "Missing product " + id)
		var recipe: Dictionary = Book.RECIPES[id]
		check(lookup.get_icon(recipe.station) != null, "Missing station " + recipe.station)
		for cost: Array in recipe.cost:
			check(lookup.get_icon(cost[0]) != null, "Missing ingredient " + cost[0])
	check(lookup.get_icon("") == null and lookup.get_icon("no_such_item") == null, "Unknown key masked")
	var emblem: Image
	if ResourceLoader.exists("res://icons/emblem.png"):
		var texture := load("res://icons/emblem.png") as Texture2D
		emblem = texture.get_image()
	else:
		emblem = Image.load_from_file("res://icons/emblem.png")
	check(emblem != null and emblem.get_size() == Vector2i(256, 256), "Bad application emblem")
	if failures.is_empty():
		print("PASS icons | %d distinct sprites, %d aliases, %d blocks, %d recipes, %d UI keys, %d weapons, %d meals" % [cells.size(), Icons.ALIASES.size(), Book.BLOCKS.size(), Book.RECIPES.size(), UI.size(), WEAPONS.size(), Book.MEALS.size()])
	else:
		for message: String in failures:
			push_error(message)
	quit(0 if failures.is_empty() else 1)
