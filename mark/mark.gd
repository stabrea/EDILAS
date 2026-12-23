extends "res://mark/rules.gd"

# A page is a read-only projection. Purchases recheck prerequisites and prices
# even if a page is stale. Selection and stance switches do not reset cooldowns.
const Sigil = preload("res://mark/sigil.gd")
const Lessons = preload("res://mark/attunement.gd")
const SHOP := {
	"heal":[5, 10, "Mend", "Restore full health outside battle."],
	"vigor":[5, 8, "Second wind", "Restore stamina outside battle."],
	"lesson":[5, 30, "Scholar's scroll", "Double XP on the next eight skill actions."],
	"reset":[5, 25, "Return all attributes", "Recover every point to spend again."],
	"retrain":[13, 40, "Change vocation today", "Lift the career cooldown once."],
	"wake":[31, 60, "Still water", "Clear exposure and restore both bars outside battle."],
	"weekly":[13, 30, "The weekly offering", "One purchase per seven days."]
}
const WEEKLY := [
	{"iron":3, "seed":5}, {"crystal":2, "berry":4}, {"hide":3, "herb":3}, {"essence":1, "meat":3}
]
const TITLES := {
	"sheet":"The Mark", "stats":"Shape the Mark", "focus":"Focus three points", "bulk":"Allocate points", "allocate":"Allocate points", "skills":"Practice", "mastery":"Weapon mastery",
	"career":"Choose a vocation", "daily":"Daily vows", "store":"The Mark store",
	"affinity":"Affinity", "imprints":"Imprints", "board":"Resolve Board",
	"pacts":"Pacts", "dawn":"Borrowed dawn", "effects":"Active effects", "lessons":"Field magic"
}
const MIN_LEVEL := {"stats":3, "focus":3, "bulk":3, "allocate":3, "career":5, "store":5, "daily":5, "affinity":10, "board":21, "dawn":41}

func _voice(s: State) -> String:
	match s.ending:
		"sacrifice": return "The light has faded. The relics remember what your hands learned."
		"paradise": return "The gold is still warm. Even a memory can carry a promise."
		"ascension": return "I wore your choices on my skin. Now the world wears them."
	if s.flags.get("awakened", false):
		return "I was made to guide you. I was never told I would worry."
	if s.chapter >= 4:
		return "Observation recorded. Please come back in one piece."
	if s.level < 3:
		return "A pulse beneath the wrist. Work, fight or explore to shape it at level 3."
	if s.level < 5:
		return "Lines gather into a circle. Daily vows and the store open at level 5."
	if s.level < 10:
		return "The light watches your habits. It will name your affinity at level 10."
	if s.level < 21:
		return "Seven clusters of stars. At level 21 you can trace their paths."
	return "Your steps have drawn a map of stars."

const PAGE_ICONS := {
	"page:stats":"mark", "page:skills":"skills", "page:effects":"heart", "page:lessons":"arcane",
	"page:mastery":"equipment", "page:imprints":"imprint", "page:daily":"daily",
	"page:career":"merchant", "page:store":"shop", "page:affinity":"essence",
	"page:dawn":"day", "page:board":"waystone", "page:pacts":"veil_cloak", "go:combat:gear":"sword"
}

