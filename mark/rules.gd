extends RefCounted

const State = preload("res://core/state.gd")
const Glyphs = preload("res://mark/glyphs.gd")
const Branch = preload("res://mark/branches.gd")
const Stance = preload("res://mark/stances.gd")
const Book = preload("res://mark/catalog.gd")

func start(s: State) -> void:
	s.mark = {
		"stats":{}, "skills":{}, "mastery":{}, "training":{}, "stances":{},
		"tallies":{}, "diagnosis":"", "affinity":"", "career":"", "career_day":0,
		"wins":{}, "imprints":{}, "imprint":"", "saved_imprint":"",
		"careers":{}, "tempered":{}, "branches":{}, "held":{}, "glyphs":{}, "sockets":{},
		"points":3, "coins":0, "resolve":0, "board":{}, "pacts":{},
		"daily":{}, "day":0, "last_rescue":0, "radiance_day":0, "bonus":{}, "cycle":s.cycle,
		"lesson":0, "weekly":-1, "free_reset":false
	}
	_rebuild(s)
	day(s)

func new_cycle(s: State) -> void:
	if s.mark.cycle >= s.cycle:
		return
	s.mark.cycle = s.cycle
	s.mark.resolve += 20
	s.mark.free_reset = true
	s.mark.wins = {}
	s.mark.daily = {}
	s.mark.day = 0
	s.mark.weekly = -1
	s.mark.last_rescue = 0
	s.mark.radiance_day = 0
	s.mark.supper = 0
	s.mark.guest_day = 0
	s.mark.training_left = 0
	s.mark.last_weapon = ""
	s.mark.career_day = 0
	if s.mark.has("field_art"):
		s.mark.field_art.tithe = 0
	s.mark.pacts = {}
	if not str(s.mark.saved_imprint).is_empty():
		s.mark.imprint = s.mark.saved_imprint
		s.mark.saved_imprint = ""
	_rebuild(s)
	day(s)

func rank(s: State) -> String:
	var result := "E"
	for threshold: int in Book.RANKS:
		if s.level >= threshold:
			result = Book.RANKS[threshold]
	return result

func next_xp(s: State) -> int:
	return 30 + 3 * s.level

func _level(s: State, gain: int) -> void:
	if gain <= 0 or s.level >= 50:
		return
	var before := s.level
	var had_rank := rank(s)
	s.xp += gain
	while s.level < 50 and s.xp >= next_xp(s):
		s.xp -= next_xp(s)
		s.level += 1
		s.mark.points += 3
		if s.level >= 21:
			s.mark.resolve += 2
		if s.level in Book.RANKS:
			s.mark.coins += 100
		if s.level == 5:
			_draw_day(s)
		if s.level == 10:
			s.mark.diagnosis = _diagnose(s)
			s.mark.affinity = s.mark.diagnosis
	if s.level == 50:
		s.xp = 0
	if before == s.level:
		return
	var milestone := ""
	if had_rank != rank(s):
		milestone = "  ·  Rank " + rank(s)
	if before < 41 and s.level >= 41:
		milestone += "  ·  Borrowed dawn"
	elif before < 31 and s.level >= 31:
		milestone += "  ·  Still water"
	elif before < 21 and s.level >= 21:
		milestone += "  ·  Resolve Board"
	elif before < 10 and s.level >= 10:
		milestone += "  ·  " + str(s.mark.diagnosis).capitalize()
	elif before < 5 and s.level >= 5:
		milestone += "  ·  Daily vows and store"
	elif before < 3 and s.level >= 3:
		milestone += "  ·  Shape your Mark"
	s.notify("Level %d%s" % [s.level, milestone])
	s.sound("level")

func skill_level(s: State, skill: String) -> int:
	var xp: int = s.mark.skills.get(skill, 0)
	# Cumulative cost to advance n levels: 2n² + 18n, capped at 25.
	return mini(25, 1 + floori((sqrt(324.0 + 8.0 * xp) - 18.0) / 4.0))

func career_level(s: State, id: String) -> int:
	var record: Dictionary = s.mark.get("careers", {})
	return 1 + floori(sqrt(int(record.get(id,0)) / 8.0))

func _work(s: State, skill: String, amount: int) -> void:
	var id: String = s.mark.career
	if id.is_empty() or Book.CAREERS[id][1] != skill:
		return
	var record: Dictionary = s.mark.get_or_add("careers", {})
	var before := career_level(s,id)
	record[id] = mini(648, int(record.get(id,0)) + amount)
	if before < 10 and career_level(s,id)==10:
		s.notify(Book.CAREERS[id][0] + " mastered   ·   " + Book.GROWTH[id][2])
		s.sound("mark")

