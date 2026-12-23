extends RefCounted
## Entirely local to one record. Both screens read the same simulation.
const State = preload("res://core/state.gd")
const Social = preload("res://community/social.gd")
const Voices = preload("res://community/voices.gd")
const Pressure = preload("res://journey/pressure.gd")
const Fish = preload("res://journey/fishing.gd")
const KEY := "haven_relay"
const PAY := 18
const JOBS := {
	"river":["River census","Land a fish after signing up.","fish"],
	"supper":["Supper count","Serve a new guest at the Tankard.","stew"],
	"voices":["Haven roll call","Talk to someone new today.","journal"]
}
const WEATHER := {
	"rain":"Silas  ·  Rain on the pond. Try a deep cast for lantern koi.",
	"storm":"Lily  ·  The storm is watering our open plots.",
	"fog":"Thomas  ·  Follow the lamps back to the square.",
	"snow":"Martha  ·  A pot of stew is worth the walk home.",
	"clear":"Lily  ·  Clear skies. Water the garden before bed."
}
# The reply changes the later meeting and the actual reward. Keep the
# payment on the visit so sending a message cannot create distant items.
const LETTERS := {
	"thomas":["The lamp list","We have one spare lamp. Where would you hang it?","Haven’s hall",
		["By the garden","The children can find the seed boxes now.","seed",2],
		["On the clinic steps","Elena came back with both hands free.","herb",1]],
	"silas":["An empty hook","I saw your catch in the book. What shall we tell the children?","Haven’s pond",
		["How the big one got away","I drew a map of all the places she beat me.","berry",3],
		["Where the reeds grow","They planted a windbreak for the little ones.","seed",2]],
	"harold":["One more place","Someone stayed for the last song. Should I keep a chair by the stove?","The Rusty Tankard",
		["Keep the seat warm","The next guest brought a basket. Take one.","carrot",1],
		["Give the fiddler a stool","He traded us a verse for his supper.","trail_mix",1]],
	"rosalind":["A new plate","Mira sent your first classification. Where shall I file it?","Haven’s north path",
		["With the field letters","Your grandmother left a leaf between the pages.","herb",2],
		["Beside the lens","At dusk the glass paints the stars on the ceiling.","crystal",1]]
}

static func _new() -> Dictionary:
	return {"rev":0,"day":0,"job":"","base":0,"paid":false,"letters":{}}

static func valid(flags: Dictionary) -> bool:
	if not flags.has(KEY): return true
	var b: Variant=flags[KEY]
	if b is not Dictionary or b.size()!=6 or b.get("letters") is not Dictionary: return false
	for key: String in ["day","base","rev"]:
		if b.get(key) is not int or b[key]<0 or b[key]>2147483647: return false
	if b.get("paid") is not bool or b.get("job") is not String: return false
	if b.job=="":
		if b.paid or b.base!=0 or b.day!=0: return false
	elif not JOBS.has(b.job) or b.day==0: return false
	for person: Variant in b.letters:
		var note: Variant=b.letters[person]
		if person is not String or not LETTERS.has(person) or note is not Array or note.size()!=3: return false
		if note[0] is not int or note[0] not in [0,1] or note[1] is not int or note[1]<1 or note[1]>2147483647 or note[2] is not bool: return false
	return true

static func _desk(s: State) -> bool:
	return s.mode=="room" and s.place=="skyline" and s.near("research_lab")

static func _measure(s: State,job: String) -> int:
	var count:=0
	match job:
		"river":
			var book: Variant=s.flags.get("eco",{}).get("log",{})
			if book is Dictionary:
				for id: String in Fish.FISH:
					var v: Variant=book.get(id)
					if v is Dictionary and v.get("caught") is int: count+=clampi(v.caught,0,10000000)
		"supper":
			var inn: Variant=s.social.get("inn",{})
			if inn is Dictionary and inn.get("total") is int: count=clampi(inn.total,0,2147483647)
		"voices":
			for person: String in Voices.PEOPLE:
				if s.social.get("talk",{}).get(person,0)==s.day: count+=1
	return count

