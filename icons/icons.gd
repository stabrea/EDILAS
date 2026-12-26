extends RefCounted

## ID lookup stays independent of English names, price and quality.
## Panel rows may request an unknown key. In that case reserve no icon space.
const Index = preload("res://icons/regions.gd")
const SHEET := "res://icons/atlas.png"
const ALIASES := {
	"mortar": "stone", "fired_brick": "wall",
	"armor": "chain_mail", "strength": "sword", "mana": "essence",
	"crafting": "craft", "cooking": "stew", "farming": "garden_fork",
	"fishing": "fish", "exploration": "map", "foraging": "herb",
	"combat": "sword", "mining": "prospector_pick", "social": "heart",
	"hearth": "campfire", "trade": "gold", "inventory": "bag",
	"shop": "gold", "tavern": "ale", "recipes": "craft", "buildings": "build",
	"home": "town", "sleep": "rest", "seedling": "seed", "market": "gold",
	"skills": "book", "journal_page": "journal", "dungeon": "key",
	"equipment": "gear", "chop": "wood", "health": "heart", "sun": "day",
	"back": "return", "exit": "door", "new": "play", "continue": "play",
	"currency": "gold", "hand": "craft", "house": "town", "bar": "ale",
	"str": "sword", "agi": "bow", "vit": "heart", "int": "staff",
	"per": "map", "res": "waystone", "daily": "quest", "xp": "mark",
	"stamina": "lightning", "rank": "mark", "time": "day",
	"ward": "earth_shield", "mushroom": "spore", "tree": "wood", "bush": "berry",
	"heal": "poultice", "warrior": "sword", "merchant": "gold",
	"miner": "prospector_pick", "farmer": "garden_fork", "beast": "hide",
	"alchemist": "tonic", "scholar": "book", "shadow": "veil_cloak",
	"architect": "build", "imprint": "mark", "skill": "mark"
}

var _sheet: Texture2D
var _cache: Dictionary[String, AtlasTexture] = {}
static var _apple: ImageTexture

static func _apple_icon() -> ImageTexture:
	if _apple:
		return _apple
	const PALETTE := {
		"#":Color("21162c"), "s":Color("681d39"), "d":Color("b3243b"),
		"r":Color("e9433f"), "h":Color("ff8559"), "H":Color("fff0bc"),
		"b":Color("82422c"), "B":Color("edac65"), "g":Color("2a7243"),
		"L":Color("79b34c"), "M":Color("d4ee71")
	}
	const ART := [
		"........................",
		"..............#######...",
		".........###.#LMMLLg#...",
		".........#B##LMMLgg#....",
		"..........#b#Lgggg#.....",
		"..........#Bgg####......",
		".....#####.##.#####.....",
		"....#hhhhh#b##rrrrr#....",
		"...#hHHhhhrbrrrrrrrd#...",
		"..#hHHHhrrrrrrrrrhhdd#..",
		"..#hHHhrrrrrrrrrrrhdd#..",
		"..#hhhrrrrrrrrrrrrrdd#..",
		"..#hhrrrrrrrrrrrrrddd#..",
		"..#hrrrrrrrrrrrrrdddd#..",
		"..#hrrrrrrrrrrrrdddds#..",
		"...#rrrrrrrrrrrdddds#...",
		"...#rrrrrrrrrdddddds#...",
		"...#drrrrrrdddddddss#...",
		"....#ddddddddddddss#....",
		"....#sdddddddsddsss#....",
		".....#ssdddsssssss#.....",
		"......#sssss##sss#......",
		".......#####..###.......",
		"........................",
	]
	var pixels := Image.create_empty(Index.CELL,Index.CELL,false,Image.FORMAT_RGBA8)
	for y: int in ART.size():
		var line: String = ART[y]
		for x: int in line.length():
			if line[x]!=".":
				pixels.set_pixel(x,y,PALETTE[line[x]])
	_apple = ImageTexture.create_from_image(pixels)
	return _apple

func _init() -> void:
	if ResourceLoader.exists(SHEET):
		_sheet = load(SHEET) as Texture2D
	elif FileAccess.file_exists(SHEET):
		# Running a source checkout directly before the first editor import.
		var image := Image.load_from_file(SHEET)
		if image != null and not image.is_empty():
			_sheet = ImageTexture.create_from_image(image)
	if _sheet == null:
		push_error("Missing EDILAS icon atlas at " + SHEET)

func get_icon(id: String) -> Texture2D:
	var key := id.get_slice("@", 0)
	if key == "apple":
		return _apple_icon()
	if not Index.REGIONS.has(key):
		key = ALIASES.get(key, key)
	if _sheet == null or not Index.REGIONS.has(key):
		return null
	if not _cache.has(key):
		var n: int = Index.REGIONS[key]
		var cell := Vector2(n % Index.COLUMNS, floori(float(n) / Index.COLUMNS))
		var sprite := AtlasTexture.new()
		sprite.atlas = _sheet
		sprite.region = Rect2(cell * Index.CELL, Vector2.ONE * Index.CELL)
		sprite.filter_clip = true
		_cache[key] = sprite
	return _cache[key]
