extends SceneTree
## Explicit local runner. A separately managed TLS endpoint would be
## required for remote players. This process never binds a public address.
const Hub = preload("res://tools/lantern/hub.gd")
var _hub := Hub.new()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" or args.size() != 2 or args[0] != "--listen" or not args[1].is_valid_int():
		printerr("Use a headless process with -- --listen <loopback port>.")
		quit(2)
		return
	var number := int(args[1])
	if number < 1024 or number > 65535 or not _hub.start(number):
		printerr("Choose an available loopback port from 1024 to 65535.")
		quit(1)
		return
	Engine.max_fps = 100
	print("Lantern relay on loopback port ", _hub.port)

func _process(_delta: float) -> bool:
	_hub.poll()
	return false

func _finalize() -> void:
	_hub.stop()