static func _new_voice(s: State) -> bool:
	for person: String in Voices.PEOPLE:
		if Voices.present(s,person) and s.social.get("talk",{}).get(person,0)!=s.day: return true
	return false

static func _available(s: State,person: String) -> bool:
	match person:
		"thomas": return true
		"silas": return _measure(s,"river")>0
		"harold": return _measure(s,"supper")>0
		"rosalind":
			var lab: Variant=s.flags.get("field_studies")
			return lab is Dictionary and lab.get("classified") is Dictionary and not lab.classified.is_empty()
	return false

static func _near(s: State,person: String) -> bool:
	if person=="harold":
		return s.mode=="room" and s.place=="tavern" and s.near(person)
	return s.mode=="field" and s.region==0 and s.near(person)

static func _signature(s: State,b: Dictionary) -> String:
	return "relay:%d:%d:"%[s.day,b.rev]

static func _heading(s: State) -> String:
	var sky := Pressure.forecast(s.seed_value,s.day+1)
	return "Offline simulation  ·  Day %d  ·  %s now, %s tomorrow"%[s.day,s.weather,sky]

static func _dispatch(s: State) -> String:
	# Keep one timely bulletin above the inbox, without adding a daily log.
	if s.flags.get("skywatch_day",0)==s.day:
		return "Mira  ·  Signal received. The observatory crew made it back."
	var inn: Variant=s.social.get("inn")
	if inn is Dictionary:
		if s.minute>=1080 and inn.get("dirty") is int and inn.dirty>0:
			return "Harold  ·  The last song is over. There are dishes on the counter."
		var last: Variant=inn.get("last")
		if s.minute<540 and last is Dictionary and last.get("covers") is int and last.covers>0:
			return "Harold  ·  We fed %d yesterday. There’s room again today."%last.covers
	return str(WEATHER.get(s.weather,s.weather.capitalize()))

func _jobs(s: State,b: Dictionary,desk: bool,rows: Array[Dictionary]) -> String:
	var stamp:=_signature(s,b)
	if b.day!=s.day:
		for job: String in JOBS:
			if job=="voices" and not _new_voice(s): continue
			var info: Array=JOBS[job]
			rows.append(s.row(stamp+"take:"+job,info[0],info[1],info[2]))
		return "Mira  ·  Pick one field task today. File it at the Skyline computer for %dg before midnight."%PAY
	var job: String=b.job
	var info: Array=JOBS[job]
	if b.paid: return "%s filed  ·  %dg paid. New tasks tomorrow."%[info[0],PAY]
	var current:=_measure(s,job)
	if current<=b.base: return info[0]+"  ·  "+info[1]
	if desk:
		rows.append(s.row(stamp+"file:"+job,"File "+info[0],"Verified  ·  %d → %d  ·  +%dg"%[b.base,current,PAY],"gold"))
		return "Mira  ·  The record matches. File before midnight."
	return "Verified  ·  Visit Mira’s computer in Skyline before midnight for %dg."%PAY

func _message(s: State,b: Dictionary,person: String) -> Dictionary:
	var rows: Array[Dictionary]=[]
	var line: Array=LETTERS[person]
	var body: String=line[1]
	var stamp:=_signature(s,b)
	if not b.letters.has(person):
		if person=="thomas" and s.story.get("ember",false):
			body="I saw the farmhouse shine again. I’ve one lamp left. Where would you put it?"
		if person=="harold" and s.social.inn.get("dirty") is int and s.social.inn.dirty>0:
			body="Supper’s over. I’m up to my elbows in bowls. Who gets the chair by the stove?"
		for i in 2:
			var reply: Array=line[3+i]
			rows.append(s.row(stamp+"reply:"+person+":"+str(i),reply[0],"Next visit  ·  %d %s"%[reply[3],str(reply[2]).replace("_"," ")],reply[2]))
	else:
		var note: Array=b.letters[person]
		var reply: Array=line[3+note[0]]
		body="You  ·  "+str(reply[0])+"\n"
		if note[2]:
			body+=reply[1]
		elif _near(s,person):
			body+=reply[1]
			rows.append(s.row(stamp+"visit:"+person,"Meet "+Voices.PEOPLE[person][0],"Receive %d %s"%[reply[3],str(reply[2]).replace("_"," ")],reply[2]))
		else:
			body+="Day %d  ·  Find me at %s and reopen this letter."%[note[1],line[2]]
	rows.append(s.row("back","Back to the relay","","return"))
	return {"title":Voices.PEOPLE[person][0],"body":body,"rows":rows,"portrait":person}