func _sheet(s: State, rows: Array) -> String:
	var m := s.mark
	var xp := "Peak" if s.level >= 50 else "%d / %d XP" % [s.xp, next_xp(s)]
	if s.mark.lesson > 0:
		xp += "   ·   2× for %d actions" % s.mark.lesson
	if s.level >= 3:
		rows.append(s.row("page:stats", "Attributes   ·   %d unspent" % m.points, "Vitality, strength and four more"))
	rows.append(s.row("page:lessons","Field magic",Lessons.status(s)))
	rows.append(s.row("page:effects", "Active effects", "What your choices change"))
	rows.append(s.row("page:skills", "Practice", "Nine skills grow through use"))
	if _open(s,"stance",s.weapon) and str(m.stances.get(s.weapon,"")).is_empty():
		rows.append(s.row("page:stance:" + s.weapon, "Choose " + Stance.title(s.weapon) + " stance", "Mastery 5 unlocked"))
	rows.append(s.row("page:mastery", "Weapon mastery", "Choose a stance at mastery 5"))
	if s.level >= 41:
		var spent: bool = m.get("radiance_day",0) == s.day
		rows.append(s.row("page:dawn","Borrowed dawn","Used today" if spent else "Refill stamina and recall an Imprint"))
	if not m.imprints.is_empty():
		var active: String = "Silent" if pact(s,"silence") else Book.IMPRINTS[m.imprint][0]
		rows.append(s.row("page:imprints", "Imprints   ·   " + active, "Boss power" if not Lessons.equipped(s).is_empty() else "Change your active power"))
	if s.level >= 5:
		var role: String = Book.CAREERS[m.career][0] if m.career != "" else "Choose a vocation"
		rows.append(s.row("page:career", role, "One calling at a time"))
		rows.append(s.row("page:daily", "Daily vows", "Three optional tasks, new each day"))
		rows.append(s.row("page:store", "Mark store   ·   %d coins" % m.coins, "Spend coins from vows, ranks and bosses"))
	if s.level >= 10:
		rows.append(s.row("page:affinity", "Affinity   ·   " + str(m.affinity).capitalize(), "See what the Mark learned"))
	if s.level >= 21:
		rows.append(s.row("page:board", "Resolve Board   ·   %d points" % m.resolve, "Invest in seven constellations"))
	if s.flags.get("awakened", false):
		rows.append(s.row("page:pacts", "Pacts   ·   %d active" % m.pacts.size(), "Make a bargain at home or a campfire"))
	rows.append(s.row("go:combat:gear", "Equipment", "Inspect and switch weapons"))
	for entry: Dictionary in rows:
		entry.icon = "equipment" if str(entry.id).begins_with("page:stance:") else PAGE_ICONS.get(entry.id,"")
	return "Rank %s   ·   Level %d   ·   %s\n%s" % [rank(s), s.level, xp, _voice(s)]

func _effects(s: State, rows: Array) -> String:
	for key: String in ["power","guard","speed","dodge","haste","crit","imprint","resistance","xp","quality","loot","discount","build","sell","fury"]:
		var value := s.mod(key)
		if is_zero_approx(value):
			continue
		var label: String = {
			"fury":"Enemy speed", "haste":"Stamina recovery", "dodge":"Dodge window",
			"imprint":"Imprint cooldown cut", "power":"Attack bonus", "guard":"Guard",
			"resistance":"Exposure resistance", "xp":"XP", "crit":"Critical chance",
			"quality":"Meal quality", "loot":"Essence chance", "build":"Building discount"
		}.get(key, key.capitalize())
		rows.append(s.row("inspect:" + key, label, "%+.1f%%" % (100.0 * value)))
	for key: String in ["damage","armor","stamina","yield","garden"]:
		if not is_zero_approx(s.mod(key)):
			rows.append(s.row("inspect:" + key, key.capitalize(), "%+.1f" % s.mod(key)))
	if rows.is_empty():
		rows.append(s.row("page:skills", "Practice", "Gain bonuses through use"))
	return "%d / %d health   ·   %d / %d stamina\nBonuses with %s now, before local caps." % [s.hp,s.max_hp,s.stamina,s.max_stamina,s.weapon]

