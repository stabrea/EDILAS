extends GridContainer
## Numbered blank leaves. Only slots the archive reported empty get a button.
const Entry = preload("res://title/menu_button.gd")
const Profiles = preload("res://ui/creator_profiles.gd")
const DISPLAY: Font = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("#ffda90")
const MIST := Color("#bbd2cf")
var _gap := 8
var _tile_width := 96.0
var _back: Button

func configure(back: Button, factor: float, target: float) -> void:
	_back = back
	_gap = roundi(8 * factor)
	add_theme_constant_override("h_separation",_gap)
	add_theme_constant_override("v_separation",_gap)
	_tile_width = maxf(91 * factor,target)
	size_flags_horizontal = SIZE_EXPAND_FILL
	resized.connect(arrange)

func arrange() -> void:
	var count := get_child_count()
	if not count or not is_inside_tree():
		return
	columns = clampi(floori((size.x+_gap)/(_tile_width+_gap)),1,mini(count,4))
	for i: int in count:
		var b := get_child(i) as Button
		var above := get_child(i-columns) if i>=columns else _back
		var below := get_child(i+columns) if i+columns<count else _back
		b.focus_neighbor_top = b.get_path_to(above)
		b.focus_neighbor_bottom = b.get_path_to(below)
		b.focus_neighbor_left = b.get_path_to(get_child(i-1)) if i%columns else b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(get_child(i+1)) if i%columns<columns-1 and i+1<count else b.get_path_to(b)

static func draw_slot(b: Button, number: String, factor: float) -> void:
	var hot := b.has_focus() or b.is_hovered()
	var ink := GOLD if hot else MIST
	var k := minf(factor,minf(b.size.x/94.0,b.size.y/72.0))
	var mid := b.size*0.5
	# A small, inset leaf with the same brass compass motif as the title.
	if hot:
		b.draw_rect(Rect2(Vector2.ZERO,b.size).grow(-5*k),Color(GOLD,0.35),false,1.0)
	var point := mid-Vector2(21,0)*k
	Entry.diamond(b,point,Vector2(14,16)*k,Color(ink,0.82 if hot else 0.46),false)
	for d: Vector2 in [Vector2.RIGHT,Vector2.UP]:
		b.draw_line(point-d*6*k,point+d*6*k,ink,1.8*k,true)
	Entry.write(b,DISPLAY,number,mid+Vector2(16,0)*k,roundi(26*k),ink)

static func portraits(host: Node, entries: Array) -> Dictionary:
	# One render per four distinct looks, even when a player has all 12 saves.
	var looks: Array[Dictionary] = []
	var ids := {}
	for entry: Dictionary in entries:
		if entry.has("look"):
			if not looks.has(entry.look):
				looks.append(entry.look)
			ids[entry.id] = looks.find(entry.look)
	var images: Array[AtlasTexture] = []
	for first: int in range(0,looks.size(),4):
		var strip := Profiles.new()
		strip.looks = looks.slice(first,first+4)
		strip.frames_until_paint = first
		host.add_child(strip)
		for i: int in strip.looks.size():
			images.append(strip.portrait(i))
	var result := {}
	for id: String in ids:
		result[id] = images[ids[id]]
	return result
