extends SceneTree
## All native touch targets must do real work while the first thumb moves.
const Shell=preload("res://ui/shell.gd")
const Session=preload("res://core/session.gd")
const Icons=preload("res://icons/icons.gd")
const Look=preload("res://actors/appearance.gd")
const Touch=preload("res://ui/touch.gd")
const GOAL:="Bring Crystal Dust home from the Old Mines  ·  13 m"
var hud:=Shell.new()
var game:=Session.new()
var actions:Array[String]=[]
var notices:Array[String]=[]
var checks:=0
var errors:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<14:printerr("FAIL Hearthside HUD ",why)

func update(dt:=.01)->void:
	hud.refresh(game.s,"Haven",Vector2(-94,-43),GOAL,"Use  Garrett  1/2","",dt)
	hud.relief.sync(game.s,game.world,"dungeon0",hud._region,true,false,true,hud._text)

func contact(b:Button,down:bool,cancel:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=b.get_global_rect().get_center()
	e.index=3
	e.pressed=down
	e.canceled=cancel
	root.push_input(e,true)

func tap(b:Button)->void:
	contact(b,true)
	contact(b,false)

func run()->void:
	root.size=Vector2i(1280,720)
	root.add_child(hud)
	hud.setup(Icons.new())
	hud.action.connect(func(id:String)->void:actions.append(id))
	hud.notice_requested.connect(func(text:String)->void:notices.append(text))
	game.begin(1,1927,0)
	var s:=game.s
	var h:=hud.hearth
	hud.play(1.5,{},true)
	await process_frame
	update()
	await process_frame
	update()
	expect(hud._task.text=="Old Mines  ·  13 m" and hud._task.accessibility_name==GOAL,"brief title, full accessible objective and distance")
	expect(not hud._prompt.visible and not hud._tool_scroll.visible and not hud._ribbon.visible,"no duplicate buttons")
	expect(hud._held.visible and h.pack.visible and h.pause.visible and hud.relief.visible,"all anchor controls")
	expect(hud.relief.size.x==hud.relief.size.y and hud.relief._projector.size==hud.relief.DIAL_PROJECTION,"round, undistorted survey")
	expect(hud.relief._people.size()>=3,"surveys real residents")
	expect(h._look==Look.from_state(s),"portrait matches pilgrim")
	Look.apply(s,Look.preset(2))
	update()
	expect(h._look==Look.preset(2),"cosmetics update cached portrait")
	for b:Button in [h.pack,h.pause,hud._held,hud._notice_buttons[0]]:
		contact(b,true)
		contact(b,false,true)
	expect(actions.is_empty() and notices.is_empty() and not h._peek,"cancel ignored")
	contact(h.pack,true)
	hud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	contact(h.pack,false)
	expect(actions.is_empty(),"background clears held finger")
	tap(h.pack)
	tap(h.pause)
	tap(hud._notice_buttons[0])
	expect(actions==["inventory","pause"],"pack and pause dispatched once")
	expect(notices==[GOAL],"full task on demand")
	tap(hud._held)
	expect(h._peek and hud._meal.visible and h._vitals_line.contains("100/100"),"instant status")
	tap(hud._meal)
	expect(actions.back()=="eat_quick","snack reachable")
	update(5.1)
	expect(not h._peek and not hud._meal.visible,"timed dismissal")
	hud.hearth_combat=true
	hud.hearth_contrast=true
	update()
	expect(h._fed,"combat shows nutrition")
	var pad:=Touch.new()
	for view in [Rect2(0,0,1280,720),Rect2(80,36,1470,652),Rect2(0,0,1280,1150),Rect2(0,0,1680,720),Rect2(24,50,1232,632)]:
		for scale_factor:float in [1.0,1.5,2.0]:
			hud.play(scale_factor,{},true)
			update()
			hud._layout_in(view)
			var dial:=hud.relief.frame(hud._region,view.end,true)
			for target:Control in [h.pack,h.pause,hud._held,hud._notice_buttons[0]]:
				var r:=target.get_rect()
				expect(view.encloses(r) and r.size.x>=96 and r.size.y>=96,"safe hit area "+str([target.name,view,r]))
				expect(not r.intersects(dial),"map separation "+str([view,target.name,r,dial]))
			for left_hand:bool in [false,true]:
				pad.set_hearth(left_hand,120,60)
				pad.layout_for(view)
				for fighting:bool in [false,true]:
					pad.set_combat(fighting)
					for key:String in pad.visible_ids():
						var box:=pad.button_rect(key)
						for target:Control in [h.pack,h.pause,hud._held,hud._notice_buttons[0]]:
							expect(not box.intersects(target.get_rect()),"toolbar clears "+key)
						expect(not box.intersects(dial),"map clears "+key)
	pad.free()
	hud.show_title(false,1.)
	expect(not h.pack.visible and not h.pause.visible and not hud.relief.visible,"title intercepts nothing")
	hud.queue_free()
	await process_frame
	print("Hearthside HUD ",checks," checks ",errors," failures")
	quit(int(errors>0))