func _mastery(s: State, rows: Array) -> String:
	var weapons: Array = Book.WEAPONS.duplicate()
	weapons.erase(s.weapon)
	weapons.push_front(s.weapon)
	for weapon: String in weapons:
		var level: int = s.mark.mastery.get(weapon,1)
		var active: String = s.mark.stances.get(weapon, "")
		var desc := "Stances open at mastery 5"
		if level >= 5:
			desc = "Choose a stance" if active == "" else Book.STANCES[weapon][0 if active.ends_with("1") else 2]
		var target := "page:stance:" + weapon if level >= 5 else "inspect:" + weapon
		rows.append(s.row(target, "%s   ·   %d / 20" % [Stance.title(weapon),level], Stance.SCALING[Stance.attribute(weapon)] + "   ·   " + desc,weapon))
	return "Win fights to train your weapon. Mastery 5, 10, 15 and 20 add 10%, 20%, 30% and 50% power."

func _daily(s: State, rows: Array) -> String:
	for key: String in s.mark.daily:
		var task: Array = Book.TASKS[key]
		var count: int = s.mark.daily[key]
		var detail := "Earn " + key + " XP"
		if count >= task[1]:
			detail = "Complete   ·   Paid"
		rows.append(s.row("inspect:" + key, "%s   ·   %d / %d" % [task[0], count, task[1]], detail,key))
	return "Day %d   ·   Each pays 5 coins and 25 XP. All three pay 20 coins, 100 XP and 1 Board point in total. No penalty for skipping." % s.day

func _shop_price(s: State, key: String) -> int:
	return ceili(float(SHOP[key][1]) * (0.75 if _star(s,"light") > 0 else 1.0))

func _week(s: State) -> int:
	return floori((s.day - 1) / 7.0)

func _stock(s: State) -> Dictionary:
	var goods: Dictionary = WEEKLY[posmod(s.seed_value + _week(s), WEEKLY.size())].duplicate()
	if Branch.active(s,"light","mirror"):
		for id: String in goods:
			goods[id] *= 2
	return goods

func _store(s: State, rows: Array) -> String:
	for key: String in SHOP:
		var spec: Array = SHOP[key]
		if s.level < spec[0]:
			continue
		var detail: String = spec[3]
		if key == "weekly":
			if s.mark.weekly == _week(s):
				detail = "Sold out this week"
			else:
				var items: PackedStringArray = []
				var offer := _stock(s)
				for id: String in offer:
					items.append("%d %s" % [offer[id],id])
				detail = " + ".join(items)
		var icon: String = {
			"heal":"heart","vigor":"lightning","lesson":"book","reset":"mark",
			"retrain":"craft","wake":"tonic","weekly":"chest"
		}[key]
		rows.append(s.row("buy:" + key, "%s   ·   %d coins" % [spec[2],_shop_price(s,key)], detail, icon))
	return "%d Mark coins   ·   Separate from gold. New offerings at levels 13 and 31." % s.mark.coins

func _resting(s: State) -> bool:
	if s.mode == "room":
		return s.place in ["home","tavern"]
	return s.mode == "field" and not s.battle.get("aggro", false) and (s.near("campfire") or s.near("home"))

func _board(s: State, rows: Array) -> String:
	var held: Dictionary = s.mark.get("held",{})
	for item: String in held:
		rows.append(s.row("collect:" + item,"Collect one " + item,"%d held for you" % held[item],item))
	var index := 0
	for key: String in Book.STARS:
		var node: Array = Book.STARS[key]
		var count := _star(s,key)
		var learned: String = s.mark.get("branches",{}).get(key,"")
		var detail := "Reach the next region to reveal this path"
		if index <= s.unlocked or s.cycle > 0:
			if count < 2:
				detail = "%s   ·   %d points" % [node[1+count*2],3 if count == 0 else 7]
			else:
				detail = "Choose a keystone   ·   %d points" % Branch.PRICE if learned.is_empty() else Branch.STARS[learned][0]
		if Glyphs.current(s,key)!="":
			detail+="   ·   "+str(Glyphs.GLYPHS[Glyphs.current(s,key)][0])
		var icon: String = ["hearth","vine","anvil","slam","dive","phase","day"][index]
		rows.append(s.row("page:path:" + key, "%s   ·   %d / 3" % [node[0],count+int(not learned.is_empty())], detail,icon))
		index += 1
	if not s.mark.board.is_empty():
		rows.append(s.row("page:refund", "Refund every star", "Free this cycle" if s.mark.free_reset else "50 Mark coins"))
	return "%d Board points   ·   Gain 2 per level from 21, 5 per gate, 1 for all daily vows." % s.mark.resolve

