extends SceneTree
## Hit tests use a disposable Touch control with real InputMap events.
const Touch=preload("res://ui/touch.gd")
var t:=Touch.new()
var checks:=0
var failures:=0
var contacts:={}
var signals:Array[String]=[]

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failures<15:printerr("FAIL hearth touch ",label)
		failures+=1

func send(index:int,p:Vector2,down:bool,cancelled:bool=false)->void:
	var e:=InputEventScreenTouch.new()
	e.index=index
	e.position=p
	e.pressed=down
	e.canceled=cancelled
	t._input(e)
	Input.flush_buffered_events()

func press(id:String,index:int)->void:
	var r:=t.button_rect(id)
	expect(r.has_area(),"missing "+id)
	if not r.has_area():return
	var p:=r.get_center()
	contacts[index]=p
	send(index,p,true)

func release(index:int,cancelled:bool=false)->void:
	if not contacts.has(index):return
	send(index,contacts[index],false,cancelled)
	contacts.erase(index)

func tap(id:String)->void:
	press(id,97)
	release(97)

func drag(p:Vector2,index:int)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p
	e.index=index
	t._input(e)
	Input.flush_buffered_events()

func layout_checks(safe:Rect2,left:bool,minimum:float)->void:
	var buttons:=t.visible_ids()
	expect((t._stick.x>safe.get_center().x)==left,"movement opposite action hand")
	expect(t._reach>0,"positive stick radius")
	for i in buttons.size():
		var id:String=buttons[i]
		var b:=t.button_rect(id)
		expect(safe.encloses(b),"safe "+id+str(safe))
		expect(b.size.x>=minimum-.0001 and b.size.y>=minimum-.0001,"touch size "+id+str(b))
		expect(t.owns_point(b.get_center()),"target owns center "+id)
		expect(t._mouse_blocks[id].accessibility_name!="","named "+id)
		for other:String in buttons.slice(i+1):
			var r:=t.button_rect(other)
			expect(not r.intersects(b),"overlap "+id+" "+other+str(safe)+str(b)+str(r))

func gestures(left:bool)->void:
	t.hearth_focus("Draw water",true,true)
	t.show_context("sword","well")
	expect(t._context=="bucket" and t._mouse_blocks.interact.accessibility_name=="Draw water","well shows bucket and verb")
	var start:=t.button_rect("interact")
	expect((start.get_center().x<t._last_bounds.get_center().x)==left,"mirrored primary action")
	press("right",1)
	expect(t.travel_axis(Vector2.ZERO).is_equal_approx(Vector2.RIGHT),"right is right regardless of side")
	drag(t._stick+t._reach*Vector2(.63,0),1)
	expect(is_equal_approx(t.travel_axis(Vector2.ZERO).x,.5),"half pressure")
	press("draw",2)
	expect(t.hearth_combat and t.button_rect("attack")==start and not t.button_rect("interact").has_area(),"stable primary position")
	drag(t.button_rect("heavy").get_center(),2)
	drag(t.button_rect("attack").get_center(),1)
	expect(not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_heavy"),"draw and movement cannot swing")
	release(2)
	press("attack",3)
	expect(Input.is_action_pressed("ed_attack"),"separate press starts attack")
	tap("page")
	expect(t.hearth_skills and not Input.is_action_pressed("ed_attack"),"flyout releases hidden held action")
	tap("next")
	expect(signals.back()=="nearby" and not t.hearth_skills,"nearby requested from combat")
	drag(start.get_center(),3)
	expect(not Input.is_action_pressed("ed_attack"),"closing sheet does not revive attack")
	release(3)
	release(1,true)
	tap("page")
	tap("sheathe")
	expect(not t.hearth_combat and not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_interact"),"sheathe safe")
	var count:=signals.size()
	tap("next")
	expect(signals.size()==count+1 and signals.back()=="nearby","nearby requested once")
	t.hearth_focus("",false,false)
	expect(t.button_rect("interact")==Rect2() and t.button_rect("next")==Rect2(),"no phantom nearby actions")
	tap("draw")
	tap("page")
	var outside:=t._last_bounds.get_center()
	send(8,outside,true)
	send(8,outside,false)
	expect(not t.hearth_skills and t.hearth_combat,"dismiss outside without strike")
	press("attack",4)
	press("right",5)
	t.set_hearth(not left,105,75)
	Input.flush_buffered_events()
	expect(t._movement.is_empty() and not Input.is_action_pressed("ed_attack") and not Input.is_action_pressed("ed_right"),"layout change cancels touches")
	release(4)
	release(5)
	t.set_combat(false)

func run()->void:
	for id:String in t.action_ids():
		if not InputMap.has_action("ed_"+id):InputMap.add_action("ed_"+id)
	root.add_child(t)
	t.hearth_request.connect(func(id:String)->void:signals.append(id))
	t.set_active(true)
	for left:bool in [false,true]:
		for width:float in [1280.,1536.,1750.,2100.]:
			for percent:int in [95,100,105,110,115,120]:
				for compact:bool in [false,true]:
					var safe:=Rect2(18,20,width,960 if compact else 720)
					var minimum:=192. if compact else 108.
					t.layout_for(safe,compact)
					t.set_hearth(left,percent,75)
					t.hearth_focus("Draw water",true,true)
					layout_checks(safe,left,minimum)
					tap("draw")
					layout_checks(safe,left,minimum)
					tap("page")
					layout_checks(safe,left,minimum)
					tap("sheathe")
		t.layout_for(Rect2(16,14,1280,720))
		t.set_hearth(left,100,100)
		gestures(left)
	t.set_active(false)
	t.queue_free()
	await process_frame
	print("Hearth touch ",checks," checks ",failures," failures")
	quit(int(failures>0))
