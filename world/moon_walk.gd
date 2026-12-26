extends RefCounted
## Echo Basin records a call. Identifying the animal from light plates still
## requires Mira's regular survey, even if the player has walked on Lys.
const State = preload("res://core/state.gd")
const KEY := "lys_echo"
const TRAIL := "lys_traverse"
const SITES := [Vector2i(-9,-26),Vector2i(17,-44)]
const COMPASS := ["E","SE","S","SW","W","NW","N","NE"]
enum Echo { QUIET, HEARD, ANSWERED, RECORDED, RESERVE, BEACON }

static func valid(flags: Dictionary) -> bool:
	var value: Variant = flags.get(KEY,Echo.QUIET)
	var route:Variant=flags.get(TRAIL,0)
	return value is int and value>=Echo.QUIET and value<=Echo.BEACON and route is int and route>=0 and route<=2

static func stage(s: State) -> int:
	return s.flags.get(KEY,Echo.QUIET) if valid(s.flags) else Echo.QUIET

static func pending(s: State) -> bool:
	return stage(s)==Echo.RECORDED

static func bearing(delta:Vector2)->String:
	return "%s · %d m"%[COMPASS[posmod(roundi(delta.angle()*8.0/TAU),8)],roundi(delta.length())]

static func objective(s: State) -> Array:
	if s.place=="moon_walk" and valid(s.flags):
		var route:int=s.flags.get(TRAIL,0)
		if s.pos.length()>62.0 or (route==2 and s.pos.length()>11.0):
			return ["exit","Landing pad · "+bearing(Vector2(0,4)-s.pos)]
		if route==1 and not pending(s):
			return ["crown_arch","Crown of ice · "+bearing(Vector2(SITES[1])-s.pos)]
		if route==0 and (s.pos.length()>11.0 or stage(s)>=Echo.RESERVE) and not pending(s):
			return ["sunken_relay","Sunken relay · "+bearing(Vector2(SITES[0])-s.pos)]
	if pending(s):
		if s.place=="skyline": return ["research_lab","Play the call for Dr. Vale"]
		if s.place=="starport": return ["exit","Return to Haven for Skyline"]
		return ["exit","Take the recording back to the shuttle"]
	match stage(s):
		Echo.QUIET: return ["ice_fault","Listen at the echo fault"]
		Echo.HEARD: return ["lens_pole","Repeat the pulse at the survey lens"]
		Echo.ANSWERED: return ["veil_nest","Record the call at the roost"]
	return ["exit","Return to the Observatory"]

