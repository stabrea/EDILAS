extends SceneTree
## Staged in generated mine rooms. Uses actual starter sword, health and combat.
const Session = preload("res://core/session.gd")
const Space = preload("res://combat/space.gd")
const Encounters = preload("res://combat/encounters.gd")
const DT := 1.0 / 60.0
var checks := 0
var fails := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("MINE COMBAT FAIL ", label)
func _initialize() -> void:
	for difficulty: int in [0,1,2]:
		for floor_number: int in [2,3]:
			var game := Session.new()
			game.begin(1,7282,difficulty)
			game.move_to("dungeon","dungeon0",0,floor_number)
			var s = game.s
			var points: Array[Vector2i] = game.world.combat_spawns(Vector2i.ZERO)
			var one: Array[Vector2i] = [points[0]]
			Encounters.stream(s,one)
			check(s.battle.mobs.size() == 1,"one actual spawn")
			if s.battle.mobs.is_empty():
				continue
			var enemy: Dictionary = s.battle.mobs[0]
			var expected := "Spore Sprite" if floor_number == 2 else "Fungal Crawler"
			check(enemy.name == expected,"specialist spawn %s" % expected)
			check(s.hp == 100.0 and s.max_hp == 100.0 and s.weapon == "sword", "starter condition")
			# Staged near the actual enemy inside a traversable generated room.
			var start := Vector2.INF
			for offset: Vector2 in [Vector2(2,0),Vector2(-2,0),Vector2(0,2),Vector2(0,-2)]:
				var candidate: Vector2 = enemy.p + offset
				if Space.fits(s,candidate) and Space.visible(s,candidate,enemy.p):
					start = candidate
					break
			check(start != Vector2.INF,"clear approach")
			if start == Vector2.INF:
				continue
			s.pos = start
			var tell_seen := false
			var tell_age := 0.0
			var responded := false
			var frames := 0
			while frames < 3600 and s.hp > 0 and not s.battle.mobs.is_empty():
				enemy = s.battle.mobs[0]
				var telling: bool = enemy.tell > 0.0
				if telling:
					tell_seen = true
					tell_age += DT
				else:
					tell_age = 0.0
				if tell_age >= 0.20:
					responded = true
				var direction: Vector2 = s.pos.direction_to(enemy.p)
				var distance: float = s.pos.distance_to(enemy.p)
				var guarding := telling and tell_age >= 0.20
				var cmd := {"move":direction if distance > 1.2 and not guarding else Vector2.ZERO,
					"aim":direction,"attack":tell_seen and not telling and distance < 1.85,"guard":guarding}
				game.combat.tick(s,DT,one,cmd)
				frames += 1
			check(tell_seen,"visible tell %s d%d" % [expected,difficulty])
			check(responded,"reaction not sooner than 0.2s %s d%d" % [expected,difficulty])
			check(s.hp > 0 and s.battle.mobs.is_empty(),"victory with starter equipment %s d%d hp %s frames %d" % [expected,difficulty,s.hp,frames])
			print("MINE COMBAT ",expected," difficulty ",difficulty," hp ",s.hp," frames ",frames," tell ",tell_seen)
	print("MINE COMBAT %d checks %d failures" % [checks,fails])
	quit(1 if fails else 0)
