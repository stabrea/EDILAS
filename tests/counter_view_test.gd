extends SceneTree
## Menu framing must leave the subject inside the clear part of the viewport.
const App=preload("res://main.gd")
const Crossing=preload("res://world/crossings.gd")
var app:=App.new()
var checks:=0
var failures:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL framing ",label," ",root.get_visible_rect().size)

func sample(id:String,p:Vector2,h:float)->void:
	var t:=app.s.elapsed
	for i in 5:
		app._render(1./30.)
		await process_frame
	var actor:=app.field._scene.project(p,h)
	var book:=app.folio.book.get_global_rect()
	check(app.folio.visible and app.folio._source_data.get("beside_world",false),"sheet "+id)
	check(root.get_visible_rect().grow(-6).has_point(actor) and not book.grow(6).has_point(actor),"visible "+id+" "+str(actor))
	var heading:=app.folio.book.find_child("ConversationTitle",true,false) as Label
	check(heading!=null and heading.size.y>=heading.get_line_height() and heading.get_visible_line_count()>=1,"visible heading")
	check(t==app.s.elapsed,"simulation paused")
	if id.begins_with("market_"):
		check(not app.field._scene._cast.hero._weapon.visible,"weapons away at the counter")
	if DisplayServer.get_name()!="headless" and "--stills" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("res://proof/"+id+".jpg",.95)

func run()->void:
	app.testing=true
	app.touch_platform=true
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.field.use_3d=true
	app.session.begin(1,1927,1)
	app._activate()
	app._resume()
	app.s.flags.hints=false
	app.controls.touch=true
	app.s.social.married=true
	app.s.social.partner="lily"
	app.s.social.bonds.lily=1200
	for layout:Vector2i in [Vector2i(1280,720),Vector2i(1660,720),Vector2i(1024,914),Vector2i(720,1280)]:
		root.content_scale_size=layout
		root.size=layout
		await process_frame
		app.session.move_to("room","rainmarket",0,1,Vector2(0,3))
		app.s.minute=1154
		app.s.weather="rain"
		app._render(0.01)
		for i in 3:
			var id:String=Crossing.STOPS.rainmarket[i][0]
			var p:=Vector2(Crossing.TARGETS[i])
			app.s.pos=p+Vector2.DOWN
			app._render(.01)
			app._dispatch(app.session.interact(app.session.world.lookup(id)))
			await sample(id+str(layout.x),p,1.5)
			app._resume()
			app._render(.01)
			check(not app.field.market_focus.is_finite() and app.field._scene._cast.hero.visible and app.field._scene._cast.hero._weapon.visible,"reset")
		app.session.move_to("room","home",0,1,Vector2(1,1))
		app._open("family:evening")
		await sample("lily"+str(layout.x),Vector2(1.9,-1.03),1.45)
		app._resume()
		app._render(.01)
		check(app.field._scene._cast.hero.visible and not app.field.evening_open,"hero returns")
	await app.music.shutdown()
	app.queue_free()
	await process_frame
	print("Counter views ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