static func offer(s: State,page: String,rows: Array[Dictionary],stamp: String) -> String:
	if not valid(s.flags) or s.hp<=0 or s.mode!="room" or not s.near(page): return ""
	var phase := stage(s)
	if page=="research_lab" and s.place=="skyline":
		if phase==Echo.RECORDED:
			rows.append(s.row(stamp+"reserve","Protect the roost","Two young take flight · +45 exploration","moon"))
			rows.append(s.row(stamp+"beacon","Guide ships past the nest","Light two landing beacons · +30 gold","gold"))
			return "Mira plays the call. “There are chicks under that ice. We can close the basin to ships or mark a safe approach.”"
		if phase==Echo.RESERVE: return "“Two young flew today. Your grandmother would have stayed up to count them.”"
		if phase==Echo.BEACON: return "“The pilots see both lights from orbit. They land well clear of the roost.”"
		return ""
	if s.place!="moon_walk" or s.flags.get("sky_destination")!=1: return ""
	var trail:int=s.flags.get(TRAIL,0)
	match page:
		"sunken_relay":
			if trail==0:
				rows.append(s.row(stamp+"align","Realign the dish","Trace the missing survey party’s last transmission.","moon"))
				return "The dish points into the ice. A copper wire runs from its cracked receiver to a pair of handprints."
			return "The log repeats. “We made shelter under the arch. Look northeast for two lights in the ice.”"
		"crown_arch":
			if trail==0:return "A field recorder sleeps under the arch. The sunken relay to the southwest supplies its power."
			if trail==1:
				rows.append(s.row(stamp+"recover","Finish the survey","Recover the final log · +30 exploration","journal"))
				return "“We heard wings above us. Followed the chicks straight home.” The names on the log match the handprints by the dish."
			return "Two sets of boot prints cut back across the snow. You found their way home."
		"ice_fault":
			if phase==Echo.QUIET:
				rows.append(s.row(stamp+"listen","Listen through the ice","Hold the receiver against the seam.","moon"))
				return "A blue line runs under the frost. Something on the far side taps the soles of your boots."
			return "Two taps, then a long silence. The ice carries the sound all the way to the roost."
		"lens_pole":
			if phase==Echo.QUIET: return "The lens can send a reply. Listen at the echo fault first."
			if phase==Echo.HEARD:
				rows.append(s.row(stamp+"single","One flash","","lightning"))
				rows.append(s.row(stamp+"double","Two flashes","","lightning"))
				rows.append(s.row(stamp+"triple","Three flashes","","lightning"))
				return "Tap, tap, silence. Tap, tap, silence. How many flashes should the lens send back each time?"
			return "Frost has filmed the lens. Through it you can just see two wings folding over the roost."
		"veil_nest":
			match phase:
				Echo.QUIET: return "The shell is shut tight. A thread of blue leads to the echo fault."
				Echo.HEARD: return "Something is waiting for an answer. Try the survey lens."
				Echo.ANSWERED:
					rows.append(s.row(stamp+"record","Record the call","Bring the sound back to Dr. Vale in Skyline.","journal"))
					return "Two crescents unfold above the ice. A faint chorus answers from inside the shell."
				Echo.RECORDED: return "The call is safe. Take the shuttle back, then visit Dr. Vale in Skyline."
				Echo.RESERVE: return "Two small shapes follow their mother. Even their wingbeats come in pairs."
				Echo.BEACON: return "The landing lights lead the freighters clear of the nest. The ice hums under your feet."
	return ""

static func act(s: State,verb: String) -> String:
	# The calling panel checks the day stamp. Recheck the actual offer here
	# as well so an old lab choice cannot spend the same recording twice.
	var page: String
	match verb:
		"align": page="sunken_relay"
		"recover": page="crown_arch"
		"listen": page="ice_fault"
		"single","double","triple": page="lens_pole"
		"record": page="veil_nest"
		"reserve","beacon": page="research_lab"
		_: return ""
	var rows: Array[Dictionary] = []
	offer(s,page,rows,"")
	var allowed := false
	for row: Dictionary in rows:
		if row.id==verb: allowed=true
	if not allowed: return ""
	match verb:
		"align":
			s.flags[TRAIL]=1
			s.notify("Transmission found · Follow the signal northeast")
		"recover":
			s.flags[TRAIL]=2
			s.award("exploration",30)
			s.notify("Survey recovered · +30 exploration")
		"listen":
			s.flags[KEY]=Echo.HEARD
			s.notify("Two taps, then silence. Try the survey lens.")
		"single","triple":
			s.notify("No reply. Count the taps before the silence.")
			return ""
		"double":
			s.flags[KEY]=Echo.ANSWERED
			s.notify("The ice is opening at the roost!")
		"record":
			s.flags[KEY]=Echo.RECORDED
			s.notify("Call recorded · Take it to Dr. Vale in Skyline")
		"reserve":
			s.flags[KEY]=Echo.RESERVE
			s.award("exploration",45)
			s.notify("Lys reserve · +45 exploration")
		"beacon":
			if not s.trade({},{},30):
				s.notify("Mira kept your recording. Make room for the grant.")
				return ""
			s.flags[KEY]=Echo.BEACON
			s.notify("Landing lights installed · +30 gold")
	s.sound("quest" if verb in ["reserve","beacon","double"] else "pick")
	return "close"
