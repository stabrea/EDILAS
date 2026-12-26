extends RefCounted

## A permanent player flag is a site. Its ledger first exists when a player
## explicitly staffs it. Looking at a map never creates inhabitants or goods.
const State = preload("res://core/state.gd")
const Food = preload("res://craft/perishables.gd")
const Stock = preload("res://craft/stock.gd")
const Market = preload("res://community/market.gd")
const Encounters = preload("res://combat/encounters.gd")
const Catalog = preload("res://combat/catalog.gd")
const Space = preload("res://combat/space.gd")

const TITLES := ["Camp", "Outpost", "Village", "Town", "City"]
const NAMES := ["Alder", "Bracken", "Gannet"]
const CREWS := [
	["Rowan", "Dara", "Tam", "Birch"],
	["Gilda", "Perrin", "Mo", "Flint"],
	["River", "Iris", "Olivier", "Kestrel"]
]
const WORK := {
	"wood":["Forester", "workbench", 3],
	"ore":["Miner", "furnace", 2],
	"carrot":["Gardener", "garden", 3],
	"guard":["Guard", "wall", 0]
}
const SITE_RADIUS := 16.0
const CARGO := ["wood", "ore", "carrot"]
const STORE_LIMIT := 24

static func flags(s: State) -> Array[Vector2i]:
	var sites: Array[Vector2i] = []
	for p: Vector2i in s.blocks:
		if s.blocks[p].has("flag"):
			sites.append(p)
	return sites

static func _site() -> Dictionary:
	return {
		"rev":0, "workers":{}, "goods":{}, "gold":0, "spirit":60, "raid":0,
		"wounded":0, "fortified":false, "route":"", "last":"No report yet.",
		"rep":0, "focus":"", "tax":false
	}

static func _ledger(s: State, at: Vector2i) -> Dictionary:
	return s.social.sites.get(at, _site())

static func _counts(s: State, at: Vector2i) -> Dictionary:
	var count := {"blocks":0}
	for p: Vector2i in s.blocks:
		if Vector2(at).distance_to(Vector2(p)) <= SITE_RADIUS:
			for part: String in s.blocks[p]:
				count[part] = int(count.get(part,0)) + 1
				count.blocks += 1
	return count

static func tier(c: Dictionary, site: Dictionary) -> int:
	var staff := mini(site.workers.size(), c.get("bed", 0))
	if staff >= 4 and c.blocks >= 40 and c.has("wall") and c.has("brew") and c.has("stove") and site.rep >= 25:
		return 4
	if staff >= 3 and c.blocks >= 20 and c.has("wall"):
		return 3
	if staff >= 2 and c.blocks >= 10 and c.has("stove"):
		return 2
	if staff >= 1 and c.blocks >= 5:
		return 1
	return 0

# Raider IDs encode the site and warning date, so a reload or a retreat cannot
# pay for the same raider twice. No new fields are required in older ledgers.
static func _raid_id(s: State, at: Vector2i, day: int, n: int) -> String:
	return "field/raid/%d/%d/%d/%d/%d" % [s.cycle,at.x,at.y,day,n]

# An absent field means an attack warned under the original single-group rules.
static func _raid_waves(site: Dictionary) -> int:
	return clampi(int(site.get("raid_waves",1)),1,5)

static func _intercepted(s: State, site: Dictionary, at: Vector2i) -> int:
	var total := 0
	if site.raid <= 0:
		return total
	for n: int in 3 * _raid_waves(site):
		if s.battle.get("cleared",{}).has(_raid_id(s,at,site.raid,n)):
			total += 1
	return total

# Find the first unfinished group by its actual IDs, not the total count.
static func _raid_wave(s: State, site: Dictionary, at: Vector2i) -> int:
	for wave: int in _raid_waves(site):
		for n: int in range(wave * 3,wave * 3 + 3):
			if not s.battle.get("cleared",{}).has(_raid_id(s,at,site.raid,n)):
				return wave
	return _raid_waves(site)

