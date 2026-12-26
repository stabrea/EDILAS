extends RefCounted
## Shared palette and uncolored strokes for the Hearthside HUD. Rasterize
## each silhouette once, then tint it in the canvas batch at draw time.
const DISPLAY = preload("res://fonts/Cinzel.ttf")
const GOLD := Color("ffda89")
const INK := Color("0d1b20")
const PEARL := Color("fff5de")
const QUIET := Color("c2d0ca")
const RULE := Color(0.906,0.776,0.502,0.42)
const ICON := Color("fff0c7")
const SIZE := 128
const PATHS := {
	"save":"M5 5H29L35 11V35H5Z M13 5V15H26V5 M11 35V22H29V35 M23 8V12",
	"menu": "M6 9H34 M6 20H34 M6 31H34",
	"bag": "M7 30V15Q7 8 14 8H26Q33 8 33 15V30Q33 35 28 35H12Q7 35 7 30Z M14 8V6Q14 3 18 3H22Q26 3 26 6V8 M8 15Q20 25 32 15 M17 21V25H23V21 M12 33V26 M28 33V26",
	"pin": "M20 3L34 18L20 35L6 18Z M20 11L25 18L20 25L15 18Z",
	"journal": "M19 10Q10 5 4 8V32Q11 29 19 34L21 34Q28 29 36 32V8Q29 5 21 10V33 M10 14L14 15 M10 20L14 21 M26 7V18L29 15L32 17V7",
	"map": "M4 10L14 5L26 10L36 5V30L26 35L14 30L4 35Z M14 6V30 M26 10V34",
	"close": "M9 9L31 31 M31 9L9 31",
	"swap": "M5 14H34L27 6 M35 26H6L13 34",
	"mark": "M20 2Q21 18 37 20Q21 21 20 38Q18 22 3 20Q19 18 20 2Z M30 5V13 M26 9H34 M10 28V35 M6 32H14",
	"next": "M14 10L4 20L14 30 M26 10L36 20L26 30 M20 16L23 20L20 24L17 20Z",
	"sword": "M13 22L28 7L36 4L33 12L18 27Z M9 19L21 31 M14 26L6 34 M4 31L9 36 M18 22L31 9",
	"shield": "M20 4L34 10V19Q34 30 20 36Q6 30 6 19V10Z M20 9L29 13Q30 24 20 31Z",
	"roll": "M13 6Q29 2 34 16Q38 30 21 34Q11 36 6 27 M6 27L6 34 M6 27H14 M5 13H18L12 19H26L18 25",
	"heavy": "M9 16L25 3L36 16L19 28Z M15 11L25 23 M16 23L5 33L8 36L20 26",
	"cup": "M6 13H28L26 30Q25 34 21 34H13Q9 34 8 30Z M28 16Q36 13 36 20Q36 26 27 26 M13 4L12 8 M20 3L19 7",
	"bucket": "M6 15H34L30 34Q20 37 10 34Z M9 14Q9 3 20 3Q31 3 31 14 M9 22H31 M10 30H30 M16 21L17 34 M24 21L23 34",
	"chat": "M8 6H32Q36 6 36 11V23Q36 28 32 28H22L12 35V28H8Q4 28 4 23V11Q4 6 8 6Z M11 14H29 M11 21H22",
	"plus": "M9 20H31 M20 9V31",
	"minus": "M9 20H31",
	"right": "M15 8L27 20L15 32",
	"back": "M25 8L13 20L25 32",
	"more": "M6 20H9 M18 20H21 M30 20H33",
	"bolt": "M22 3L7 23H17L15 37L33 16H22Z",
	"food": "M28 24Q35 18 34 7Q22 4 16 10Q8 17 13 23L6 30Q2 30 3 34Q4 38 8 36Q12 38 12 33L18 26Q22 30 28 24Z M16 11Q24 11 28 19",
	"heart": "M20 35C14 29 1 21 3 12C5 3 15 3 20 11C25 3 35 3 37 12C39 21 26 29 20 35Z",
	"coin": "M4 20A16 16 0 1 1 36 20A16 16 0 1 1 4 20 M20 10L27 20L20 30L13 20Z",
	"sliders": "M5 10H13 M21 10H35 M5 30H21 M29 30H35 M13 10A4 4 0 1 0 21 10A4 4 0 1 0 13 10 M21 30A4 4 0 1 0 29 30A4 4 0 1 0 21 30",
	"arrow": "M8 20H32 M22 10L32 20L22 30",
	"clock": "M3 20A17 17 0 1 1 37 20A17 17 0 1 1 3 20 M20 10V20L27 24",
	"door": "M6 35H34 M10 34V14A10 10 0 0 1 30 14V34 M15 34V12L26 9V34 M21 22H22",
	"forge": "M5 12H13L16 8H32V16H27Q21 18 22 22Q23 28 30 29V33H11V29Q19 26 16 20Q7 19 5 12Z M16 13H26 M10 3L12 6 M5 6L8 8",
	"hand": "M12 23V9A2.5 2.5 0 0 1 17 9V18 M17 9V5.5A2.5 2.5 0 0 1 22 5.5V18 M22 9A2.5 2.5 0 0 1 27 9V19 M27 13A2.5 2.5 0 0 1 32 13V23Q32 28 28 32V36H16V33L5 21Q3 16 8 18L12 23",
	"settings": "M17 3H23L24 7L29 9L33 7L36 12L33 16L34 21L37 24L34 30L29 29L25 32L23 37H17L15 32L11 29L6 30L3 24L6 21L7 16L4 12L7 7L11 9L16 7Z M14 20A6 6 0 1 1 26 20A6 6 0 1 1 14 20",
	"axe": "M5 32L28 5L32 8L9 36Z M16 17L9 13L16 5L22 11 M27 14Q31 16 36 16Q36 25 26 31Q24 24 20 22Z M33 17Q32 23 25 27",
	"fire": "M20 36C5 36 4 22 10 12Q10 17 15 19Q13 8 23 3Q22 10 27 15L29 10C38 25 33 36 20 36Z M20 36Q12 33 18 24L20 27L23 21Q31 31 20 36Z",
	"default": "M20 3L34 20L20 37L6 20Z M20 13V22 M20 27V28",
}

