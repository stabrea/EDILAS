extends SceneTree
const Download = preload("res://updater/download.gd")
var n := 0
var failures := 0
func check(ok: bool, label: String) -> void:
 n += 1
 if not ok:
  failures += 1
  printerr("FAIL ",label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 if not ProjectSettings.globalize_path("user://").contains("EDILAS_QA_checks-"):
  printerr("FAIL isolated QA namespace required"); quit(1); return
 var port := OS.get_environment("EDILAS_TEST_HTTP_PORT")
 if not port.is_valid_int():
  printerr("FAIL EDILAS_TEST_HTTP_PORT is required"); quit(1); return
 var node := Download.new(); root.add_child(node)
 var url := "http://127.0.0.1:" + port
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://updates"))
 for spec: Array in [["/ok", "hello".sha256_text(),"ready"],["/bad", "hello".sha256_text(),"error"],["/large", "hello".sha256_text(),"error"]]:
  node._stage = "user://updates/stage-" + Crypto.new().generate_random_bytes(16).hex_encode() + ".apk"
  var path: String = node._stage
  node._size = 5; node._digest = spec[1]; node._busy = true
  check(node._request(url + spec[0]) == OK,"start request")
  var result: Dictionary = await node.finished
  check(result.get("state") == spec[2],"status " + spec[0])
  if spec[2] == "ready":
   check(FileAccess.get_file_as_bytes(path) == "hello".to_utf8_buffer(),"download bytes")
   DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
  else:
   check(not FileAccess.file_exists(path),"failed stage removed")
 node.queue_free(); await process_frame
 print("Download HTTP ",n," checks, ",failures," failures")
 quit(1 if failures else 0)