static func _intercept(s: State, site: Dictionary, at: Vector2i, wave: int, announce: bool = true) -> int:
	var present: Dictionary = {}
	for mob: Dictionary in s.battle.get("mobs",[]):
		present[mob.id] = true
	var points: Array[Vector2i] = []
	var center := Vector2i(s.pos.round())
	for radius: int in [3,4,5]:
		for d: Vector2i in [Vector2i(-radius,-radius),Vector2i(0,-radius),Vector2i(radius,-radius),
				Vector2i(-radius,0),Vector2i(radius,0),Vector2i(-radius,radius),Vector2i(0,radius),Vector2i(radius,radius)]:
			var candidate := center + d
			if s.pos.distance_to(Vector2(candidate)) > 5.0 or not Space.fits(s,Vector2(candidate)):
				continue
			if not Space.visible(s,s.pos,Vector2(candidate)):
				continue
			var occupied := false
			for mob: Dictionary in s.battle.get("mobs",[]):
				if Vector2(mob.p).distance_to(Vector2(candidate)) < 1.2:
					occupied = true
					break
			if not occupied:
				points.append(candidate)
	var spawned := 0
	for n: int in range(wave * 3,wave * 3 + 3):
		var id := _raid_id(s,at,site.raid,n)
		if s.battle.cleared.has(id) or present.has(id):
			continue
		if points.is_empty():
			break
		var cell: Vector2i = points.pop_front()
		for j: int in range(points.size()-1,-1,-1):
			if Vector2(points[j]).distance_to(Vector2(cell)) < 1.2:
				points.remove_at(j)
		var region := clampi(int(s.tile(cell).get("region",s.region)),0,mini(s.unlocked,5))
		var habitat: Array = Catalog.HABITATS[region]
		var species: String = habitat[n % mini(3,habitat.size())]
		# The final attacker of the final group is stronger and visibly named.
		var elite := "Berserker" if _raid_waves(site) > 1 and wave == _raid_waves(site) - 1 and n % 3 == 2 else ""
		var mob := Encounters.create(s,id,Vector2(cell),region,species,elite)
		if _raid_waves(site) >= 3 and wave > 0:
			mob.max_hp = ceilf(float(mob.max_hp) * (1.0 + 0.15 * wave))
			mob.hp = mob.max_hp
		mob.sentinel = false
		s.battle.mobs.append(mob)
		spawned += 1
	if announce and spawned > 0:
		var reward := 2 if _raid_waves(site) == 1 else 1
		s.notify("Wave %d sighted. Defeat each for +%d defense before midnight." % [wave+1,reward])
		s.sound("warning")
	elif announce and spawned == 0:
		s.notify("No new raiders in sight. Clear ground by the flag or finish those already here.")
	return spawned

# Newly scheduled raids advance only during active field play near their flag.
# Old one- and two-wave warnings keep their manual behavior. The countdown is
# stored in the site ledger so retreat and save/reload cannot reset it.
static func tick(s: State, delta: float) -> void:
	if delta <= 0.0 or s.mode != "field" or s.hp <= 0.0:
		return
	for at: Variant in s.social.sites:
		if at is not Vector2i or "flag" not in s.blocks.get(at,[]) or s.pos.distance_to(Vector2(at)) > 8.0:
			continue
		var site: Dictionary = s.social.sites[at]
		if int(site.get("raid",0)) <= s.day or _raid_waves(site) < 3 or site.get("raid_auto") is not Dictionary:
			continue
		var auto: Dictionary = site.raid_auto
		var wave := _raid_wave(s,site,at)
		if wave >= _raid_waves(site):
			continue
		if wave > int(auto.get("wave",-1)):
			auto.wave = wave
			auto.delay = 12.0
			auto.retry = 1.0
			s.notify("Wave %d gathers. Next attack in 12 seconds near the flag." % [wave+1])
			continue
		if float(auto.get("delay",-1.0)) >= 0.0:
			auto.delay = maxf(0.0,float(auto.delay)-delta)
			if auto.delay <= 0.0:
				_intercept(s,site,at,wave)
				auto.delay = -1.0
				auto.retry = 1.0
		else:
			auto.retry = float(auto.get("retry",1.0))-delta
			if auto.retry <= 0.0:
				_intercept(s,site,at,wave,false)
				auto.retry = 1.0

static func _power(s: State, site: Dictionary, c: Dictionary, at: Vector2i) -> int:
	var guard := 3 if site.workers.values().has("guard") and c.has("wall") else 0
	var walls := mini(4, c.get("wall",0)) + mini(2, c.get("iron_beam",0))
	var camp := 4 if site.fortified else 0
	var oath := 2 if s.flags.get("faction","") in ["guard", "unity"] else 0
	var per_raider := 2 if _raid_waves(site) == 1 else 1
	return maxi(0, walls + guard + camp + oath + (2 if site.focus == "ward" else 0) + per_raider * _intercepted(s,site,at) - 2 * int(site.get("damage",0)))