func panel(s: State,page: String) -> Dictionary:
	var back:=s.row("back","Back","","return")
	if not valid(s.flags): return {"title":"Haven relay","body":"Offline  ·  This ledger is unreadable.","rows":[back]}
	var b: Dictionary=s.flags.get(KEY,_new())
	if page.begins_with("letter:"):
		var person:=page.trim_prefix("letter:")
		if LETTERS.has(person) and (_available(s,person) or b.letters.has(person)): return _message(s,b,person)
	var desk:=page=="desk" and _desk(s)
	var rows: Array[Dictionary]=[]
	var body:=_heading(s)+"\n"+_dispatch(s)
	body+="\n"+_jobs(s,b,desk,rows)
	if desk: rows.append(s.row("go:science:lab","Open research lab","Review samples with Mira.","tonic"))
	for person: String in LETTERS:
		if not b.letters.has(person) and not _available(s,person): continue
		var tag: String=LETTERS[person][0]
		if person=="silas": tag="Fish landed  ·  %d"%_measure(s,"river")
		if person=="harold": tag="Guests served  ·  %d"%_measure(s,"supper")
		if person=="thomas" and s.story.get("ember",false): tag="Light from the farmhouse"
		if b.letters.has(person):
			var note: Array=b.letters[person]
			tag="Met  ·  "+tag if note[2] else "Visit  ·  "+str(LETTERS[person][2])
		rows.append(s.row("page:letter:"+person,Voices.PEOPLE[person][0],tag,"journal"))
	rows.append(back)
	return {"title":"Skyline computer" if desk else "Haven relay","body":body,"rows":rows}

func act(s: State,id: String) -> String:
	if s.hp<=0 or s.day<1 or s.day>2147483647 or not valid(s.flags): return ""
	var b: Dictionary=s.flags.get(KEY,_new())
	if not id.begins_with(_signature(s,b)) or b.rev>=2147483647 or b.day>s.day: return ""
	var op:=id.split(":")
	if op.size()<5 or op.size()!=(6 if op[3]=="reply" else 5): return ""
	var key:=op[4]
	var result:=""
	match op[3]:
		"take":
			if not JOBS.has(key) or b.day==s.day: return ""
			var baseline:=_measure(s,key)
			if key=="voices" and not _new_voice(s): return ""
			b.day=s.day
			b.job=key
			b.base=baseline
			b.paid=false
			s.notify("Mira  ·  "+str(JOBS[key][1]))
		"file":
			if not _desk(s) or b.day!=s.day or b.paid or key!=b.job or _measure(s,key)<=b.base: return ""
			if not s.trade({},{},PAY): return ""
			b.paid=true
			s.award("exploration",8)
			s.notify("Mira  ·  Report filed. +%dg"%PAY)
		"reply":
			if not _available(s,key) or b.letters.has(key) or op[5] not in ["0","1"]: return ""
			b.letters[key]=[int(op[5]),s.day,false]
			Social.reward(s,key,5)
			s.notify("Meet "+str(Voices.PEOPLE[key][0])+"  ·  "+str(LETTERS[key][2]))
			result="page:letter:"+key
		"visit":
			if not b.letters.has(key) or b.letters[key][2] or not _near(s,key): return ""
			var item: Array=LETTERS[key][3+b.letters[key][0]]
			if not s.trade({},{item[2]:item[3]}):
				s.notify("Make room in your pack. Your parcel will wait.")
				return ""
			b.letters[key][2]=true
			Social.reward(s,key,8)
			s.notify("Parcel collected at "+str(LETTERS[key][2]))
			result="page:letter:"+key
		_: return ""
	b.rev+=1
	s.flags[KEY]=b
	s.sound("pick")
	return result
