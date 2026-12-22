extends SceneTree
const Download = preload("res://updater/download.gd")
var failures := 0
var checks := 0
var result: Dictionary = {}
func check(ok: bool, label: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  printerr("FAIL ",label)
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 # Never touch a user's normal application data directory.
 if not ProjectSettings.globalize_path("user://").contains("EDILAS_QA_checks-"):
  printerr("FAIL isolated QA namespace required")
  quit(1)
  return
 var node := Download.new()
 root.add_child(node)
 node.finished.connect(func(d: Dictionary) -> void: result = d)
 var base := "user://updates"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base))
 var tag := Crypto.new().generate_random_bytes(16).hex_encode()
 var path := base + "/stage-" + tag + ".apk"
 var file := FileAccess.open(path,FileAccess.WRITE)
 file.store_buffer("hello".to_utf8_buffer()); file.close()
 node._stage = path
 node._busy = true
 node._size = 5
 node._digest = "hello".sha256_text()
 node._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
 check(result.get("state") == "ready" and result.get("path") == path,"matching bytes retained")
 check(FileAccess.file_exists(path),"ready file persists")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 file = FileAccess.open(path,FileAccess.WRITE)
 file.store_buffer("wrong".to_utf8_buffer()); file.close()
 node._stage = path
 node._busy = true
 node._size = 5
 node._digest = "hello".sha256_text()
 result.clear()
 node._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
 check(result.get("state") == "error" and not FileAccess.file_exists(path),"bad digest rejected and stage removed")
 file = FileAccess.open(path,FileAccess.WRITE)
 file.store_buffer("hello".to_utf8_buffer()); file.close()
 node._stage = path
 node._busy = true
 node._size = 6
 node._digest = "hello".sha256_text()
 result.clear()
 node._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
 check(result.get("state") == "error" and not FileAccess.file_exists(path),"bad size rejected")
 file = FileAccess.open(path,FileAccess.WRITE)
 file.store_buffer("held".to_utf8_buffer()); file.close()
 check(not node.discard_retained(path,true) and FileAccess.file_exists(path),"installer pending retains file")
 node._busy = true
 check(not node.discard_retained(path,false) and FileAccess.file_exists(path),"active download retains file")
 node._busy = false
 check(not node.discard_retained("user://updates/../other.apk",false),"foreign path refused")
 check(node.discard_retained(path,false) and not FileAccess.file_exists(path),"explicit discard removes owned file")
 node.queue_free()
 await process_frame
 print("Download file tests ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