static func _threat(s: State) -> int:
	if s.difficulty == 0:
		return 3
	return 4 + s.difficulty + floori(s.chapter / 2.0)

static func _size(goods: Dictionary) -> int:
	var total := 0
	for n: int in goods.values():
		total += n
	return total

static func _status(c: Dictionary, site: Dictionary, day: int) -> String:
	if c.get("bed", 0) < site.workers.size():
		return "Missing beds. Work paused."
	if site.wounded > day:
		return "Nursing wounds until day %d." % site.wounded
	if _size(site.goods) >= STORE_LIMIT:
		return "Store full. Collect at the flag."
	return site.last

static func _button(s: State, i: int, site: Dictionary, command: String, label: String, desc: String = "") -> Dictionary:
	return s.row("site:%d:%d:%s" % [i, site.rev, command], label, desc)

static func _crew(c: Dictionary, site: Dictionary, i: int, s: State, rows: Array) -> void:
	var people: Array = CREWS[i]
	if site.workers.size() < mini(4,c.get("bed",0)):
		var new_name: String = people[site.workers.size()]
		rows.append(_button(s,i,site,"invite", "Sponsor " + new_name, "15g once   ·   Takes one bed"))
	for worker: String in site.workers:
		var job: String = site.workers[worker]
		var current: String = "At rest" if job == "" else WORK[job][0]
		if job != "" and not c.has(WORK[job][1]):
			current += "   ·   Needs " + str(WORK[job][1]).capitalize()
		rows.append(s.row("page:role:%d:%s" % [i, worker], "Assign " + worker, current))

