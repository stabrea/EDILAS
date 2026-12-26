extends RefCounted
## The family calendar belongs to this record. One year is four seven-day
## seasons. Family projects wait for the next visit, even after an ending.
const State = preload("res://core/state.gd")
const Voices = preload("res://community/voices.gd")
const Social = preload("res://community/social.gd")
const Evenings = preload("res://community/hearth_evenings.gd")
const Food = preload("res://journey/nutrition.gd")
const Post = preload("res://community/wren_post.gd")
const KEY := "household_v1"
const YEAR := 28
const FIRST_AGE := 23
const WREN_AGE := 8
const INVITE := {
	"lily":"I saved a corner of the garden for Wren. Shall we ask if they want to live with us?",
	"marcus":"Wren taught me a fourth knock. I'd like to hear it every morning. Shall we ask?",
	"elena":"Wren asked who looks after me. I told them about you. Shall we offer them a home?",
	"wanderer":"I know what it's like to carry your home on your back. I'd like to offer Wren a door."
}
const MORNING := {
	"lily":"I found a sunflower growing in the chimney. We might have to eat outside.",
	"marcus":"I left my boots at the gate. Tonight, somebody else can listen for wolves.",
	"elena":"A whole pot of tea, and nobody waiting for stitches. Come sit.",
	"wanderer":"I've forgotten where I put my hood. I think that's a good sign."
}
const ELDER := {
	"lily":"Remember the sunflower in the chimney? Its grandchildren have taken over the whole roof.",
	"marcus":"I walk my rounds a little slower now. All the better for stopping at your window.",
	"elena":"You read the small print and I'll thread the needles. We've done all right between us.",
	"wanderer":"I found that hood. It was under the seat cushion. All those years I was sitting on it."
}
const LATER := {
	"paradise":"A second mark appears in the flour where your hand rests.",
	"sacrifice":"The kettle whistles. For once, nobody takes it for a warning.",
	"ascension":"Somebody has left the high seat empty. You take the one by the fire."
}
const DEFAULTS := {"rev":0,"friend":"","asked":0,"joined":0,"last":0,"care":0,"memory":"","life":"","birthday":0,"seen":0,"legacy":""}

static func at_home(s: State) -> bool:
	return s.mode=="room" and s.place=="home"

static func age(s: State) -> int:
	return FIRST_AGE+floori(float(s.day-1)/YEAR)

static func partner(s: State) -> String:
	var id: Variant = s.social.get("partner","")
	if s.social.get("married",false)==true and id is String and id in Voices.ROMANCE and Voices.present(s,id):
		return id
	return ""

static func record(s: State) -> Dictionary:
	var d: Variant = s.flags.get(KEY)
	if d is not Dictionary:
		return DEFAULTS.duplicate()
	for k: String in DEFAULTS:
		if typeof(d.get(k))!=typeof(DEFAULTS[k]):
			return DEFAULTS.duplicate()
		if DEFAULTS[k] is int and (d[k]<0 or d[k]>2147483647):
			return DEFAULTS.duplicate()
	if d.memory not in ["","lamp","garden"] or d.life not in ["","cook","cartographer"] or d.legacy not in ["","album","feast"]:
		return DEFAULTS.duplicate()
	if d.friend!="" and not Voices.PEOPLE.has(d.friend):
		return DEFAULTS.duplicate()
	if maxi(maxi(d.asked,d.joined),maxi(d.last,d.seen))>s.day:
		return DEFAULTS.duplicate()
	return d

static func child_age(s: State,d: Dictionary) -> int:
	return WREN_AGE+floori(float(s.day-d.joined)/YEAR) if d.joined>0 else 0

static func best_friend(s: State,d: Dictionary) -> String:
	var id: String = d.friend
	return id if id!="" and id!=s.social.get("partner","") and Voices.present(s,id) else ""

static func _name(id: String) -> String:
	return Voices.PEOPLE[id][0]

static func _row(s: State,d: Dictionary,cmd: String,title: String,detail: String,icon: String="heart") -> Dictionary:
	return s.row("%s:%d:%d"%[cmd,s.day,d.rev],title,detail,icon)

static func _welcome(s: State,d: Dictionary,spouse: String) -> Dictionary:
	var rows: Array = []
	var body := ""
	if d.asked==0:
		body = "“%s”\nWren is eight. Thomas will ask them in private."%INVITE[spouse]
		rows.append(_row(s,d,"ask","Offer Wren a home","Come back tomorrow to hear their answer."))
	elif d.asked==s.day:
		body = "Thomas takes your letter to Wren. Give them the night to think."
	else:
		body = "“Yes. If I can bring my stone collection.” Wren opens a bag almost as big as they are.\n%s makes room by the fire."%_name(spouse)
		rows.append(_row(s,d,"welcome","Adopt Wren together","Permanent for this pilgrimage. Wren will grow up here."))
	rows.append(s.row("back","Take more time" if d.asked else "Not now"))
	return {"title":"A place for Wren","body":body,"portrait":spouse,"rows":rows}

