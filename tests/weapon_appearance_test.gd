extends SceneTree
## Exercise the same grip sockets with every inventory weapon and body width.
const Hero=preload("res://pilgrimage3d/hero.gd")
const Gear=preload("res://craft/gear.gd")
const Catalog=preload("res://combat/catalog.gd")
const Forms=preload("res://pilgrimage3d/weapon_forms.gd")
const P=Forms.PALM
const CONTACT={"hammer":Vector3.FORWARD*.163,"scythe":Vector3.FORWARD*.163,"spear":Vector3.BACK*.195,"crossbow":Forms.Ranged.SUPPORT}
var num:=0
var failures:=0
var gaps:={}
var cost:=0
func expect(value:bool,why:String)->void:
	num+=1
	if value:return
	failures+=1
	if failures<=8:printerr("FAIL weapon ",why)

func _initialize()->void:
	_run.call_deferred()

func _run()->void:
	var actor:=Hero.new()
	root.add_child(actor)
	expect(Gear.WEAPONS.size()==Catalog.WEAPONS.size(),"weapon catalog parity")
	for detail in [false,true]:
		for size in 3:
			var look:=Hero.Appearance.preset(0)
			look.body=size
			actor.configure(look,detail)
			var seen:={}
			for id:String in Gear.WEAPONS:
				actor.equip(id)
				actor.pose(0.,0.,"idle",0.)
				var mesh:=actor._weapon.mesh
				var raw:=mesh.surface_get_arrays(0)
				var geometry_hash:=hash(raw[Mesh.ARRAY_VERTEX])
				expect(actor._weapon_name==id and Catalog.WEAPONS.has(id),id+" keeps identity")
				expect(not seen.has(geometry_hash),id+" unique silhouette")
				seen[geometry_hash]=id
				cost=maxi(cost,mesh.get_faces().size()/3)
				expect(mesh.get_aabb().is_finite() and mesh.get_aabb().grow(.035).has_point(P),id+" meets palm")
				var strike:=Vector3.ZERO
				for phase:float in [0.,.31,.45,.55,.62,.81,.96,1.]:
					actor.pose(.2,.1,"attack",phase)
					var weapon:=actor._weapon.global_transform
					var main:Vector3=actor._hands[0].global_transform*P
					var off:Vector3=actor._hands[1].global_transform*P
					expect(actor._weapon.mesh==mesh and weapon.is_finite(),id+" stable mesh")
					expect((weapon*P).distance_to(main)<.0001,id+" palm contact")
					expect(actor._weapon.visible==(id!="throwing" or phase<=.55 or phase>=.89),id+" release")
					if id in Forms.PAIRED:
						expect(actor._offhand.visible and (actor._offhand.global_transform*P).distance_to(off)<.0001,id+" second grip")
					elif is_instance_valid(actor._offhand):
						expect(not actor._offhand.visible,id+" no stale second")
					if id in CONTACT:
						var d:=off.distance_to(weapon*(P+CONTACT[id]))
						gaps[id]=maxf(gaps.get(id,0.),d)
						expect(d<.001,id+" guiding hand "+str(d))
					if phase==.55:
						if id in ["spear","gun","crossbow","shield"]:
							expect(Vector3.BACK.dot(weapon.basis.z)>.999,id+" release axis")
						strike=main
					if phase==.62 and id=="gun":expect(weapon.basis.z.y>.14,id+" recoil rises after release")
					if phase==1. and id in ["claws","fists","shield","spear"]:expect(strike.z>main.z+.08,id+" reaches forward")
				actor.pose(0.,.5,"walk",0.)
				actor.trail_pose(0.,.5,0.,0.,-1.,false)
				expect((actor._weapon.transform*P).distance_to(P)>.06,id+" stowed")
				actor.pose(.25,0.,"swim",.45)
				expect(not actor._weapon.is_visible_in_tree(),id+" swim")
				actor.pose(.3,0.,"eat",.4)
				expect(not actor._weapon.is_visible_in_tree() and actor._carried.visible,id+" eat")
				actor.pose(.4,0.,"chop",.52)
				expect(actor._weapon.mesh==actor._weapon_mesh("axe"),id+" chop with hatchet")
				actor.pose(.5,0.,"guard",.3)
				expect(actor._weapon.mesh==mesh,id+" held again")
			expect(seen.size()==18,"18 families")
	print("Maximum second-hand error m ",gaps,". Maximum weapon triangles ",cost)
	actor.queue_free()
	await process_frame
	print("Weapons ",num," checks ",failures," failures")
	quit(int(failures>0))
