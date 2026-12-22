extends SceneTree
const Adapter = preload("res://sync/web_transfer.gd")
var failures := 0
var errors: Array[String] = []
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
func _initialize() -> void:
	var adapter := Adapter.new()
	adapter.failed.connect(func(reason: String) -> void: errors.append(reason))
	if not OS.has_feature("web"):
		check(not adapter.pick(),"native picker rejected")
		check(not adapter.download(PackedByteArray([1])),"native download rejected")
		check(errors.size() == 2,"both unsupported paths report errors")
		adapter.cancel_pending()
		check(not adapter._busy,"cancel on idle is safe")
	print("Web adapter native guards: 4 checks, %d failures" % failures)
	quit(0 if failures == 0 else 1)
