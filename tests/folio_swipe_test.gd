extends SceneTree
const Folio=preload("res://ui/folio.gd")
const Icons=preload("res://icons/icons.gd")
const Actors=preload("res://actors/actors.gd")
var fails:=0
func check(ok:bool,label:String)->void:
 if not ok:
  fails+=1
  printerr("FAIL folio swipe ",label)
func _initialize()->void:
 _run.call_deferred()
func _run()->void:
 var shell:=Control.new()
 shell.size=Vector2(1280,720)
 root.add_child(shell)
 var page:=Folio.new()
 shell.add_child(page)
 page.setup(Icons.new(),Actors.new())
 page.set_touch_mode(true)
 var items:=[]
 for i:int in 15: items.append({"id":"r%d"%i,"label":"Row %d"%i,"detail":"A test entry"})
 page.open_panel("root:transfer",{"title":"Transfer","rows":items},1.0)
 for i:int in 12: await process_frame
 var selected:=[""]
 page.selected.connect(func(id:String)->void:selected[0]=id)
 var start:Vector2=page.rows[2].get_global_rect().get_center()
 var press:=InputEventScreenTouch.new()
 press.index=0
 press.position=start
 press.pressed=true
 root.push_input(press,true)
 await process_frame
 for i:int in 10:
  var drag:=InputEventScreenDrag.new()
  drag.index=0
  drag.position=start+Vector2(0,-12*(i+1))
  drag.relative=Vector2(0,-12)
  drag.screen_relative=drag.relative
  root.push_input(drag,true)
  await process_frame
 var release:=InputEventScreenTouch.new()
 release.index=0
 release.position=start+Vector2(0,-120)
 release.pressed=false
 root.push_input(release,true)
 for i:int in 4: await process_frame
 check(page.scroll.scroll_vertical>0,"drag starting on row scrolls")
 check(selected[0]=="","drag does not activate row")
 shell.queue_free()
 await process_frame
 print("Folio swipe failures ",fails)
 quit(1 if fails else 0)
