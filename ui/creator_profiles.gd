extends SubViewport
## One strip for up to four portraits. The wardrobe uses the default looks.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Appearance = preload("res://actors/appearance.gd")
# Give every scarf room to extend into transparent gutters. Only the central
# portion is displayed, keeping the trailing fabric out of adjacent portraits.
const CELL := Vector2i(288,150)
const CROP := 150
var looks: Array[Dictionary] = []
var frames_until_paint := 0

func _ready() -> void:
	if looks.is_empty():
		for i: int in 4:
			looks.append(Appearance.preset(i))
	size = Vector2i(CELL.x*looks.size(),CELL.y)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Let the first visible records appear before building the rigs below the fold.
	for frame: int in frames_until_paint:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var lens := Camera3D.new()
	lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	lens.size = 0.82
	lens.current = true
	add_child(lens)
	lens.position = Vector3(0,1.567,3)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bed4e6")
	env.ambient_light_energy = 0.72
	lens.environment = env
	for dir: Vector3 in [Vector3(-3.6,4.8,5.4),Vector3(2.0,2.4,-3.0)]:
		var key := DirectionalLight3D.new()
		key.light_color = Color("#ffe7c7") if dir.z>0 else Color("#ffca78")
		key.light_energy = 1.5
		add_child(key)
		key.look_at_from_position(dir,Vector3.ZERO,Vector3.UP)
	for i: int in looks.size():
		var hero := Hero.new()
		add_child(hero)
		hero.configure(looks[i],true)
		hero.position.x = (i-(looks.size()-1)*0.5)*lens.size*float(CELL.x)/CELL.y
		hero.rotation.y = 0.19 if i<2 else -0.19
	render_target_update_mode = SubViewport.UPDATE_ONCE

func portrait(index: int) -> AtlasTexture:
	var region := AtlasTexture.new()
	region.atlas = get_texture()
	region.region = Rect2(index*CELL.x+(CELL.x-CROP)*0.5,0,CROP,CELL.y)
	region.filter_clip = true
	return region
