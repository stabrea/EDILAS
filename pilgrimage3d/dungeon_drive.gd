extends Node3D
## Render only the latest dial reading. The scene can enter mid-puzzle or
## receive another move before the last one settles. Neither restarts the rule.
const TRAVEL := 0.36
var _from := Vector2.ZERO
var _reading := Vector2.ZERO
var _target := Vector2.INF
var _time := 0.0
var _hoist := false

func _ready() -> void:
	# The engine enables _process when entering the scene tree. Only
	# a moving hoist or a tank has an interpolated reading.
	set_process(false)

func indicate(value: Vector2, hoist: bool, still: bool) -> void:
	if value==_target and (not still or _reading==value):
		return
	var snap := still or not _target.is_finite() or not is_inside_tree()
	_hoist = hoist
	_target = value
	_from = _reading
	_time = 0
	if snap:
		_paint(value)
	set_process(not snap)

func _process(dt: float) -> void:
	if not _target.is_finite():
		set_process(false)
		return
	_time = minf(TRAVEL,_time+dt)
	if _time>=TRAVEL:
		_paint(_target)
		set_process(false)
	else:
		_paint(_from.lerp(_target,smoothstep(0.0,TRAVEL,_time)))

func _paint(value: Vector2) -> void:
	_reading = value
	if _hoist:
		var lift := value.x*0.112
		$Basket.position = Vector3(0.11,0.5+lift,0.1)
		$Drum.rotation.z = lift/0.205
		$Pinion.rotation.z = PI/8.0-$Drum.rotation.z*1.5
		$Tether.scale.y = maxf(0.01,1.0-lift)
		$ReturnWeight.position.y = 1.37-lift
	else:
		for i in 2:
			var amount := value[i]
			var liquid := get_node("Fluid%d"%i) as Node3D
			liquid.visible = amount>0.01
			liquid.scale.y = maxf(0.001,amount)
			var float_ring := get_node_or_null("Float%d"%i) as Node3D
			if float_ring:
				float_ring.position.y = 0.404+amount*0.165
