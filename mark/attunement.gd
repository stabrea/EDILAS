extends RefCounted
## Teachers pass down one active field technique at a time. Gate Imprints
## keep the arena slot. Both draw on the same clock, even after switching.
const State = preload("res://core/state.gd")
const Space = preload("res://combat/space.gd")
const Ward = preload("res://combat/sanctuary.gd")
const FX = preload("res://combat/effects.gd")
const Swimming = preload("res://journey/swimming.gd")
const SCHOOLS := {
	"healer":{"title":"Healer", "spell":"Pulse stitch", "tutor":"elena", "icon":"heart",
		"cost":22, "cooldown":22, "hue":Color("#9fffd1"), "radius":1.0,
		"lesson":"Elena ties a thread around your wrist. “Feel the beat under it? Catch the gap between two beats.”"},
	"warden":{"title":"Ember warden", "spell":"Kiln glass", "tutor":"eldric", "icon":"campfire",
		"cost":28, "cooldown":30, "hue":Color("#ffbd58"), "radius":1.5,
		"lesson":"Eldric cups a cinder in his palm. “The glass will break. Make sure it breaks before you do.”"},
	"vector":{"title":"Vectorist", "spell":"Crosswind", "tutor":"eldric", "icon":"lightning",
		"cost":18, "cooldown":14, "hue":Color("#78e6ff"), "radius":3.0,
		"lesson":"Eldric rolls a bead down his sleeve. It turns a corner in midair. “Keep its speed. Change its path.”"},
	"echo":{"title":"Necromancer", "spell":"Last witness", "tutor":"eldric", "icon":"veil_cloak",
		"cost":32, "cooldown":24, "hue":Color("#c899ff"), "radius":0.6,
		"lesson":"An empty chair scrapes the floor. “One last deed,” Eldric whispers. “Then let them go.”"}
}
const PRACTICE := [0,4,12]

static func valid(mark: Dictionary) -> bool:
	if not mark.has("field_art"):
		return true
	var record: Variant = mark.field_art
	if record is not Dictionary or record.get("focus") is not String or record.get("casts") is not Dictionary:
		return false
	if record.get("tithe") is not int or record.tithe < 0:
		return false
	if not record.focus.is_empty() and not record.casts.has(record.focus):
		return false
	for id: Variant in record.casts:
		var count: Variant = record.casts[id]
		if id is not String or not SCHOOLS.has(id) or count is not int or count<0 or count>PRACTICE[-1]:
			return false
	return true

static func equipped(s: State) -> String:
	return s.mark.get("field_art",{}).get("focus","") if valid(s.mark) else ""

static func _muted(s: State) -> bool:
	return int(s.mark.get("pacts",{}).get("silence",0)) > 0

static func _rank(casts: int) -> int:
	return 3 if casts >= PRACTICE[2] else 2 if casts >= PRACTICE[1] else 1

static func _potency(s: State) -> int:
	# The existing staff modifier is Intelligence after affinity and stat caps.
	return clampi(roundi(15.0*s.mod("staff")),0,10)

static func _effect(s: State, id: String, rank: int) -> String:
	match id:
		"healer": return "Restore up to %d HP" % (12+6*rank+_potency(s))
		"warden": return "Block a hit and scorch nearby foes for %d" % (6+4*rank+_potency(s))
		"vector": return "Interrupt and push three foes %.1f tiles" % (0.9+rank*0.4)
		"echo": return "A fallen shade deals %d damage" % (19+9*rank+_potency(s))
	return ""

static func _whisper(s: State) -> bool:
	# The reflected roads and their scholar must both have been encountered.
	if not s.flags.get("awakened",false) or (s.minute>=360 and s.minute<1080):
		return false
	return s.flags.get("beyond",{}).get("shadow_world",{}).get("studied",false) and _near(s,"eldric")

static func _near(s: State, teacher: String) -> bool:
	return s.mode=="field" and s.region==0 and (s.near(teacher) or s.companion==teacher or preload("res://community/party.gd").second_id(s)==teacher)

static func _echo_ready(s: State) -> bool:
	return int(s.battle.get("kills",0)) > int(s.mark.field_art.tithe)