static func panel(s: State, p: PackedStringArray) -> Dictionary:
	var i := int(p[1]) if p.size() > 1 else -1
	var sites := flags(s)
	if i < 0 or i >= sites.size() or i >= NAMES.size():
		return {"title":"Refuges", "body":"No flag stands here.", "rows":[]}
	var at := sites[i]
	var site := _ledger(s,at)
	var c := _counts(s,at)
	var rank := tier(c,site)
	var here := s.mode == "field" and s.pos.distance_to(Vector2(at)) <= 2.1
	var title: String = NAMES[i] + "   /   " + TITLES[rank]
	var rows: Array = []
	var body := "%s   ·   %d residents   ·   %d beds   ·   %d morale\n" % [at, site.workers.size(), c.get("bed",0), site.spirit]
	body += _status(c, site, s.day)
	var damage := clampi(int(site.get("damage",0)),0,3)
	if damage > 0:
		body += "\nInfrastructure damage %d / 3. Defense -%d. Production -%d goods per producing worker each day." % [damage,2 * damage,damage]
	if p[0] == "role" and p.size() == 3 and site.workers.has(p[2]):
		body = "Shifts produce at dawn. Choose a job for " + p[2] + "."
		for job: String in WORK:
			var desc := "+3 defense" if job == "guard" else "%d %s" % [WORK[job][2],job]
			var prop: String = WORK[job][1]
			desc += "   ·   " + (prop.capitalize() if c.has(prop) else "Needs " + prop.capitalize())
			rows.append(_button(s,i,site,"work:"+p[2]+":"+job, WORK[job][0], desc))
	elif p[0] == "route":
		body = "Ship one item daily from stores at a premium. Wounds interrupt the caravan. Choose a cargo."
		for item: String in ["ore","wood","carrot"]:
			rows.append(_button(s,i,site,"route:"+item, "Send " + item.capitalize(), "%dg per load" % _route_price(s,site,item)))
		if site.route:
			rows.append(_button(s,i,site,"route:stop","Pause caravan"))
	elif p[0] == "growth":
		body = "Build within 16 tiles of the flag. %d blocks   ·   %d standing\n" % [c.blocks,site.rep]
		body += "Outpost · 5 blocks, 1 worker\nVillage · 10 blocks, 2 workers, stove\nTown · 20 blocks, 3 workers, wall\nCity · 40 blocks, 4 workers, wall, stove, brew stand, 25 standing"
		body += "\nTown raids give one day's warning. Guards, walls and iron beams defend your doors. A table and a lit roof lift spirits each day."
		rows.append(s.row("back", "Return"))
	else:
		if damage > 0 and here:
			rows.append(_button(s,i,site,"repair","Repair defenses","2 wood, 2 stone   ·   Restore 1 damage"))
		if site.raid > 0:
			var waves := _raid_waves(site)
			var wave := _raid_wave(s,site,at)
			var stopped := _intercepted(s,site,at)
			var reward := 2 if waves == 1 else 1
			body += "\nResolves at midnight starting day %d   ·   Defense %d of %d   ·   Raiders stopped %d / %d" % [site.raid,_power(s,site,c,at),_threat(s),stopped,3 * waves]
			var auto: Dictionary = site.get("raid_auto",{})
			var auto_wait := waves >= 3 and not auto.is_empty() and (wave > int(auto.get("wave",-1)) or float(auto.get("delay",-1.0)) >= 0.0)
			if wave < waves:
				body += "\nWave %d / %d. " % [wave + 1,waves]
				if waves >= 3:
					if auto_wait:
						body += "Next wave gathers for 12 seconds of active play near this flag. "
					elif auto.is_empty():
						body += "Start at the flag. Later waves arrive after 12 seconds of active play nearby and bring tougher raiders. "
					else:
						body += "This wave is active. Return here to recall missing raiders. "
				elif wave > 0:
					body += "Previous wave stopped. Start the next group at the flag. "
			else:
				body += "\nAll waves stopped. "
			body += "A town attracts a raid every seven days. Stop raiders before midnight for +%d defense each. Resting or travel past midnight resolves the raid." % reward
			if waves > 1:
				body += " The final wave includes a Berserker."
			if here and wave < waves and not auto_wait:
				rows.append(_button(s,i,site,"intercept:%d" % wave,"Intercept raiders", "Wave %d / %d   ·   +%d defense per raider" % [wave+1,waves,reward]))
			if not site.fortified and here:
				rows.append(_button(s,i,site,"fortify","Reinforce watch", "Spend 2 wood, 2 stone for +4 defense"))
		if not site.goods.is_empty() or site.gold:
			var cargo := PackedStringArray()
			for item: String in site.goods:
				cargo.append("%d %s" % [site.goods[item],item])
			cargo.append("%dg" % site.gold)
			rows.append(_button(s,i,site,"collect","Collect at flag" if here else "Stored at flag", ", ".join(cargo)))
		if here:
			var available := maxi(0, STORE_LIMIT - _size(site.goods))
			for item: String in CARGO:
				if int(s.bag.get(item,0)) > 0:
					rows.append(_button(s,i,site,"deposit:%s:1" % item,"Deposit 1 " + item, "%d / %d in store" % [_size(site.goods),STORE_LIMIT]))
					if int(s.bag.get(item,0)) >= 5:
						rows.append(_button(s,i,site,"deposit:%s:5" % item,"Deposit 5 " + item, "%d spaces available" % available))
			if site.wounded > s.day + 1 and not site.get("treated",false):
				var tonic := "tonic"
				for grade: int in range(5):
					var variant := "tonic" if grade == 0 else "tonic@%d" % grade
					if int(s.bag.get(variant,0)) > 0:
						tonic = variant
						break
				rows.append(_button(s,i,site,"treat:" + tonic,"Treat the wounded", "2 herbs, 1 %s   ·   Recover one day sooner, up to +10 morale" % Stock.title(tonic)))
			_crew(c,site,i,s,rows)
			if c.get("bed",0) == 0:
				body += "\nBuild a bed nearby to sponsor a worker."
			if rank >= 1:
				rows.append(_button(s,i,site,"feast","Send food to the watch", "1 Carrot, 1 Herb   ·   +15 morale"))
			if rank >= 2:
				rows.append(s.row("page:route:%d" % i, "Ironhold caravan", site.route.capitalize() if site.route else "No cargo selected"))
				if not site.focus:
					rows.append(_button(s,i,site,"focus:ward","Charter the guard", "Permanent   ·   +2 defense"))
					rows.append(_button(s,i,site,"focus:trade","Charter the guild", "Permanent   ·   +50% caravan gold"))
			if rank >= 3:
				rows.append(_button(s,i,site,"levy","End tax" if site.tax else "Levy tax", "2g per worker daily   ·   -3 morale"))
		else:
			body += "\nVisit the flag for work and supplies."
		rows.append(s.row("page:growth:%d" % i,"Growth requirements", "%d blocks   ·   %d standing" % [c.blocks,site.rep]))
	return {"title":title, "body":body, "rows":rows}

