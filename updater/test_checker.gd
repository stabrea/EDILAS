extends SceneTree
const Checker = preload("res://updater/checker.gd")
var count := 0
var result: Dictionary = {}
func receive(value: Dictionary) -> void:
 count += 1
 result = value
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var c := Checker.new()
 root.add_child(c)
 c.completed.connect(receive)
 if c.check("","",7).get("state") != "unconfigured":
  printerr("FAIL empty config")
  quit(1)
  return
 if c.check("bad/owner","valid",7).get("state") != "error":
  printerr("FAIL invalid config")
  quit(1)
  return
 c._busy = true
 c._finished(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
 if count != 1 or result.get("state") != "error" or c.checking():
  printerr("FAIL network error")
  quit(1)
  return
 c._busy = true
 c._finished(HTTPRequest.RESULT_SUCCESS,404,PackedStringArray(),PackedByteArray())
 if count != 2 or result.get("state") != "error" or not str(result.get("message")).contains("404"):
  printerr("FAIL http error")
  quit(1)
  return
 c._busy = false
 c._finished(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),PackedByteArray())
 if count != 2:
  printerr("FAIL cancelled callback")
  quit(1)
  return
 c.queue_free()
 print("Checker checks 5 failures 0")
 quit(0)