static func _friends(s: State,d: Dictionary) -> Dictionary:
	var rows: Array = []
	for id: String in Voices.PEOPLE:
		if id!=s.social.get("partner","") and Voices.present(s,id) and s.social.bonds.get(id,0)>=300:
			rows.append(_row(s,d,"invite/"+id,_name(id),"Invite them to be your best friend."))
	rows.append(s.row("back","Not now"))
	return {"title":"A spare key","body":"A friend with three hearts can join your family table. Choose one, with or without marriage.","rows":rows}

static func _child(s: State,d: Dictionary) -> String:
	if d.care>=3 and d.memory!="" and d.life=="" and child_age(s,d)<18:
		if d.memory=="lamp":
			return "“Two flashes to say we miss you, three to say come home.” Wren teaches you the window lamp code."
		return "Wren has taught the neighbourhood children to follow the flowers. Three of them are already here for tea."
	if d.life=="cook":
		return "Wren sends the first loaf of every batch home. The crust has your thumbprint."
	if d.life=="cartographer":
		return "Wren's new map marks every house where a stranger can get supper."
	if child_age(s,d)>=18:
		return "“I've got a place in the kitchen and an offer from the surveyors. Walk with me while I think?”"
	if d.memory=="lamp":
		return "Wren lights your window lamp before dusk. “So you can find us from the ridge.”"
	if d.memory=="garden":
		return "Wren has planted a row of bright flowers where the road turns for home."
	if s.day-d.joined>=7:
		return "“How do people find us in the dark?” Wren holds out a wick and a handful of seeds."
	return "Wren puts a stone on your chair. “That one's for keeping your seat warm.”"

func panel(s: State,page: String) -> Dictionary:
	var d := record(s)
	var spouse := partner(s)
	var friend := best_friend(s,d)
	var child := child_age(s,d)
	var household := spouse!="" or friend!="" or child>0
	var home := at_home(s)
	if page=="bird":
		return Post.panel(s,d,home)
	if page=="evening":
		return Evenings.panel(s,spouse)
	if home and page=="adopt" and spouse!="" and child==0:
		return _welcome(s,d,spouse)
	if home and page=="friends" and friend=="":
		return _friends(s,d)
	var rows: Array = []
	var line := "Age %d   ·   Year %d"%[age(s),age(s)-FIRST_AGE+1]
	if spouse: line+="\nMarried to "+_name(spouse)
	if friend: line+="\nBest friend   ·   "+_name(friend)
	if child: line+="\nWren   ·   Age %d   ·   %d shared moments"%[child,d.care]
	if Post.eligible(s,d):
		rows.append(Post.entry(s,d))
	if not home:
		line+="\nVisit the farmhouse to spend time together."
	else:
		if child:
			line+="\n"+_child(s,d)
			if spouse and age(s)>=60:
				line+="\n“%s”"%ELDER[spouse]
		elif spouse:
			line+="\n“%s”"%(ELDER[spouse] if age(s)>=60 else MORNING[spouse])
		elif friend:
			line+="\n%s taps the spare key against the doorframe. “Still feels odd walking straight in.”"%_name(friend)
		else:
			line+="\nGive a trusted friend a key. A spouse can also share this home after your vows."
		if d.legacy!="":
			line+="\n"+("The album is open. Every page has a different hand." if d.legacy=="album" else "On feast nights the chairs reach the door.")
		elif s.ending in LATER:
			line+="\n"+LATER[s.ending]
		var birthday := s.day>YEAR and (s.day-1)%YEAR==0
		var child_day: bool = child>WREN_AGE and (s.day-d.joined)%YEAR==0
		if household and (birthday or child_day) and d.birthday!=s.day:
			var wish := "Celebrate both birthdays" if child_day and birthday else "Sing for Wren" if child_day else "Blow out the candles"
			rows.append(_row(s,d,"birthday",wish,"A birthday gathering   ·   +5 with your neighbours","day"))
		if child and s.day-d.joined>=7 and d.memory=="":
			rows.append(_row(s,d,"lamp","Hang a lamp together","Spend 1 wood   ·   A light in the window","lantern"))
			rows.append(_row(s,d,"garden","Sow moonflowers","Spend 1 seed   ·   A path of flowers","seed"))
		if child>=18 and d.life=="":
			rows.append(_row(s,d,"cook","Walk to the bakery","Encourage Wren to cook   ·   +3 tavern renown","stew"))
			rows.append(_row(s,d,"cartographer","Walk to the survey hall","Encourage Wren to draw maps   ·   +25 exploration XP","map"))
		if household and (age(s)>=60 or s.ending!="") and d.legacy=="":
			rows.append(_row(s,d,"album","Pass on the family album","Share your stories   ·   +10 friendship in Haven","book"))
			rows.append(_row(s,d,"feast","Hold a homecoming feast","Open your table   ·   +5 tavern renown","feast"))
		if spouse:
			rows.append(Evenings.entry(s,spouse))
		if household and d.last!=s.day:
			rows.append(_row(s,d,"sit","Share a story","Time together   ·   +5 with your household","book"))
			rows.append(_row(s,d,"meal","Cook breakfast","Spend 1 carrot   ·   +10 HP and +20 fullness","carrot"))
			if child and d.care>=3 and d.memory!="" and (s.day-d.joined)%7==0:
				var parcel := "Wren's spare wick" if d.memory=="lamp" else "Wren's seed packet"
				rows.append(_row(s,d,"gift",parcel,"Take 1 cloth for the road" if d.memory=="lamp" else "Take 1 seed for the garden","cloth" if d.memory=="lamp" else "seed"))
		if spouse and not child:
			rows.append(s.row("page:adopt","Talk about adoption" if not d.asked else "Wren's answer","A decision for all three of you.","heart"))
		if not friend:
			rows.append(s.row("page:friends","A key for a friend","Three hearts   ·   No marriage required","key"))
	rows.append(s.row("back","Return"))
	return {"title":"By the hearth","body":line,"portrait":spouse if spouse else friend,"rows":rows}