const ALIASES := {
	"guard":"shield", "attack":"sword", "strike":"sword", "draw":"sword",
	"cast":"mark", "imprint":"mark", "dodge":"roll", "switch":"swap", "talk":"chat",
	"inventory":"bag", "pack":"bag", "interact":"hand", "use":"hand", "well":"bucket",
	"pause":"menu", "gear":"shield", "craft":"forge", "page":"more", "layout":"sliders",
	"home":"door", "exit":"door", "enter":"door", "hearth":"fire", "tree":"axe",
}
static var _icons: Dictionary = {}

static func _heart(full: bool) -> String:
	var s := '<defs><linearGradient id="ruby" x1="0" y1="0" x2="0.25" y2="1">'
	s += '<stop offset="0" stop-color="#ff9886"/><stop offset=".45" stop-color="#f5584e"/><stop offset="1" stop-color="#af242d"/></linearGradient></defs>'
	s += '<path d="%s" stroke="#2c1714" stroke-width="5" stroke-linejoin="round" fill="#321b24"/>' % PATHS.heart
	var paint := 'fill="url(#ruby)" stroke="#ffdc91"' if full else 'fill="#141f26" stroke="#f5dab0" stroke-opacity=".565"'
	s += '<path d="%s" stroke-width="1.8" %s/>' % [PATHS.heart,paint]
	if full:
		s += '<path d="M8 15Q10 9 14 11" fill="none" stroke="#ffeed5" stroke-width="3" stroke-linecap="round"/>'
	return s

static func icon(id: String) -> Texture2D:
	var key: String = ALIASES.get(id,id)
	if not PATHS.has(key) and key != "heart_full" and key != "heart_empty":
		key = "default"
	if not _icons.has(key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 40 40">' % [SIZE,SIZE]
		if key == "heart_full" or key == "heart_empty":
			svg += _heart(key == "heart_full")
		else:
			svg += '<path d="%s" fill="none" stroke="#ffffff" stroke-width="%s" stroke-linejoin="round" stroke-linecap="round"/>' % [PATHS[key],"5" if key=="more" else "2.3"]
		svg += "</svg>"
		var img := Image.new()
		if img.load_svg_from_string(svg) != OK:
			push_error("Cannot rasterize HUD icon " + key)
			return null
		img.fix_alpha_edges()
		img.generate_mipmaps()
		_icons[key] = ImageTexture.create_from_image(img)
	return _icons[key]

static func draw(c: CanvasItem, id: String, r: Rect2, tint: Color = ICON) -> void:
	var texture := icon(id)
	if texture:
		c.draw_texture_rect(texture,r,false,tint)

static func glyph(c: CanvasItem, id: String, center: Vector2, size: float, tint: Color = ICON) -> void:
	var extent := Vector2.ONE * size
	draw(c,id,Rect2(center - extent * 0.5,extent),tint)