static func act(s: State, p: PackedStringArray) -> String:
	if p.size() < 4:
		return ""
	var i := int(p[1])
	var sites := flags(s)
	if i < 0 or i >= sites.size() or i >= NAMES.size():
		return ""
	var at := sites[i]
	var site := _ledger(s,at)
	var c := _counts(s,at)
	if int(p[2]) != int(site.rev):
		return ""
	if s.mode != "field" or s.pos.distance_to(Vector2(at)) > 2.1:
		s.notify("Stand beside the flag first.")
		return ""
	var rank := tier(c,site)
	var route := ""
	match p[3]:
		"invite":
			if site.workers.size() >= mini(4,c.get("bed",0)):
				return ""
			if not s.trade({}, {}, -15):
				s.notify("Sponsorship needs 15g.")
				return ""
			var person: String = CREWS[i][site.workers.size()]
			site.workers[person] = ""
			s.notify(person + " has arrived. Assign a shift.")
		"work":
			if p.size() != 6 or not site.workers.has(p[4]) or not WORK.has(p[5]):
				return ""
			if not c.has(WORK[p[5]][1]):
				s.notify("Build a " + WORK[p[5]][1] + " here first.")
				return ""
			site.workers[p[4]] = p[5]
			route = "back"
		"collect":
			if site.goods.is_empty() and site.gold == 0:
				return ""
			if not Stock.trade(s,{},site.goods,site.gold,Food.receipt(s.day,site,site.goods)):
				s.notify("Make space first. Goods remain in stores.")
				return ""
			s.notify("Claimed %d goods and %dg." % [_size(site.goods),site.gold])
			site.erase("food_lots")
			site.goods = {}
			site.gold = 0
			s.sound("loot")
		"deposit":
			if p.size() != 6 or p[4] not in CARGO or p[5] not in ["1","5"]:
				return ""
			var item := p[4]
			var amount := int(p[5])
			if _size(site.goods) + amount > STORE_LIMIT:
				s.notify("Not enough room for the full deposit.")
				return ""
			var received := Food.receipt(s.day,s.flags,{item:amount})
			if not s.trade({item:amount},{}):
				s.notify("The full deposit must be in your pack.")
				return ""
			Food.credit(site,received)
			site.goods[item] = int(site.goods.get(item,0)) + amount
			s.notify("Stored %d %s for the refuge." % [amount,item])
		"treat":
			if p.size() != 5 or p[4] not in ["tonic","tonic@1","tonic@2","tonic@3","tonic@4"] or site.get("treated",false) or site.wounded <= s.day + 1:
				return ""
			if not s.trade({"herb":2,p[4]:1},{}):
				s.notify("Treatment needs two herbs and the shown tonic.")
				return ""
			site.wounded = maxi(s.day + 1,site.wounded - 1)
			var morale_gain := mini(10,100 - int(site.spirit))
			site.spirit += morale_gain
			site.treated = true
			s.notify("The wounded will recover on day %d. Morale +%d." % [site.wounded,morale_gain])
		"feast":
			if rank < 1 or site.spirit >= 100:
				return ""
			if not s.trade({"carrot":1,"herb":1},{}):
				s.notify("A carrot and herb make a watcher's broth.")
				return ""
			site.spirit = mini(100, site.spirit + 15)
		"intercept":
			var wave := _raid_wave(s,site,at)
			if site.raid <= s.day or wave >= _raid_waves(site) or p.size() != 5 or not p[4].is_valid_int() or int(p[4]) != wave:
				return ""
			if _raid_waves(site) >= 3:
				var auto: Dictionary = site.get("raid_auto",{})
				if not auto.is_empty() and (wave > int(auto.get("wave",-1)) or float(auto.get("delay",-1.0)) >= 0.0):
					return ""
				if auto.is_empty():
					site.raid_auto = {"wave":wave,"delay":-1.0,"retry":1.0}
			_intercept(s,site,at,wave)
			return "close"
		"repair":
			if p.size() != 4 or int(site.get("damage",0)) <= 0:
				return ""
			if not s.trade({"wood":2,"stone":2}, {}):
				s.notify("Repair needs two wood and two stone.")
				return ""
			site.damage = maxi(0,int(site.damage)-1)
			s.notify("Infrastructure repaired. Defense +2 and each worker can produce one more good.")
		"fortify":
			if site.raid == 0 or site.fortified:
				return ""
			if not s.trade({"wood":2, "stone":2}, {}):
				s.notify("Need two wood and two stone.")
				return ""
			site.fortified = true
		"route":
			if rank < 2 or p.size() != 5 or p[4] not in ["wood","ore","carrot","stop"]:
				return ""
			site.route = "" if p[4] == "stop" else p[4]
			route = "back"
		"focus":
			if rank < 2 or site.focus or p.size() != 5 or p[4] not in ["ward","trade"]:
				return ""
			site.focus = p[4]
		"levy":
			if rank < 3:
				return ""
			site.tax = not site.tax
		_:
			return ""
	site.rev += 1
	s.social.sites[at] = site
	return route