func _practice(s: State, gain: int) -> void:
	var weapon := s.weapon
	if weapon not in Book.WEAPONS:
		return
	var bonus_rank := Glyphs.power(s,"mastery")
	if bonus_rank>0:
		gain += roundi(gain*0.1*bonus_rank)
	if pact(s,"blood") > 0:
		# Preserve quarter-points so two kills earn 25, not 26.
		var remainders: Dictionary = s.mark.get_or_add("remainders", {})
		var quarters := 5 * gain + int(remainders.get(weapon, 0))
		remainders[weapon] = quarters % 4
		gain = floori(quarters / 4.0)
	var old: int = s.mark.mastery.get(weapon, 1)
	var total := mini(475, int(s.mark.training.get(weapon, 0)) + gain)
	var current := 1 + floori(total / 25.0)
	s.mark.training[weapon] = total
	s.mark.mastery[weapon] = current
	if old < 5 and current >= 5:
		s.notify(Stance.title(weapon) + " mastery 5  ·  Open the Mark and choose your stance.")

func _tally(s: State, skill: String) -> void:
	var id := ""
	match skill:
		"combat":
			id = "channeler" if s.weapon in Stance.ARCANE else "stalker" if s.weapon in Stance.RANGED else "striker"
		"crafting", "cooking":
			id = "weaver"
		"mining", "farming":
			id = "warden"
		"exploration", "foraging", "fishing":
			id = "stalker"
		_:
			return
	s.mark.tallies[id] = int(s.mark.tallies.get(id, 0)) + 1

func _diagnose(s: State) -> String:
	var leader := "anomaly"
	var highest := 0
	var runner_up := 0
	for key: String in s.mark.tallies:
		var count: int = s.mark.tallies[key]
		if count > highest:
			leader = key
			runner_up = highest
			highest = count
		else:
			runner_up = maxi(runner_up, count)
	return leader if highest >= runner_up + 2 else "anomaly"

# A successful caller transaction owns its event. Mark observations never poll
# distance, input or UI. Gate rewards have their own once-per-cycle receipt.
func award(s: State, skill: String, amount: int) -> void:
	if skill not in Book.SKILLS or amount < 1 or amount > 1000000:
		return
	if s.day > s.mark.day:
		day(s)
	if s.level < 10:
		_tally(s, skill)
	_work(s,skill,amount)
	var delta := roundi(amount * clampf(1.0 + s.mod("xp"), 0.1, 20.0))
	if s.mark.lesson > 0:
		delta *= 2
		s.mark.lesson -= 1
	s.mark.skills[skill] = mini(1584, int(s.mark.skills.get(skill, 0)) + delta)
	if skill == "combat":
		_practice(s, 10 + Branch.practice(s))
		Stance.victory(s,s.mark.stances.get(s.weapon,""))
		if _star(s, "renewal") == 2 and pact(s, "blood") == 0 and s.hp > 0.0:
			s.hp = minf(s.max_hp, s.hp + 3.0)
	Branch.reward(s,skill)
	if s.level >= 5:
		_record_daily(s, skill)
	_level(s, delta)
	# Story's Sovereign bargain is a social resolution, without an arena
	# return. Consume the same once-only gate grant, excluding kill practice.
	if skill == "social" and s.unlocked == 6 and s.flags.get("deal", false) and not s.mark.wins.has("sovereign"):
		won(s, "sovereign")
	else:
		_rebuild(s)

func won(s: State, boss_id: String) -> void:
	if boss_id in s.mark.wins:
		return
	if boss_id not in Book.GATES and boss_id not in ["slime", "herald", "source"]:
		return
	s.mark.wins[boss_id] = true
	s.mark.coins += 25
	var gate_index := Book.GATES.keys().find(boss_id)
	if gate_index >= 0:
		s.mark.resolve += 5
		var id: String = Book.GATES[boss_id]
		s.mark.imprints[id] = true
		if str(s.mark.imprint).is_empty() and pact(s, "silence") == 0:
			s.mark.imprint = id
		s.notify("Imprint remembered  ·  " + str(Book.IMPRINTS[id][0]))
	var deal := boss_id == "sovereign" and bool(s.flags.get("deal", false))
	if not deal:
		_practice(s, 40)
	var gain := 150 + 30 * maxi(0, gate_index)
	if boss_id == "slime":
		gain = 45
	_level(s, roundi(gain * clampf(1.0 + s.mod("xp"), 0.1, 20.0)))
	_rebuild(s)

