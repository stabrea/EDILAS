extends Control
## Self-contained portrait studio. No game-world lights or actors enter this viewport.
const Hero = preload("res://pilgrimage3d/hero.gd")
const Stone = preload("res://ui/creator_sanctum.gd")
const GOLD := Color("#ffd581")
var yaw := -0.32
var is_zoomed := false
var reduced := false
var _camera: Camera3D
var _world: SubViewport
var _texture: TextureRect
var _model: Hero
var _elapsed := 0.0
var _dragging := false
var _pointer := -1
var _glow := GradientTexture2D.new()

func _ready() -> void:
	mouse_default_cursor_shape = CURSOR_DRAG
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = false
	_glow.width = 128
	_glow.height = 128
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5,0.5)
	_glow.fill_to = Vector2(1.0,0.5)
	_glow.gradient = Gradient.new()
	_glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	_world = SubViewport.new()
	_world.name = "Portrait"
	_world.own_world_3d = true
	_world.transparent_bg = true
	_world.handle_input_locally = false
	_world.msaa_3d = Viewport.MSAA_2X
	_world.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_world)
	_texture = TextureRect.new()
	_texture.texture = _world.get_texture()
	_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture.texture_filter = TEXTURE_FILTER_LINEAR
	_texture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_texture)
	_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 28.0
	_camera.near = 0.05
	_camera.far = 24.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b3c7da")
	env.ambient_light_energy = 0.39
	_camera.environment = env
	_world.add_child(_camera)
	_light(Vector3(-4.7,5.4,4.8),Color("#ffead0"),1.37)
	_light(Vector3(4,1.9,3.2),Color("#b4d5ff"),0.43)
	_light(Vector3(2.5,3.8,-4.5),Color("#ffd49b"),1.48)
	var stone := Stone.new()
	_world.add_child(stone)
	_model = Hero.new()
	_world.add_child(_model)
	resized.connect(_arrange)
	visibility_changed.connect(_visibility)
	_arrange()
	_visibility()

func _light(origin: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	_world.add_child(light)
	light.look_at_from_position(origin,Vector3.UP,Vector3.UP)

func _arrange() -> void:
	var density := minf(1.65,1152.0/maxf(1.0,maxf(size.y,size.x)))
	_world.size = Vector2i((size*density).round()).maxi(2)
	var height := maxf(0.70,0.62*size.y/maxf(size.x,1.0)) if is_zoomed else maxf(2.63,1.78*size.y/maxf(size.x,1.0))
	var distance := height*0.5/tan(deg_to_rad(_camera.fov*0.5))
	var center := Vector3.UP*(1.634 if is_zoomed else 0.855)
	_camera.look_at_from_position(center+Vector3(0,0.02 if is_zoomed else 0.145,1).normalized()*distance,center,Vector3.UP)
	_invalidate()

func _visibility() -> void:
	_dragging = false
	_pointer = -1
	var moving := is_visible_in_tree() and not reduced
	set_process(moving)
	_world.render_target_update_mode = SubViewport.UPDATE_ALWAYS if moving else SubViewport.UPDATE_DISABLED
	_invalidate()

func _invalidate() -> void:
	if is_visible_in_tree():
		if reduced:
			_world.render_target_update_mode = SubViewport.UPDATE_ONCE
		queue_redraw()

func refresh(look: Dictionary, still: bool) -> void:
	reduced = still
	_model.configure(look,true)
	_model.rotation.y = yaw
	_pose()
	_visibility()

func _pose() -> void:
	# Rest on an open-eyed frame when the player opts out of motion.
	var t := 0.0 if reduced else _elapsed
	_model.pose(t,0.0,"idle",0.0)
	if reduced or not is_zoomed or _dragging or _pointer>=0:
		return
	var phase := fposmod(t,13.87)
	var glance := smoothstep(3.56,4.08,phase)-smoothstep(6.25,7.22,phase)
	var settle := smoothstep(7.3,8.12,phase)-smoothstep(11.55,12.83,phase)
	_model._head.rotation.y += 0.118*glance-0.071*settle
	_model._head.rotation.z += 0.034*glance
	_model._head.rotation.x -= 0.026*settle

func _process(delta: float) -> void:
	_elapsed += minf(delta,0.1)
	_pose()

func zoom(close: bool) -> void:
	is_zoomed = close
	_arrange()

func turn(amount: float) -> void:
	yaw = wrapf(yaw+amount,-PI,PI)
	_model.rotation.y = yaw
	_invalidate()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _pointer < 0:
			_pointer = event.index
		elif not event.pressed and _pointer == event.index:
			_pointer = -1
	elif event is InputEventScreenDrag and event.index == _pointer:
		turn(event.relative.x*TAU/maxf(size.x,1.0))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging and _pointer < 0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		turn(event.relative.x*TAU/maxf(size.x,1.0))
	else:
		return
	accept_event()

func _aura(center: Vector2, extent: Vector2, tint: Color) -> void:
	draw_texture_rect(_glow,Rect2(center-extent,extent*2.0),false,tint)

func _draw() -> void:
	if size.x<1 or size.y<1:
		return
	var center := Vector2(size.x*0.5,size.y*(0.45 if is_zoomed else 0.32))
	var radius := minf(size.x*0.41,size.y*0.265)
	var teal := Color("#4b8f91")
	var pale := Color("#ffc87b")
	_aura(center+Vector2(0,radius*0.6),Vector2(radius*1.8,radius*2.7),Color(teal,0.36))
	_aura(center,Vector2.ONE*radius*1.28,Color(pale,0.28))
	_aura(Vector2(size.x*0.5,size.y*0.92),Vector2(size.x*0.49,size.y*0.11),Color("#020a12f0"))
	for r: float in [1.0,1.04]:
		draw_arc(center,radius*r,0,TAU,144,Color(GOLD,0.27 if r==1.0 else 0.13),1.0,true)
	for i: int in 72:
		var ray := Vector2.from_angle(TAU*float(i)/72)
		var star := center+ray*radius*1.04
		if i%9 == 0:
			var side := ray.orthogonal()*radius*0.016
			draw_colored_polygon(PackedVector2Array([star-ray*radius*.055,star-side,star+ray*radius*.055,star+side]),Color(GOLD,0.78))
			_aura(star,Vector2.ONE*12,Color(GOLD,0.21))
		else:
			draw_line(star,star-ray*radius*(0.061 if i%3==0 else 0.021),Color(GOLD,0.34),1.0,true)
	for i: int in 52:
		var p := size*Vector2(fposmod(i*.67854+.18,1),fposmod(i*.41713+.43,1))
		if i%5==0:
			_aura(p,Vector2.ONE*9.0,Color(GOLD,0.23))
		draw_circle(p,1.45 if i%5==0 else 0.8,Color(GOLD,0.38 if i%3==0 else 0.66),true,-1.0,true)