static func _route_price(s: State, site: Dictionary, item: String) -> int:
	return roundi(Market.value(item) * (3.0 if site.focus == "trade" else 2.0) * (1.0 + s.mod("sell")))

static func _raid(s: State, site: Dictionary, c: Dictionary, i: int, at: Vector2i) -> bool:
	if site.raid > 0 and s.day >= site.raid:
		var defense := _power(s,site,c,at)
		# Raiders who were not defeated withdraw at midnight. A cleared ID retains
		# normal combat's once-only reward behavior until its ordinary cleanup.
		for n: int in 3 * _raid_waves(site):
			var id := _raid_id(s,at,site.raid,n)
			for j: int in range(s.battle.get("mobs",[]).size()-1,-1,-1):
				if s.battle.mobs[j].id == id:
					s.battle.mobs.remove_at(j)
		site.raid = 0
		site.erase("raid_waves")
		site.erase("raid_auto")
		site.fortified = false
		if defense < _threat(s):
			site.damage = mini(3,int(site.get("damage",0))+1)
			site.spirit = maxi(0, site.spirit-15)
			site.wounded = s.day + (1 if s.difficulty == 0 else 2)
			site.erase("treated")
			s.notify("%s breached. Workers are recovering. Infrastructure damage %d / 3. Repair at the flag." % [NAMES[i],site.damage])
			return false
		site.gold += 30
		site.rep += 5
		site.spirit = mini(100,site.spirit + 10)
		s.notify("%s held! 30g in stores." % NAMES[i])
	elif tier(c,site) >= 3 and posmod(s.day+i,7) == 0:
		site.raid = s.day+1
		site.raid_waves = 3 if tier(c,site) == 3 else (5 if s.difficulty == 2 else 4)
		s.notify("%s expects %d raid waves before midnight. Defense %d of %d." % [NAMES[i],site.raid_waves,_power(s,site,c,at),_threat(s)])
		s.sound("warning")
	return true

static func _produce(s: State, site: Dictionary, c: Dictionary) -> void:
	var output := 0
	var morale := 1 if c.has("lantern") and c.has("roof") else 0
	if c.has("table"):
		morale += 1
	var level := tier(c,site)
	for job: String in site.workers.values():
		if job in ["guard", ""] or not c.has(WORK[job][1]):
			continue
		var amount: int = WORK[job][2] + (1 if site.spirit >= 80 else 0)
		if site.spirit < 35:
			amount = 1
		amount = maxi(0, amount - clampi(int(site.get("damage",0)),0,3))
		amount = mini(amount,STORE_LIMIT - _size(site.goods))
		if amount > 0:
			Food.credit(site,Food.receipt(s.day,{},{job:amount}))
			site.goods[job] = int(site.goods.get(job,0)) + amount
			output += amount
	var item: String = site.route
	var income := 0
	if level >= 2 and item != "" and site.goods.get(item,0) > 0:
		income += _route_price(s,site,item)
		Food.debit(site,{item:1})
		site.goods[item] -= 1
		if site.goods[item] == 0:
			site.goods.erase(item)
		site.rep += 2
	if level >= 3 and site.tax and site.spirit >= 35:
		income += 2 * site.workers.size()
		morale -= 3
	site.gold += income
	site.spirit = clampi(site.spirit + morale, 0, 100)
	site.rep += 1 if output > 0 else 0
	site.last = "Day %d   ·   +%d goods, +%dg" % [s.day,output,income]

static func dawn(s: State) -> void:
	var sites := flags(s)
	for i: int in mini(sites.size(), NAMES.size()):
		var at := sites[i]
		if not s.social.sites.has(at):
			continue
		var site: Dictionary = s.social.sites[at]
		var c := _counts(s,at)
		site.rev += 1
		if not _raid(s,site,c,i,at) or s.day < site.wounded:
			continue
		if c.get("bed",0) < site.workers.size():
			site.spirit = maxi(0,site.spirit - 2)
			continue
		_produce(s,site,c)