func day(s: State) -> void:
	if s.day <= s.mark.day:
		return
	s.mark.day = s.day
	if s.level >= 5:
		_draw_day(s)

func _draw_day(s: State) -> void:
	var roll := RandomNumberGenerator.new()
	roll.seed = int(s.seed_value) ^ (s.day * 593) ^ (s.cycle * 13337)
	var choices: Dictionary = {}
	for pool: Array in Book.DAILIES:
		var options: Array[String] = []
		for key: String in pool:
			if s.mark.skills.has(key) or key == pool.front():
				options.append(key)
		choices[options[roll.randi_range(0, options.size()-1)]] = 0
	s.mark.daily = choices

func _record_daily(s: State, skill: String) -> void:
	var daily: Dictionary = s.mark.daily
	if not daily.has(skill):
		return
	var cap: int = Book.TASKS[skill][1]
	if daily[skill] >= cap:
		return
	daily[skill] += 1
	if daily[skill] < cap:
		return
	var all_done := true
	for key: String in daily:
		if daily[key] < Book.TASKS[key][1]:
			all_done = false
	var coins := 10 if all_done else 5
	s.mark.coins += coins
	if all_done:
		s.mark.resolve += 1
	Branch.on_vow(s,all_done)
	_level(s, 5 * coins)
	s.notify("Daily vow  ·  +%d coins%s" % [coins, " and 1 Board point" if all_done else ""])

func _effective(s: State, stat: String) -> float:
	var total := float(s.mark.stats.get(stat, 0)) + 5.0
	total += 2 * Glyphs.power(s,stat)
	var scaling: Dictionary = Book.SCALE.get(s.mark.affinity, {})
	total *= 1.0 + float(scaling.get(stat, 0.0))
	return total - 5.0 - 0.25 * (maxf(0.0,total-30.0) + maxf(0.0,total-50.0) + maxf(0.0,total-70.0))

func _star(s: State, id: String) -> int:
	return s.mark.board.get(id, 0)

func pact(s: State, id: String) -> int:
	return s.mark.pacts.get(id, 0)

func _step(level: int) -> int:
	return int(level >= 8) + int(level >= 18)

# Recompute only on actual changes to the build, never during a frame draw.
# Conditional bonuses in bonus() are evaluated at the hit/harvest itself.
func _rebuild(s: State) -> void:
	var career: String = s.mark.career
	Glyphs.update(s)
	var agi := _effective(s,"agi")
	var intel := _effective(s,"int")
	var res := _effective(s,"res")
	var per := _effective(s,"per")
	var xp := 1.0 + 0.2 * int(career == "scholar") + 0.15*Glyphs.power(s,"corruption")
	xp *= pow(1.20, pact(s,"fury"))
	xp *= 1.0 + 0.25 * pact(s,"frailty")
	xp *= 1.0 + 0.25 * pact(s,"silence")
	xp *= 1.0 + 0.35 * pact(s,"blood")
	xp *= 1.0 + 0.20 * pact(s,"time")
	xp *= 1.0 + pact(s,"architect")
	s.max_hp = 100.0 + roundf(2.0 * _effective(s,"vit")) + 15.0 * int(_star(s,"hearth") > 0)
	if pact(s,"frailty") > 0:
		s.max_hp = floorf(s.max_hp * 0.5)
	s.max_stamina = 100.0 + roundf(agi) + 25.0 * int(_star(s,"current") > 0)
	s.hp = minf(s.hp, s.max_hp)
	s.stamina = minf(s.stamina, s.max_stamina)
	var haste := -0.25 * pact(s,"famine")
	var quality := 0.005 * (intel + skill_level(s,"cooking") + skill_level(s,"crafting") - 2)
	quality += 0.2 * int(career == "alchemist") + 0.15 * int(_star(s,"forge") > 0)
	quality += 0.15 * pact(s,"famine") + 0.25 * pact(s,"iron")
	s.mark.bonus = {
		"xp":xp-1.0,
		"melee":_effective(s,"str")*0.01, "bow":agi*0.01, "staff":intel*0.01,
		"power":0.005*(skill_level(s,"combat")-1) + 0.12*int(career == "warrior") - 0.20*pact(s,"iron"),
		"guard": -0.15*pact(s,"blood") - 0.5*pact(s,"architect"),
		"damage":3*int(_star(s,"forge") == 2), "armor":_step(skill_level(s,"mining")),
		"speed":0.004*agi + 0.005*(skill_level(s,"exploration")-1) + 0.10*int(career == "shadow") + 0.15*int(_star(s,"edge")==2),
		"haste":haste, "quality":minf(0.85, quality),
		"dodge":0.01*(skill_level(s,"fishing")-1) + 0.2*int(career == "shadow") + 0.15*int(_star(s,"memory")>0) - 0.2*pact(s,"time"),
		"crit":0.004*per + 0.10*int(_star(s,"edge")==2),
		"imprint":0.004*res + 0.15*int(_star(s,"edge")>0),
		"loot":0.0025*per + 0.12*pact(s,"void") + 0.03*Glyphs.power(s,"fortune"),
		"fury":[0.0,0.30,0.60,1.0][pact(s,"fury")] + 0.3*pact(s,"architect"),
		"resistance":0.01*res + 0.20*int(_star(s,"renewal")>0) - 0.15*pact(s,"void") - 0.10*Glyphs.power(s,"corruption"),
		"yield":int(career == "miner") + _step(skill_level(s,"foraging")),
		"garden":int(career == "farmer") + _step(skill_level(s,"farming")) + 2*int(_star(s,"light")==2),
		"build":0.25*int(career == "architect") + 0.20*int(_star(s,"forge")==2),
		"discount":0.1*int(career == "merchant") + 0.004*(skill_level(s,"social")-1),
		"sell":0.15*int(career == "merchant")
	}

	s.mark.mastered_career = false
	if not career.is_empty():
		var key: String = Book.GROWTH[career][0]
		var level := career_level(s,career)
		s.mark.bonus[key] += 0.01 * (level - 1)
		if level == 10:
			s.mark.mastered_career = true

