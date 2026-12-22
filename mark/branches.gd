extends RefCounted
## Choose one of two keystones on each developed constellation. A change of
## heart is possible at a hearth. Once-per-day receipts survive respecs.
const State = preload("res://core/state.gd")
const PRICE := 6
const SWITCH := 10
const CHOICES := {
	"hearth":["supper","watch"],
	"renewal":["nettle","graft"],
	"forge":["training","smelt"],
	"current":["tidepool","shoal"],
	"memory":["apprentice","legacy"],
	"edge":["abyss","crossing"],
	"light":["pilgrim","mirror"]
}
const STARS := {
	"supper":["Welcome table","Cook, then help someone that day. Clear exposure and earn 5 Mark coins once per day.","stew"],
	"watch":["Take my watch","Below half health, a companion gives +20% guard and restores 10 stamina per victory.","heart"],
	"nettle":["Nettle balm","Forage to ease exposure by 8 and recover 5 stamina.","herb"],
	"graft":["Hedge graft","Every pair of garden actions grows an extra herb. Claim it here if your bag fills.","garden"],
	"training":["Practice steel","Craft gear or supplies to double mastery on your next three combat victories. Refreshes to three.","anvil"],
	"smelt":["Living furnace","Every third outcrop produces an iron ingot. Claim it here if your bag fills.","iron"],
	"tidepool":["Still waters","A successful catch cuts 30 seconds from the active Imprint timer.","fish"],
	"shoal":["Shallows","Below one third stamina, gain 25% speed and 8 stamina recovery per second.","lightning"],
	"apprentice":["Borrowed hand","When you win with a different weapon than last time, gain 15 extra mastery if it is still below 10.","sword"],
	"legacy":["Tell our story","Finish all three daily vows for 2 additional Board points.","journal"],
	"abyss":["Look into the breach","With exposure at 40 or higher, gain 25% power and earn 1 Mark coin per victory.","phase"],
	"crossing":["The quiet road","A discovery or exploration reward clears exposure and restores your stamina.","map"],
	"pilgrim":["Touch of the Gardener","Finishing a vow restores 20% health and 20% stamina. Blood prevents the healing.","seed"],
	"mirror":["Second sun","Double the contents of each weekly offering, at the same price.","day"]
}

static func active(s: State, path: String, choice: String) -> bool:
	return s.mark.get("branches",{}).get(path,"")==choice

static func _reward(s: State, id: String) -> void:
	if not s.trade({},{id:1}):
		var held: Dictionary = s.mark.get_or_add("held",{})
		held[id]=int(held.get(id,0))+1
		s.notify("One "+id+" held on the Resolve Board.")
	else:
		s.notify("Constellation gift   ·   +1 "+id)

static func claim(s: State, id: String) -> void:
	var held: Dictionary = s.mark.get("held",{})
	if id not in ["iron","herb"] or int(held.get(id,0))<=0:
		return
	if not s.trade({},{id:1}):
		s.notify("Keep a space free for "+id+".")
		return
	held[id]-=1
	if held[id]==0:
		held.erase(id)
	s.notify("Collected one "+id+".")

static func choose(s: State, path: String, target: String, resting: bool) -> bool:
	if path not in CHOICES or target not in CHOICES[path] or s.level<21 or s.mark.board.get(path,0)!=2:
		return false
	var branches: Dictionary=s.mark.get("branches",{})
	var old: String=branches.get(path,"")
	if old==target:
		return false
	if old.is_empty():
		if s.mark.resolve<PRICE:
			s.notify("Need %d more Board points." % (PRICE-s.mark.resolve))
			return false
		s.mark.resolve-=PRICE
	else:
		if not resting:
			s.notify("Return to a hearth to change a keystone.")
			return false
		if s.mark.coins<SWITCH:
			s.notify("Changing a keystone costs %d Mark coins." % SWITCH)
			return false
		s.mark.coins-=SWITCH
	branches[path]=target
	s.mark.branches=branches
	if path=="forge":
		s.mark.training_left=0
	s.notify("Keystone   ·   "+STARS[target][0])
	s.sound("mark")
	return true

static func refund(s: State) -> void:
	var branches: Dictionary=s.mark.get("branches",{})
	s.mark.resolve+=PRICE*branches.size()
	branches.clear()
	s.mark.training_left=0

static func on_vow(s: State, all_done: bool) -> void:
	if all_done and active(s,"memory","legacy"):
		s.mark.resolve+=2
		s.notify("Tell our story   ·   +2 Board points")
	if active(s,"light","pilgrim"):
		if s.hp>0 and not s.mark.pacts.has("blood"):
			s.hp=minf(s.max_hp,s.hp+s.max_hp*0.2)
		s.stamina=minf(s.max_stamina,s.stamina+s.max_stamina*0.2)

static func practice(s: State) -> int:
	var extra:=0
	if active(s,"forge","training") and s.mark.get("training_left",0)>0:
		s.mark.training_left-=1
		extra+=10
	if active(s,"memory","apprentice"):
		var previous: String=s.mark.get("last_weapon","")
		if previous!="" and previous!=s.weapon and int(s.mark.mastery.get(s.weapon,1))<10:
			extra+=15
		s.mark.last_weapon=s.weapon
	return extra

static func reward(s: State, skill: String) -> void:
	if s.mark.get("branches",{}).is_empty():
		return
	match skill:
		"cooking":
			if active(s,"hearth","supper"):
				s.mark.supper=s.day
		"social":
			if active(s,"hearth","supper") and s.mark.get("supper",0)==s.day and s.mark.get("guest_day",0)!=s.day:
				s.mark.guest_day=s.day
				s.mark.coins+=5
				s.exposure=0.0
				s.notify("Welcome table   ·   +5 Mark coins")
		"combat":
			if active(s,"hearth","watch") and s.hp<s.max_hp*0.5 and s.companion!="":
				s.stamina=minf(s.max_stamina,s.stamina+10.0)
			if active(s,"edge","abyss") and s.exposure>=40.0:
				s.mark.coins+=1
		"foraging":
			if active(s,"renewal","nettle"):
				s.exposure=maxf(0.0,s.exposure-8.0)
				s.stamina=minf(s.max_stamina,s.stamina+5.0)
		"farming":
			if active(s,"renewal","graft"):
				s.mark.garden_actions=(int(s.mark.get("garden_actions",0))+1)%2
				if s.mark.garden_actions==0:
					_reward(s,"herb")
		"crafting":
			if active(s,"forge","training"):
				s.mark.training_left=3
		"mining":
			if active(s,"forge","smelt"):
				s.mark.outcrops=(int(s.mark.get("outcrops",0))+1)%3
				if s.mark.outcrops==0:
					_reward(s,"iron")
		"fishing":
			if active(s,"current","tidepool"):
				s.battle.imprint_cd=maxf(0.0,float(s.battle.get("imprint_cd",0.0))-30.0)
		"exploration":
			if active(s,"edge","crossing"):
				s.exposure=0.0
				s.stamina=s.max_stamina

static func bonus(s: State, key: String) -> float:
	match key:
		"power":
			if s.exposure>=40.0 and active(s,"edge","abyss"):
				return 0.25
		"guard":
			if s.hp<s.max_hp*0.5 and s.companion!="" and active(s,"hearth","watch"):
				return 0.20
		"speed","stamina":
			if s.stamina<s.max_stamina/3.0 and active(s,"current","shoal"):
				return 0.25 if key=="speed" else 8.0
	return 0.0