func _pacts(s: State, rows: Array) -> String:
	for id: String in Book.PACTS:
		if id == "architect" and s.cycle < 2:
			continue
		var entry: Array = Book.PACTS[id]
		rows.append(s.row("page:pact:" + id, "%s   ·   %d / %d" % [entry[0],pact(s,id),entry[1]], str(entry[2])))
	var where := "Choose a pact to change it." if _resting(s) else "Return home, to the tavern or to a campfire to change these."
	return "%d active   ·   %s" % [s.mark.pacts.size(),where]

func _open(s: State, section: String, id: String) -> bool:
	if s.level < int(MIN_LEVEL.get(section, 1)):
		return false
	match section:
		"temper": return s.level >= 13 and id in s.mark.imprints and s.mark.imprint == id
		"stance": return id in Book.WEAPONS and int(s.mark.mastery.get(id,1)) >= 5
		"allocate": return id in Book.STATS
		"socket": return Glyphs.unlocked(s,id)
		"path": return s.level >= 21 and id in Book.STARS
		"refund": return s.level >= 21 and not s.mark.board.is_empty()
		"pact": return s.flags.get("awakened",false) and id in Book.PACTS and (id != "architect" or s.cycle >= 2)
		"pacts": return s.flags.get("awakened",false)
		"imprints": return not s.mark.imprints.is_empty()
	return section in TITLES