func _specialty(s: State, key: String, id: String) -> float:
	match id:
		"farmer":
			if key == "speed" and s.minute >= 360 and s.minute < 1200:
				return 0.15
		"miner":
			if key == "armor" and s.mode == "dungeon":
				return 2.0
		"warrior":
			if key == "power" and s.hp < s.max_hp * 0.5:
				return 0.15
		"scholar":
			if key == "imprint" and s.mode == "dungeon":
				return 0.10
		"merchant":
			if key == "discount":
				return 0.05
		"alchemist":
			if key == "power" and not s.craft.get("buffs", {}).is_empty():
				return 0.10
		"architect":
			if key == "yield":
				return 1.0
		"shadow":
			if key == "power" and (s.minute < 360 or s.minute >= 1200):
				return 0.25
		"beast":
			if key in ["speed", "haste"] and not s.companion.is_empty():
				return 0.15
	return 0.0

func bonus(s: State, key: String) -> float:
	if s.mark.is_empty():
		return 0.0
	var mods: Dictionary = s.mark.bonus
	var value: float = mods.get(key, 0.0)
	if s.mark.has("branches") and not s.mark.branches.is_empty():
		value += Branch.bonus(s,key)
	if s.mark.get("mastered_career",false):
		value += _specialty(s,key,s.mark.career)
	var style: String = s.mark.stances.get(s.weapon, "")
	if not style.is_empty():
		value += Stance.gain(s,style,key)
	var after_dark := (s.minute < 360 or s.minute >= 1200) and pact(s,"darkness") > 0
	match key:
		"power":
			var mastery: int = s.mark.mastery.get(s.weapon, 1)
			value += float([0.0,0.1,0.2,0.3,0.5][floori(mastery/5.0)])
			value += float(mods.get(Stance.attribute(s.weapon), 0.0))
			if s.companion != "":
				value += 0.20 * int(s.mark.career == "beast") + 0.10 * int(_star(s,"light")==2)
			if _star(s,"current")==2 and s.stamina > s.max_stamina * 0.5:
				value += 0.2
		"guard":
			if after_dark:
				value -= 0.25
			if s.companion != "" and s.mark.career == "beast":
				value += 0.08
			if _star(s,"memory")==2 and s.hp < s.max_hp * 0.5:
				value += 0.25
		"loot":
			if after_dark:
				value += 0.25
		"imprint":
			value += 0.05 * int(s.mark.get("tempered",{}).get(s.mark.imprint,0))
			value = minf(value, 0.5)
	return value

func rescue(s: State) -> bool:
	if s.hp > 0.0 or _star(s,"hearth") < 2 or s.mark.last_rescue >= s.day:
		return false
	s.mark.last_rescue = s.day
	s.hp = ceilf(s.max_hp * 0.25)
	s.notify("Grandmother's blessing  ·  A heartbeat in the dark.")
	s.sound("heal")
	return true
