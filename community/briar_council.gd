extends RefCounted
## The living crown delegates one market grant at a time. A keeper serves
## seven days from the vote. Talk to both petitioners before each renewal.
const State=preload("res://core/state.gd")
const DURATION:=7
const MOMENT:=&"briar_ceremony"
const KEY:="briar_vote"
const VALID:=["healing","harvest"]
const VERBS:=["hear_jun","hear_fox","healing","harvest","collect"]

static func record(s:State)->Dictionary:
	var empty:={"day":0,"keeper":"","heard":0,"last":0}
	var raw:Variant=s.flags.get(KEY)
	if raw is not Dictionary or raw.size()!=empty.size():return empty
	for k:String in empty:
		if typeof(raw.get(k))!=typeof(empty[k]):return empty
	if raw.day<0 or raw.day>s.day or raw.last<0 or raw.last>s.day or raw.heard<0 or raw.heard>3:return empty
	if raw.day==0:
		if raw.keeper!="" or raw.last!=0:return empty
	elif raw.keeper not in VALID or (raw.last>0 and (raw.last<raw.day or raw.last>=raw.day+DURATION)):
		return empty
	return raw.duplicate()

static func keeper(s:State)->String:
	var d:=record(s)
	return d.keeper if s.day<d.day+DURATION else ""

static func offer(s:State,page:String,rows:Array[Dictionary],prefix:String,body:String)->String:
	var d:=record(s)
	var term:=keeper(s)
	if term!="":
		var chosen:="Jun" if term=="healing" else "Foxglove"
		if page=="beast_queen":
			return "Ora · “%s holds the sunseed until day %d. Go and see what we bought with it.”"%[chosen,d.day+DURATION-1]
		var elected:=page==("beast_healer" if term=="healing" else "orchard_stall")
		if not elected:
			return "Jun · “Foxglove sent me her first basket. That bird’s eating better than I am.”" if page=="beast_healer" else "Foxglove · “Jun fixed my wrist this morning. Now I can climb the south wall again.”"
		if d.last!=s.day:
			var item:="poultice" if term=="healing" else "apple"
			rows.push_front(s.row(prefix+"collect","Take today’s poultice" if term=="healing" else "Take two orchard apples","Free from the market fund",item))
		return "Jun · “No one trades away supper to get a bandage now.”" if term=="healing" else "Foxglove · “The gate stays open. Let the little ones pick the low branches.”"
	if page=="beast_queen":
		if d.heard==3:
			rows.append(s.row(prefix+"healing","Give the sunseed to Jun","Seven days · One free poultice a day","poultice"))
			rows.append(s.row(prefix+"harvest","Give the sunseed to Foxglove","Seven days · Two free apples a day","apple"))
			return "Ora · “One seed, two doors. You heard them both. Cast the deciding vote.”"
		var who:="Jun and Foxglove" if d.heard==0 else ("Foxglove" if d.heard==1 else "Jun")
		return "Ora · “Our council is split. Hear %s at the stalls, then come back.”"%who
	if page=="beast_healer":
		if d.heard&1:return "Jun · “One free dressing a day. Tell Ora what that would mean.”"
		rows.append(s.row(prefix+"hear_jun","Hear Jun’s petition","Open the infirmary to every family","heart"))
	elif page=="orchard_stall":
		if d.heard&2:return "Foxglove · “Keep the gates open. Tell Ora about my brother.”"
		rows.append(s.row(prefix+"hear_fox","Hear Foxglove’s petition","Open the queen’s orchard","apple"))
	return body

static func act(s:State,verb:String)->String:
	# The station, day, reach and current offer are checked by Crossings.
	var d:=record(s)
	if verb=="collect":
		var term:=keeper(s)
		if term.is_empty() or d.last==s.day:return ""
		var healing:=term=="healing"
		if not s.trade({},{"poultice":1} if healing else {"apple":2}):
			s.notify("Make room in the pack. Your share will wait.")
			return ""
		d.last=s.day
		s.notify("Jun’s poultice" if healing else "Foxglove’s apples ×2")
		s.sound("loot")
	elif keeper(s)!="":
		return ""
	elif verb in ["hear_jun","hear_fox"]:
		var jun:=verb=="hear_jun"
		var bit:=1 if jun else 2
		if d.heard&bit:return ""
		d.heard|=bit
		s.notify("Jun · “I stitched her wing for free. Why must a child pay?”" if jun else "Foxglove · “My brother was fined for picking our own fruit.”")
		s.sound("quest")
	elif d.heard==3 and verb in VALID:
		d={"day":s.day,"keeper":verb,"heard":0,"last":0}
		s.set_meta(MOMENT,s.elapsed)
		s.notify("Ora · “Seven dawns at Jun’s infirmary.”" if verb=="healing" else "Ora · “The orchard gates will stay open for seven days.”")
		s.sound("victory")
	else:return ""
	s.flags[KEY]=d
	return "close"

static func flight(s:State,reduced:bool)->float:
	if not s.has_meta(MOMENT):return 1.0
	var t:float=(s.elapsed-float(s.get_meta(MOMENT)))/2.3
	if reduced or t<0 or t>=1 or s.place!="beast_market":
		s.remove_meta(MOMENT)
		return 1.0
	return smoothstep(0.1,0.9,t)