func panel(s: State, page: String) -> Dictionary:
	var section := page.get_slice(":",0)
	var id := page.get_slice(":",1)
	if not _open(s,section,id):
		section = "sheet"
	var rows: Array = []
	var m := s.mark
	var title: String = TITLES.get(section, "The Mark")
	var body := ""
	match section:
		"sheet": body = _sheet(s,rows)
		"lessons": return Lessons.panel(s)
		"effects": body = _effects(s,rows)
		"daily": body = _daily(s,rows)
		"store": body = _store(s,rows)
		"mastery": body = _mastery(s,rows)
		"board": body = _board(s,rows)
		"pacts": body = _pacts(s,rows)
		"stats":
			body = "%d points left   ·   Gains taper after 30, 50 and 70. Reset in the store." % m.points
			for key: String in Book.STATS:
				var base := 5 + int(m.stats.get(key,0))
				rows.append(s.row("raise:" + key, "%s   ·   %d" % [Book.STATS[key][0],base],Book.STATS[key][1],key))
			if m.points >= 2:
				rows.append(s.row("page:bulk","Allocate multiple points","Choose an attribute and exact amount", "mark"))
			if m.points >= 3:
				rows.append(s.row("page:focus","Spend three at once","Choose one attribute"))
		"bulk":
			body = "%d points available. Choose an attribute, then an amount." % m.points
			for key: String in Book.STATS:
				rows.append(s.row("page:allocate:" + key, "%s   ·   %d" % [Book.STATS[key][0],5 + int(m.stats.get(key,0))],Book.STATS[key][1],key))
		"allocate":
			title = "Allocate to " + str(Book.STATS[id][0])
			var current := int(m.stats.get(id,0))
			body = "%d points available. Allocation is immediate; reset in the Mark store." % m.points
			var amounts: Array[int] = []
			for amount: int in [5,10,int(m.points)]:
				if amount > 0 and amount <= m.points and amount not in amounts:
					amounts.append(amount)
					rows.append(s.row("batch:%s:%d:%d:%d" % [id,amount,m.points,current],"Allocate %d points" % amount,"%s rises from %d to %d" % [Book.STATS[id][0],5+current,5+current+amount],id))
		"focus":
			body = "%d points left   ·   Invest three in the attribute you choose." % m.points
			for key: String in Book.STATS:
				rows.append(s.row("focus:" + key, "%s   ·   %d" % [Book.STATS[key][0],5 + int(m.stats.get(key,0))],Book.STATS[key][1],key))
		"skills":
			body = "Skill levels run from 1 to 25. Actions earn practice and character XP together."
			for key: String in Book.SKILLS:
				rows.append(s.row("inspect:" + key,"%s   ·   %d" % [key.capitalize(),skill_level(s,key)],Book.SKILLS[key],key))
		"career":
			body = "Choose once a day. Practice your active vocation to keep its ranks even when you switch."
			if not str(m.career).is_empty():
				var level:=career_level(s,m.career)
				var path: Array = Book.GROWTH[m.career]
				body += "\n%s   ·   +%d%% %s. At rank 10, %s" % [Book.CAREERS[m.career][0],level-1,path[1],str(path[2]).to_lower()]
			for key: String in Book.CAREERS:
				var career: Array = Book.CAREERS[key]
				var label := "%s   ·   %d / 10" % [career[0],career_level(s,key)]
				var detail := "%s   ·   Train through %s" % [career[2],career[1]]
				rows.append(s.row("job:" + key,label + ("   ·   active" if m.career==key else ""),detail,key))
		"affinity":
			body = "The Mark saw %s in your first ten levels. Keep it or choose another for 20 coins. You have %d." % [str(m.diagnosis).capitalize(),m.coins]
			for key: String in Book.AFFINITIES:
				var a: Array = Book.AFFINITIES[key]
				var count := "   ·   %d" % int(m.tallies.get(key,0)) if key != "anomaly" else ""
				rows.append(s.row("attune:" + key,str(a[0]) + ("   ·   active" if m.affinity==key else ""),str(a[1]) + count + "   ·   " + str(a[2])))
		"imprints":
			body = "Carry one gift from the gates. Switching keeps the current cooldown."
			if not Lessons.equipped(s).is_empty():
				body += " Set your field spell aside in Field magic to use this gift while exploring."
			for key: String in m.imprints:
				var spec: Array = Book.IMPRINTS[key]
				var label := "%s   ·   %d / 3" % [spec[0],1+int(m.get("tempered",{}).get(key,0))]
				rows.append(s.row("equip:" + key,label + ("   ·   active" if m.imprint==key else ""),spec[1],"earth_shield" if key=="shield" else key))
			if s.level >= 13 and m.imprint != "":
				rows.append(s.row("page:temper:" + m.imprint,"Temper the active Imprint","Spend essence to shorten future cooldowns","essence"))
		"temper":
			title = Book.IMPRINTS[id][0]
			var tier: int = m.get("tempered",{}).get(id,0)
			body = "Rank %d / 3   ·   Each upgrade reduces this Imprint's cooldown by 5%% of its base time. The total reduction caps at 50%%.\nYou carry %d essence." % [tier+1,s.count("essence")]
			if tier >= 2:
				rows.append(s.row("back","Fully tempered"))
			else:
				rows.append(s.row("back","Keep my essence"))
				rows.append(s.row("temper:%s:%d" % [id,tier],"Temper to rank %d" % (tier+2),"%d essence" % (2+2*tier),"essence"))
		"dawn":
			body = "Rank S   ·   Once per day, call the light back to your wrist. Restore stamina and ready your Imprint immediately. Active powers keep their duration."
			if m.get("radiance_day",0) == s.day:
				rows.append(s.row("back","The light is spent","Returns tomorrow"))
			else:
				rows.append(s.row("back","Keep the light"))
				rows.append(s.row("radiance","Call back the light","Spend today's charge"))
		"stance":
			title = Stance.title(id) + " stance"
			body = "Choose one. You can change it for free."
			var spec: Array = Book.STANCES[id]
			for i: int in 2:
				var choice := id + str(i+1)
				rows.append(s.row("style:" + choice,str(spec[i*2]) + ("   ·   active" if m.stances.get(id)==choice else ""),spec[i*2+1]))
		"socket":
			title="Glyph   ·   "+str(Book.STARS[id][0])
			body=Glyphs.describe(s,id,rows)
		"path":
			var node: Array = Book.STARS[id]
			var count := _star(s,id)
			title = node[0]
			body = "%d points   ·   %s, %s\n%s, %s" % [m.resolve,node[1],node[2],node[3],node[4]]
			if Book.STARS.keys().find(id) > s.unlocked and s.cycle == 0:
				rows.append(s.row("back","Still beyond the gate","Discover the matching region"))
			elif count < 2:
				rows.append(s.row("unlock:" + id + ":" + str(count), "Learn " + str(node[1 + count*2]), "%d Board points" % [3 if count == 0 else 7]))
			else:
				var selected: String=m.get("branches",{}).get(id,"")
				if selected=="":
					body+="\nChoose one keystone for %d Board points." % Branch.PRICE
				else:
					body+="\nChange at a hearth for %d Mark coins. You have %d." % [Branch.SWITCH,m.coins]
					if selected=="training":
						body+=" Practice left for %d victories." % m.get("training_left",0)
				for star: String in Branch.CHOICES[id]:
					var spec: Array=Branch.STARS[star]
					var label: String=spec[0] + ("   ·   active" if selected==star else "")
					rows.append(s.row("branch:"+id+":"+star,label,spec[1],spec[2]))
			if Glyphs.unlocked(s,id):
				var glyph:=Glyphs.current(s,id)
				var name: String="Carve a glyph" if glyph=="" else "Glyph of "+str(Glyphs.GLYPHS[glyph][0])
				rows.append(s.row("page:socket:"+id,name,"%d of 3 nearby constellations lit" % Glyphs.strength(s,id),"rune"))
		"pact":
			var spec: Array = Book.PACTS[id]
			title = "Pact of " + str(spec[0])
			body = "%s. %s.\nNow at %d / %d." % [spec[2],spec[3],pact(s,id),spec[1]]
			if not _resting(s):
				rows.append(s.row("back","Find a hearth first"))
			else:
				if pact(s,id) < spec[1]:
					rows.append(s.row("swear:" + id + ":" + str(pact(s,id)), "Swear this pact" if not pact(s,id) else "Increase by one", "Persists until released"))
				if pact(s,id) > 0:
					rows.append(s.row("release:" + id, "Release this pact", "Health is not replenished"))
		"refund":
			title = "Return the stars"
			body = "Remove every constellation effect and recover all spent Board points?"
			rows.append(s.row("back","Keep my stars"))
			rows.append(s.row("refund","Refund my points","Free this cycle" if m.free_reset else "50 Mark coins"))
	var result := {"title":title,"body":body,"rows":rows}
	if section in ["sheet","board","path","socket","pacts"]:
		result.sigil = ImageTexture.create_from_image(Sigil.render(s, id))
	return result