func act(s: State,id: String) -> String:
	if id.begins_with("wings:"):
		return Post.act(s,record(s),at_home(s),id,Social.reward)
	if id.begins_with("pair:"):
		return Evenings.act(s,partner(s),id)
	if not at_home(s) or id.count(":")!=2:
		return ""
	var cmd := id.get_slice(":",0)
	var page := "adopt" if cmd in ["ask","welcome"] else "friends" if cmd.begins_with("invite/") else "home"
	# The exact live row includes this day and revision. It also verifies
	# marriage, consent, friendship, milestone and location requirements.
	if not panel(s,page).rows.any(func(row: Dictionary)->bool: return row.id==id):
		return ""
	var d := record(s)
	var note := ""
	var friend := best_friend(s,d)
	var spouse := partner(s)
	var price := {"meal":"carrot","lamp":"wood","garden":"seed"}
	if cmd in price:
		var item: String = price[cmd]
		if not s.trade({item:1},{}):
			s.notify("Bring one "+item+".")
			return ""
	match cmd:
		"ask":
			d.asked=s.day
			note="Thomas will bring Wren's answer tomorrow."
		"welcome":
			d.joined=s.day
			note="Wren chooses the smoothest stone for your windowsill."
		"lamp","garden":
			d.memory=cmd
			note="Wren holds the ladder while you tie the lamp." if cmd=="lamp" else "Three pairs of hands press the earth flat."
			s.award("social",10)
		"gift":
			var present := "cloth" if d.memory=="lamp" else "seed"
			if not s.trade({},{present:1}):
				s.notify("Make room in your pack. Wren can wait.")
				return ""
			d.last=s.day
			note="Wren rolled the wick by hand." if present=="cloth" else "Wren drew a moon on the packet."
		"sit","meal":
			d.last=s.day
			if d.joined: d.care=mini(99999,d.care+1)
			if cmd=="meal":
				s.hp=minf(s.max_hp,s.hp+10)
				s.flags.fullness_v1=minf(100.0,Food.level(s)+20)
				Food.record_meal(s,"stew")
				note="You scrape the pan clean together."
			else:
				for who: String in [friend,spouse]:
					if who: Social.reward(s,who,5)
				note="Wren draws the ending on the table in crumbs." if d.joined else "Nobody notices the kettle going cold."
		"cook","cartographer":
			d.life=cmd
			if cmd=="cook": s.social.inn.rep+=3
			else: s.award("exploration",25)
			note="Wren writes a name on the apprentice roll."
		"birthday","album","feast":
			if cmd=="birthday": d.birthday=s.day
			else: d.legacy=cmd
			if cmd=="feast":
				s.social.inn.rep+=5
			else:
				for who: String in Voices.PEOPLE:
					Social.reward(s,who,5 if cmd=="birthday" else 10)
			note="They sing the last verse twice."
		_:
			if not cmd.begins_with("invite/"): return ""
			d.friend=cmd.get_slice("/",1)
			note=_name(d.friend)+" accepts the key. “I'll bring breakfast.”"
	d.rev+=1
	s.flags[KEY]=d
	s.notify(note)
	s.sound("eat" if cmd=="meal" else "quest")
	return "page:home"

func day(s: State) -> void:
	if not s.flags.has(KEY) and partner(s).is_empty():
		return
	var d := record(s)
	if d.seen==s.day or (d.rev==0 and partner(s).is_empty()):
		return
	d.seen=s.day
	Evenings.calendar(s,partner(s))
	s.flags[KEY]=d
	if s.day>YEAR and (s.day-1)%YEAR==0:
		s.notify("Your birthday   ·   %d today. Meet at the hearth."%age(s))
	if d.asked and not d.joined and s.day==d.asked+1:
		s.notify("Thomas left Wren’s letter at the farmhouse.")
	if d.joined:
		Post.dawn(s,d)
		var together: int = s.day-d.joined
		if together==7:
			s.notify("Wren has a question for you at home.")
		elif together>0 and together%YEAR==0:
			s.notify("Wren turns %d today."%child_age(s,d))
