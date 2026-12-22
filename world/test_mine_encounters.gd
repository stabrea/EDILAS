extends SceneTree
const Session = preload("res://core/session.gd")
const Encounters = preload("res://combat/encounters.gd")
var checks := 0
var failures := 0
func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("MINE ENCOUNTERS FAIL ",text)
func _initialize() -> void:
	for difficulty: int in [0,1,2]:
		for seed_value: int in [17,7282,19173]:
			var game := Session.new()
			game.begin(1,seed_value,difficulty)
			for floor_number: int in [1,2,3]:
				game.move_to("dungeon","dungeon0",0,floor_number)
				var points: Array[Vector2i] = game.world.combat_spawns(Vector2i.ZERO)
				Encounters.stream(game.s,points)
				var seen: Dictionary = {}
				var by_name: Dictionary = {}
				for enemy: Dictionary in game.s.battle.mobs:
					check(not seen.has(enemy.id),"distinct encounter id")
					seen[enemy.id] = true
					by_name[enemy.name] = int(by_name.get(enemy.name,0)) + 1
					check(enemy.id == Encounters.spawn_id(game.s,Vector2i(enemy.home)),"stable spawn id")
					check(enemy.home.distance_to(game.world.spawn()) > 2.5,"clear entrance")
				check(game.s.battle.mobs.size() == points.size(),"all eligible foes spawn")
				if floor_number == 1:
					check(by_name.size() == 1 and by_name.has("Green Slime"),"floor one only slimes")
				else:
					var special := "Spore Sprite" if floor_number == 2 else "Fungal Crawler"
					var featured: bool = false
					for enemy: Dictionary in game.s.battle.mobs:
						if Vector2i(enemy.home) == points[0]:
							featured = enemy.name == special
						else:
							var roll: int = ("%d.%s" % [game.s.seed_value,enemy.id]).hash()
							var habitat: Array = preload("res://combat/catalog.gd").HABITATS[0]
							var count := habitat.size() - (1 if game.s.minute >= 360 and game.s.minute < 1200 else 0)
							check(enemy.name == habitat[roll % count],"other spawn follows existing formula")
					check(featured,"featured specialist on floor %d" % floor_number)
				var before := var_to_bytes(game.s.battle.mobs)
				Encounters.stream(game.s,points)
				check(var_to_bytes(game.s.battle.mobs) == before,"stream no duplicates")
	# Old saves retain preexisting species selection; compare formula at fixed time.
	var legacy := Session.new()
	legacy.begin(1,7282,1)
	legacy.s.flags.erase("mine_ruleset")
	legacy.move_to("dungeon","dungeon0",0,2)
	var points: Array[Vector2i] = legacy.world.combat_spawns(Vector2i.ZERO)
	Encounters.stream(legacy.s,points)
	for enemy: Dictionary in legacy.s.battle.mobs:
		var roll: int = ("%d.%s" % [legacy.s.seed_value,enemy.id]).hash()
		var table: Array = preload("res://combat/catalog.gd").HABITATS[0]
		var count := table.size() - (1 if legacy.s.minute >= 360 and legacy.s.minute < 1200 else 0)
		check(enemy.name == table[roll % count],"legacy formula unchanged")
	print("MINE ENCOUNTERS %d checks %d failures" % [checks,failures])
	quit(1 if failures else 0)