func _can_pay(s: State, price: int) -> bool:
	if s.mark.coins < price:
		s.notify("Need %d more Mark coins." % (price - s.mark.coins))
		return false
	return true

func _buy(s: State, id: String) -> void:
	if id not in SHOP or s.level < SHOP[id][0]:
		return
	var cost := _shop_price(s,id)
	if not _can_pay(s,cost):
		return
	if id in ["heal","vigor","wake"] and (s.battle.get("aggro",false) or s.mode=="arena" or s.hp<=0):
		s.notify("Reach safety before drawing on the Mark.")
		return
	match id:
		"heal":
			if s.hp >= s.max_hp:
				s.notify("Already at full health.")
				return
			s.hp = s.max_hp
		"vigor":
			if s.stamina >= s.max_stamina:
				s.notify("Stamina is full.")
				return
			s.stamina = s.max_stamina
		"wake":
			if s.hp >= s.max_hp and s.stamina >= s.max_stamina and s.exposure <= 0:
				s.notify("No need for this yet.")
				return
			s.hp = s.max_hp
			s.stamina = s.max_stamina
			s.exposure = 0
		"lesson":
			if s.mark.lesson > 0:
				s.notify("Scroll active for %d more actions." % s.mark.lesson)
				return
			s.mark.lesson = 8
		"weekly":
			if s.mark.weekly == _week(s):
				s.notify("Sold out this week.")
				return
			if not s.trade({},_stock(s)):
				s.notify("Make room in your bag. You kept your coins.")
				return
			s.mark.weekly = _week(s)
		"reset":
			if s.mark.stats.is_empty():
				s.notify("All points are already free.")
				return
			s.mark.points = s.level * 3
			s.mark.stats = {}
		"retrain":
			if s.mark.career_day != s.day:
				s.notify("You can already change vocation today.")
				return
			s.mark.career_day = 0
	s.mark.coins -= cost
	s.notify("%s   ·   %d coins left" % [SHOP[id][2],s.mark.coins])
	s.sound("coin")

