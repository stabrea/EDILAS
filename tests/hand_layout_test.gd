extends SceneTree
## Real button and cancel paths plus the same relayout used for device cutouts.
const Layout = preload("res://ui/hand_layout.gd")
var panel:=Layout.new()
var changes: Array=[]
var cancels:=0
var checks:=0
var failed:=0

func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		failed+=1
		if failed<9:printerr("FAIL hand layout ",reason)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func press(key:String,mouse:=false)->void:
	var b:Button=panel._keys[key]
	var pt:=b.get_global_rect().get_center()
	for down:bool in [true,false]:
		if mouse:
			var ev:=InputEventMouseButton.new()
			ev.position=pt
			ev.global_position=pt
			ev.pressed=down
			ev.button_index=MOUSE_BUTTON_LEFT
			root.push_input(ev,true)
		else:
			var tap:=InputEventScreenTouch.new()
			tap.position=pt
			tap.index=0
			tap.pressed=down
			root.push_input(tap,true)
		await process_frame

func inspect(bounds:Rect2,left:bool)->void:
	panel.layout_for(bounds)
	check(bounds.encloses(panel._preview),"preview fits "+str(bounds))
	check(bounds.encloses(panel._sheet),"sheet fits "+str(bounds))
	check(not panel._sheet.intersects(panel._preview),"preview and sheet separated")
	if not panel._stack:
		check((panel._preview.position.x<panel._sheet.position.x)==left,"action side")
	var targets:Array[Rect2]=[]
	for b:Button in panel._keys.values():
		var r:=b.get_rect()
		check(bounds.encloses(r),b.name+" is inside safe bounds")
		if bounds.size.x>=640 and bounds.size.y>=360:
			check(minf(r.size.x,r.size.y)>=48,"full finger target "+b.name)
		for other:Rect2 in targets:
			check(not other.intersects(r),"no overlapping actions")
		targets.append(r)

func run()->void:
	root.size=Vector2i(1280,720)
	root.add_child(panel)
	panel.applied.connect(func(left:bool,n:int,v:int)->void:changes.append([left,n,v]))
	panel.cancelled.connect(func()->void:cancels+=1)
	await process_frame
	check(not panel.visible,"hidden at startup")
	for left:bool in [false,true]:
		for scale_factor:float in [1.,1.4,2.]:
			panel.open_layout(left,120,55,scale_factor)
			for area:Rect2 in [Rect2(0,0,1280,720),Rect2(74,6,1540,698),Rect2(35,21,1260,1136),Rect2(8,12,640,360),Rect2(8,8,720,1264),Rect2(35,15,1080,950),Rect2(0,0,320,240)]:
				inspect(area,left)
	panel.open_layout(false,100,100,1.)
	await process_frame
	await press("left")
	check(panel._left and panel._preview.position.x<panel._sheet.position.x,"mirroring")
	await press("size_more")
	await press("fade_less")
	check(changes.is_empty() and panel._percent==105 and panel._opacity==95,"draft only")
	await press("close")
	check(changes.is_empty() and cancels==1 and not panel.visible,"close discards")
	panel.open_layout(false,100,100,1.)
	await press("right")
	for i in 5:await press("size_more")
	for i in 10:await press("fade_less")
	check(panel._keys.size_more.disabled and panel._keys.fade_less.disabled,"upper and lower stops")
	await press("apply")
	check(changes==[[false,120,55]] and not panel.visible,"apply exactly once")
	panel.open_layout(true,200,1,1.)
	check(panel._percent==120 and panel._opacity==55,"load sanitizes")
	await press("reset",true)
	check(not panel._left and panel._percent==100 and panel._opacity==100,"right-hand defaults")
	await press("size_less")
	await press("size_less")
	await press("left")
	await press("apply")
	check(changes==[[false,120,55],[true,95,100]],"lower and upper stops")
	panel.open_layout(false,100,100,1.)
	var key:=InputEventKey.new()
	key.keycode=KEY_ESCAPE
	key.pressed=true
	root.push_input(key,true)
	await process_frame
	check(cancels==2 and changes.size()==2 and not panel.visible,"Escape cancels")
	panel.queue_free()
	await process_frame
	print("Hand layout ",checks," checks, ",failed," failures")
	quit(int(failed>0))
