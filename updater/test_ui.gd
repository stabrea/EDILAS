extends SceneTree
class Game extends "res://main.gd":
 func _release_source() -> Variant:
  return {"owner":"","repo":""}
var failures := 0
func check(ok: bool, label: String) -> void:
 if not ok:
  failures += 1
  printerr("FAIL ",label)
func _initialize() -> void:
 _run.call_deferred()
func _frames() -> void:
 for i in 6:
  await process_frame
func _run() -> void:
 var g := Game.new()
 g.testing = true
 root.add_child(g)
 await _frames()
 g._open("root:settings")
 check(g.folio.rows.any(func(b: Button) -> bool: return b.get_meta("id") == "page:updates"),"title settings update entry")
 g._select("page:updates")
 check(g.stack.back() == "root:updates","title update screen")
 g._select("check_update")
 check(g.pages.update_status == "No official release source is configured.","honest unconfigured status")
 g.stack.clear()
 g.session.begin(1,1927,1)
 g.s = g.session.s
 g._open("root:settings")
 check(g.folio.rows.any(func(b: Button) -> bool: return b.get_meta("id") == "page:updates"),"game settings update entry")
 g._select("page:updates")
 g._select("check_update")
 check(g.pages.update_status == "No official release source is configured.","game check unconfigured")
 await g.music.shutdown()
 g.queue_free()
 await _frames()
 await create_timer(0.25,true,false,true).timeout
 print("Updater UI: ",failures," failures")
 quit(1 if failures else 0)
