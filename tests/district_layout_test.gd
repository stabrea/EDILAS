extends SceneTree
## Distinct town identities own distinct addresses in generation five.
const Terrain = preload("res://world/terrain.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8: printerr("FAIL districts ",label)

func _initialize() -> void:
	var history := {}
	var prior := {}
	var old_prior := {}
	var layouts := {}
	var old_shared := 0
	var repeated := 0
	var positions := {}
	var doors := {}
	for seed_value in 1001:
		var current := {}
		var former := {}
		var row: Array[Vector2i] = []
		var had_swap := false
		var had_repeat := false
		for town in range(1,12):
			var p := Terrain.town_position(seed_value,town,Terrain.DISTRICTS)
			var old := Terrain.town_position(seed_value,town,Terrain.WILDS)
			check(old==Terrain.town_position(seed_value,town,3),"legacy banks")
			check(not current.has(p),"one town per center")
			check(history.get(p,town)==town,"changed identity "+str([seed_value,p,town]))
			if prior.has(p): had_repeat=true
			if old_prior.has(old) and old_prior[old]!=town: had_swap=true
			current[p]=town
			former[old]=town
			history[p]=town
			row.append(p)
			if not positions.has(town): positions[town]={}
			positions[town][p]=true
			if town>6:
				check((p.y<0)!=(row[town-7].y<0),"opposite banks")
		old_shared+=int(had_swap)
		repeated+=int(had_repeat)
		prior=current
		old_prior=former
		layouts[str(row)]=true
		# Test the actual roads as well as the address formula for every seed.
		var land := Terrain.new(seed_value,true,true,true,true)
		if seed_value==660:
			var junction:=land.tile(Vector2i(176,-2))
			check(junction.ground=="road" and not junction.solid,"shared junction clear")
		for anchor: Dictionary in land.anchors:
			var p: Vector2i=anchor.p
			if anchor.kind!="town" or anchor.region==0: continue
			var door := p+Vector2i(0,2)
			check(land.region_at(door)==anchor.region,"same-region door")
			check(not land.tile(door).solid and land.tile(door).protected,"safe doorstep")
			var bend:=0
			for x: int in [-1,1]:
				if land.tile(door+Vector2i(x,0)).ground=="road":bend=x
			check(bend!=0,"door meets paved lane")
			for i in range(1,4):
				var street := land.tile(door+Vector2i(bend*i,0))
				check(street.ground=="road" and not street.solid,"all three approach cells clear")
			var lane_x := door.x+3*bend
			var main_y := int(land._road_y[lane_x])
			for y in range(mini(door.y,main_y),maxi(door.y,main_y)+1):
				var link := land.tile(Vector2i(lane_x,y))
				var accessible: bool = link.ground=="road" and not link.solid and link.region<=anchor.region
				if not accessible: printerr("Seed ", seed_value," town ",anchor.id," ",p," bend ",bend," lane ",Vector2i(lane_x,y)," tile ",link," expected east ",land._east_lane(p))
				check(accessible,"connected to road")
			doors[bend]=true
			check(not land._spawnable(p+Vector2i(0,5)),"no ambush at doorstep")
	var least:=1001
	for town in positions: least=mini(least,positions[town].size())
	check(least==112 and history.size()==1232,"all lots represented across eleven distinct districts")
	check(doors.size()==2,"both street directions represented")
	check(old_shared==103,"reproduce released cross-town reuse")
	check(layouts.size()==1001 and repeated==0,"distinct consecutive worlds")
	check(Terrain.town_position(2,4,4)==Vector2i(139,-6) and Terrain.town_position(3,10,4)==Vector2i(139,-6),"known original pair")
	check(Terrain.town_position(2,4,5)!=Terrain.town_position(3,10,5),"regression pair")
	print("Districts ",checks," checks, ",failures," failures. Old address swaps ",old_shared,"/1000, new consecutive repeats ",repeated,"/1000. Layouts ",layouts.size(),", total addresses ",history.size(),", minimum town variety ",least)
	quit(1 if failures else 0)