static func status(s: State) -> String:
	var id := equipped(s)
	if id.is_empty():
		return "Visit Elena or Eldric in Haven"
	var charge := _blocked_reason(s,id)
	if charge.is_empty() and id in ["vector","echo"] and _targets(s,3. if id=="vector" else 5.,1).is_empty():
		charge = "No foe in reach"
	return "%s  ·  %s" % [SCHOOLS[id].spell,"Ready" if charge.is_empty() else charge]

static func _blocked_reason(s:State,id:String)->String:
	if s.mode not in ["field","dungeon","shadow_field"] or s.hp<=0:return "Field only"
	if Swimming.active(s):return "Return to shore"
	if _muted(s):return "Silenced"
	if s.battle.get("imprint_cd",0)>0:return "%ds to recharge"%ceili(s.battle.imprint_cd)
	if s.stamina<SCHOOLS[id].cost:return "Need %d stamina"%SCHOOLS[id].cost
	if id=="healer" and s.hp>=s.max_hp:return "Already at full health"
	if id=="warden" and s.battle.shield>0:return "Ward still holds"
	if id=="echo" and not _echo_ready(s):return "Defeat a foe first"
	return ""

static func _tuition(casts: Dictionary) -> int:
	return 0 if casts.is_empty() else 12

static func panel(s: State) -> Dictionary:
	var rows: Array[Dictionary] = []
	var art: Dictionary = s.mark.get("field_art",{})
	var practice: Dictionary = art.get("casts",{})
	var active := equipped(s)
	var body := "Learn your first spell free. Each later lesson costs 12 gold."
	if s.mode=="arena":
		return {"title":"Field magic","body":"Bosses use your gate Imprint. Finish this fight to change field spells.","rows":[s.row("back","Return to the Mark")]}
	if not active.is_empty():
		body = "%s  ·  [Cast] to cast outside duels. Bosses use your Imprint." % status(s)
	elif not practice.is_empty():
		body = "Choose a spell to use outside duels. Changing spells keeps the cooldown."
	for id: String in SCHOOLS:
		var info: Dictionary = SCHOOLS[id]
		var ready := practice.has(id)
		if id=="echo" and not ready and not _whisper(s):
			continue
		var rank := _rank(practice.get(id,0))
		var detail := _effect(s,id,rank)
		var title := "%s  ·  %s" % [info.title,info.spell]
		var action := "lesson:focus:"+id
		if not ready:
			if _near(s,info.tutor):
				var cost := _tuition(practice)
				title += "  ·  Learn free" if cost==0 else "  ·  Learn for %dg" % cost
				action = ("lesson:learn:" if cost==0 else "lesson:study:")+id
			else:
				title += "  ·  Find "+str(info.tutor).capitalize()
				action = "lesson:find:"+id
		else:
			title = "%s  ·  %s %s" % [info.title,info.spell,["I","II","III"][rank-1]]
			if active==id:
				title += "  ✓"
				if rank<3:
					detail += "  ·  %d casts to advance" % (PRACTICE[rank]-practice[id])
				action = "lesson:inspect:"+id
		detail += "  ·  %d SP  ·  %ds" % [info.cost, info.cooldown]
		rows.append(s.row(action,title,detail,info.icon))
	if not active.is_empty():
		var label := "Return to Imprint" if not str(s.mark.get("imprint","")).is_empty() else "Set spell aside"
		rows.append(s.row("lesson:off:"+active,label,"Keep your practice","mark"))
	return {"title":"Field magic","body":body,"rows":rows}

static func choose(s: State, action: String) -> void:
	if not action.begins_with("lesson:") or action.get_slice_count(":")!=3 or not valid(s.mark) or s.hp<=0 or s.mode=="arena":
		return
	var verb := action.get_slice(":",1)
	var id := action.get_slice(":",2)
	if not SCHOOLS.has(id):
		return
	var info: Dictionary = SCHOOLS[id]
	var art: Dictionary = s.mark.get("field_art",{"focus":"","casts":{},"tithe":0})
	var learned: Dictionary = art.casts
	if id=="echo" and not learned.has(id) and not _whisper(s):
		return
	if verb=="find" and not learned.has(id):
		s.notify("Elena sees patients by the farmhouse." if id=="healer" else "Eldric studies the ward north of the farmhouse.")
		return
	if verb=="inspect" and art.focus==id:
		s.notify("Every victory stores one shade. Only one can wait." if id=="echo" else "Practice counts when the spell takes effect.")
		return
	if s.battle.get("aggro",false):
		s.notify("Leave combat before changing your spell.")
		return
	if verb=="off" and art.focus==id:
		art.focus = ""
		return
	if _muted(s):
		s.notify("The Pact of Silence binds your gifts.")
		return
	if verb in ["learn","study"]:
		if learned.has(id) or not _near(s,info.tutor):
			return
		var price := _tuition(learned)
		# An old free-lesson button must never spend gold.
		if (verb=="learn")!=(price==0):
			return
		if price>0 and not s.trade({},{},-price):
			s.notify("This lesson costs 12 gold.")
			return
		if id=="echo":
			art.tithe = int(s.battle.kills)
		learned[id] = 0
		s.notify(info.lesson)
	elif verb=="focus" and learned.has(id):
		s.notify("%s  ·  Equipped" % info.spell)
	else:
		return
	art.focus = id
	s.mark.field_art = art
	s.sound("mark")