func _set_pact(s: State, id: String, value: int) -> void:
	if not _open(s,"pact",id) or value < 0 or value > Book.PACTS[id][1]:
		return
	if not _resting(s):
		s.notify("Return home, to the tavern or a campfire.")
		return
	if value == pact(s,id):
		return
	if value == 0:
		s.mark.pacts.erase(id)
	else:
		s.mark.pacts[id] = value
	if id == "silence":
		if value == 0:
			s.mark.imprint = s.mark.saved_imprint
			s.mark.saved_imprint = ""
		else:
			s.mark.saved_imprint = s.mark.imprint
			s.mark.imprint = ""
	s.notify("%s   ·   %s" % [Book.PACTS[id][0],"Released" if not value else "Sworn"])
	s.sound("mark")

func _inspect(s: State, id: String) -> void:
	if id in Book.SKILLS:
		var level := skill_level(s,id)
		var xp: int = s.mark.skills.get(id,0)
		if level < 25:
			s.notify("%s   ·   %d XP to next skill level" % [id.capitalize(),2*level*level+18*level-xp])
		else:
			s.notify(id.capitalize() + "   ·   Mastered")
	elif id in Book.WEAPONS:
		s.notify("%s   ·   %d more mastery XP to choose a stance" % [id.capitalize(),100 - int(s.mark.training.get(id,0))])
	else:
		s.notify("Net modifier   ·   %s %+.2f" % [id.capitalize(),s.mod(id)])

