extends RefCounted

const DYES := ["Hearth","River","Briar","Dusk"]
const PINS := ["Plain","Sun leaf","Moonstone"]
const COLORS := [Color("#e06241"),Color("#478e93"),Color("#81a15d"),Color("#a278bb")]
static var _sheets: Dictionary = {}
static var _recent: Array[String] = []

static func safe(value: Variant) -> int:
	return value if value is int and value>=0 and value<DYES.size()*PINS.size() else 0

static func fabric(sheet: String, style: int) -> Texture2D:
	var key := "%s_%d" % [sheet,floori(style/float(PINS.size()))]
	if not _sheets.has(key):
		_sheets[key] = load("res://actors/cloaks/"+key+".png")
		if _recent.size() == 4:
			_sheets.erase(_recent.pop_front())
	_recent.erase(key)
	_recent.append(key)
	return _sheets[key]

static func pin(c: CanvasItem, at: Vector2, style: int, tint: Color) -> void:
	var kind := style % PINS.size()
	if kind == 0: return
	at = at.round()
	c.draw_rect(Rect2(at-Vector2(3,2),Vector2(6,5)), Color("#39303e")*tint)
	if kind == 1:
		c.draw_colored_polygon(PackedVector2Array([at+Vector2(-3,2),at+Vector2(-1,-2),at+Vector2(4,-4),at+Vector2(2,1)]),Color("#fed373")*tint)
		c.draw_line(at-Vector2(1,-1),at+Vector2(2,-2),Color("#b27a3d")*tint)
	else:
		c.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-4),at+Vector2(3,0),at+Vector2(0,4),at+Vector2(-3,0)]),Color("#82e3eb")*tint)
		c.draw_rect(Rect2(at-Vector2(1,2),Vector2(2,2)),Color("#e5fff8")*tint)