static func _tip(s: State, text: String) -> bool:
	if s.battle.hint<=0.0:
		FX.text(s,s.pos,text,FX.SUN)
		s.battle.hint = 1.3
	return true

static func can_target(s:State,mob:Dictionary)->bool:
	return Ward.can_target(s,mob)

static func _targets(s: State, radius: float, limit: int) -> Array[Dictionary]:
	var nearby: Array[Dictionary] = []
	for mob: Dictionary in s.battle.mobs:
		if not can_target(s,mob):
			continue
		if s.pos.distance_squared_to(mob.p)<=radius*radius and Space.visible(s,s.pos,mob.p):
			nearby.append(mob)
	nearby.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return s.pos.distance_squared_to(a.p)<s.pos.distance_squared_to(b.p))
	if nearby.size()>limit:
		nearby.resize(limit)
	return nearby

static func _push(s: State, mob: Dictionary, distance: float) -> void:
	var p: Vector2 = mob.p
	var axis := s.pos.direction_to(p)
	if axis.is_zero_approx():
		axis = s.facing.normalized()
	var dest := Space.move_safe(s,p,axis*distance)
	if not Ward.protected_at(s,dest):
		mob.p = dest
	mob.tell = 0.0
	mob.zones.clear()
	mob.line = false
	mob.stun = maxf(mob.stun,0.45)
	FX.add(s,"bolt",p,mob.p,FX.ICE,0.24)

static func invoke(s: State) -> bool:
	var id := equipped(s)
	if id.is_empty():
		return false
	var b := s.battle
	var reason:=_blocked_reason(s,id)
	if not reason.is_empty():
		return _tip(s,reason)
	var info: Dictionary = SCHOOLS[id]
	var practice: Dictionary = s.mark.field_art.casts
	var rank := _rank(practice[id])
	var label: String = info.spell
	var end := s.pos
	match id:
		"healer":
			var restored := minf(s.max_hp-s.hp,12+6*rank+_potency(s))
			s.hp += restored
			label = "+%d HP"%ceili(restored)
		"warden":
			b.shield = 1
			for mob: Dictionary in _targets(s,1.5,3):
				mob.hp -= 6+4*rank+_potency(s)
				mob.hurt = 0.16
				FX.add(s,"spark",mob.p,mob.p,info.hue,0.24)
		"vector":
			var targets := _targets(s,3.0,3)
			if targets.is_empty():
				return _tip(s,"No foe in reach")
			for mob: Dictionary in targets:
				_push(s,mob,0.9+rank*0.4)
		"echo":
			var targets := _targets(s,5.0,1)
			if targets.is_empty():
				return _tip(s,"No foe in reach")
			var foe := targets[0]
			end = foe.p
			foe.hp -= 19+9*rank+_potency(s)
			foe.hurt = 0.16
			s.mark.field_art.tithe = int(b.kills)
	s.stamina -= info.cost
	b.recover = maxf(b.recover,0.65)
	b.imprint_cd = float(info.cooldown)
	practice[id] = mini(PRACTICE[-1],practice[id]+1)
	if rank!=_rank(practice[id]):
		s.notify("%s  ·  Rank %d" % [info.spell,rank+1])
	FX.add(s,"sorcery",s.pos,end,info.hue,0.77,id,info.radius)
	FX.text(s,s.pos,label,info.hue)
	s.sound("cast")
	return true