func act(s: State, action: String) -> String:
	var kind := action.get_slice(":",0)
	var id := action.get_slice(":",1)
	var stage := action.get_slice(":",2)
	var m := s.mark
	match kind:
		"lesson":
			Lessons.choose(s,action)
			return ""
		"radiance":
			if s.level < 41 or m.get("radiance_day",0) == s.day or s.hp<=0 or s.mode=="arena":
				return ""
			if s.stamina >= s.max_stamina and float(s.battle.get("imprint_cd",0.0))<=0:
				s.notify("No need to spend today's light.")
				return ""
			s.mark.radiance_day = s.day
			s.stamina = s.max_stamina
			s.battle.imprint_cd = 0.0
			s.notify("Borrowed dawn   ·   The light returns.")
			s.sound("mark")
			return "back"
		"inspect":
			_inspect(s,id)
			return ""
		"batch":
			if s.level < 3 or id not in Book.STATS or action.get_slice_count(":") != 5:
				return ""
			var amount_text := action.get_slice(":",2)
			var points_text := action.get_slice(":",3)
			var stat_text := action.get_slice(":",4)
			if not amount_text.is_valid_int() or not points_text.is_valid_int() or not stat_text.is_valid_int():
				return ""
			var amount := int(amount_text)
			if int(points_text) != m.points or int(stat_text) != int(m.stats.get(id,0)) or amount <= 0 or amount > m.points or (amount not in [5,10] and amount != m.points):
				s.notify("Points changed. Choose the amount again.")
				return ""
			m.stats[id] = int(m.stats.get(id,0)) + amount
			m.points -= amount
			s.sound("mark")
			_rebuild(s)
			return "page:stats"
		"raise", "focus":
			if s.level < 3 or id not in Book.STATS:
				return ""
			var cost := 3 if kind == "focus" else 1
			if m.points < cost:
				s.notify("You need %d more points." % (cost-m.points))
				return ""
			m.stats[id] = int(m.stats.get(id,0)) + cost
			m.points -= cost
			s.sound("mark")
		"job":
			if s.level < 5 or id not in Book.CAREERS or id == m.career:
				return ""
			if m.career_day == s.day:
				s.notify("You can change vocation tomorrow.")
				return ""
			m.career = id
			m.career_day = s.day
			s.notify(Book.CAREERS[id][0] + "   ·   " + Book.CAREERS[id][2])
		"attune":
			if s.level < 10 or id not in Book.AFFINITIES or m.affinity == id or not _can_pay(s,20):
				return ""
			m.affinity = id
			m.coins -= 20
			s.notify("Attuned to " + id.capitalize())
		"equip":
			if id not in m.imprints:
				return ""
			if pact(s,"silence"):
				s.notify("The Pact of Silence binds your gifts.")
				return ""
			m.imprint = id
			s.notify(Book.IMPRINTS[id][0] + "   ·   Equipped")
		"temper":
			if not _open(s,"temper",id):
				return ""
			var tier: int = m.get("tempered",{}).get(id,0)
			if tier>=2 or str(tier)!=stage:
				return ""
			if not s.trade({"essence":2+2*tier},{}):
				s.notify("Gather more essence from the Corruption.")
				return ""
			var ranks: Dictionary = m.get_or_add("tempered",{})
			ranks[id] = tier+1
			s.sound("mark")
			s.notify("Tempered   ·   The next cooldown will be shorter.")
		"style":
			var weapon := id.left(-1)
			if not _open(s,"stance",weapon) or id.right(1) not in ["1","2"]:
				return ""
			m.stances[weapon] = id
			s.notify(Stance.title(weapon) + " stance chosen.")
		"buy":
			_buy(s,id)
		"clear","carve","set":
			if not Glyphs.act(s,kind,id,stage):
				return ""
		"collect":
			Branch.claim(s,id)
			return ""
		"branch":
			Branch.choose(s,id,stage,_resting(s))
			return ""
		"unlock":
			if not _open(s,"path",id) or stage != str(_star(s,id)) or _star(s,id) >= 2:
				return ""
			if s.cycle == 0 and Book.STARS.keys().find(id) > s.unlocked:
				return ""
			var cost := 3 if _star(s,id) == 0 else 7
			if m.resolve < cost:
				s.notify("Need %d more Board points." % (cost-m.resolve))
				return ""
			m.resolve -= cost
			m.board[id] = _star(s,id) + 1
			s.sound("mark")
		"refund":
			if not _open(s,"refund",id) or not _can_pay(s,0 if m.free_reset else 50):
				return ""
			for count: int in m.board.values():
				m.resolve += 3 if count == 1 else 10
			m.coins -= 0 if m.free_reset else 50
			m.free_reset = false
			Branch.refund(s)
			m.sockets={}
			m.board.clear()
			_rebuild(s)
			return "back"
		"swear":
			if stage == str(pact(s,id)):
				_set_pact(s,id,pact(s,id)+1)
		"release":
			_set_pact(s,id,0)
		_:
			return ""
	_rebuild(s)
	return ""
