extends RefCounted
## A shop, the people it feeds and a memory that can travel between them.
## The clock reconstructs the walk. Only conversations and choices are saved.
const State = preload("res://core/state.gd")
const AVEN := 5
const OUT := 485
const ARRIVE := 520
const LEAVE := 540
const BACK := 575
const FORGE_WALK := [
	Vector2i(-10,-17), Vector2i(-10,-15), Vector2i(-8,-15), Vector2i(-8,-3),
	Vector2i(-4,-3), Vector2i(-4,-4), Vector2i(-2,-4), Vector2i(-2,0), Vector2i(6,0)
]
# Trade, keepsake, first confidence, a friend's account on a later visit.
const STORIES := {
	"vendor_0":["Seed keeper","tin of beans","I sleep above the seed bins. Mina wakes me with a stone against the glass.","Mina found one of Mum’s beans growing in a crack in the old steps. We’ve left it there."],
	"vendor_1":["Dyer","blue cuff","I sleep over the dye vats. Seth gets the window when he works here. He can still tell blue from black.","Seth sewed a red thread into the cuffs I spoil. Now I know which shirts are mine."],
	"vendor_2":["Watch captain","brass whistle","Ruth carved a notch in my whistle. Two short notes mean the gate. Three mean breakfast.","I sleep behind the watch desk now. Ruth leaves a bowl by the door so I don’t miss the bell."],
	"vendor_3":["Mill cook","dented spoon","Cal taps this spoon on the sill when the east lift stops. Then I know my brother’s off the rope.","Cal built me a shelf above the stove. All the cracked bowls go there. They make fine little pots."],
	"vendor_4":["Net maker","bone shuttle","My room’s above the fishery. Silas swears he can hear me knot a net through the floor.","Silas asked me to leave a gap in the new net. Let the little ones have another summer."],
	"vendor_5":["Lamplighter","split lantern","Mina’s mum used to leave a light on for the late shift. I’d like to get it burning again.","Garrett taught me to tap the brass. A good seam rings. A bad one gives you a little cough."],
	"vendor_6":["Herbalist","green bottle","Seth brings the stems I need. I keep the drying racks in my bedroom so the mice have company.","Seth can smell a fever leaf from the far end of Foundry Row. Says it reminds him of Sunday wash."],
	"vendor_7":["Lift keeper","pay tin","Nessa keeps a place for me. I take the last cage up so no one has to ride alone.","Jori cut two names in the lid. I rub the letters with my thumb when the lift judders."],
	"vendor_8":["Bird keeper","reed pipe","My room’s under the eaves. Ruth’s whistle gets all my birds up before dawn.","Ruth learnt the call of a nesting hen. I watched a whole patrol follow her home."],
	"vendor_9":["Stonecutter","chalk reel","Cal and I measure the worn steps before supper. My bed’s behind the saw. His is up the hill.","Cal says I mark the stone like a tailor. I’ve seen him hem a sleeve with a fishhook."],
	"neighbor_0":["Seed sorter","wick box","I keep the spare wicks in Mum’s old button box. Aven brings me the ends of the rolls.","Nelda and I count the beans twice. Once for the field and once for the children."],
	"neighbor_1":["Dyer’s hand","sewing tin","Bram still keeps my chair by the window at the yard. I moved up to Lantern Walk last spring.","I dry the leaves for Sorrel. She gives me the stems for my green thread."],
	"neighbor_2":["Gate watch","small ladle","The smallest ladle fits in my coat. I can feed Ivo without leaving my post.","Ona taught me a bird call. It gets the late watch out of bed quicker than a bell."],
	"neighbor_3":["Step mason","folding rule","Nessa shares her supper if I fix a step or two. The cottage stairs come last.","Jori cut the marks in my folding rule. Every seventh mark’s a little fish."]
}
const THANKS := [
	["I put the ore by Aven’s vice. We’ll have the steps bright again.","Nelda saved me a jar. Your seeds are in it, high above the mice."],
	["Sorrel’s leaves are up in the loft. You can smell them from the street.","Bram’s testing your cloth. He says the colour’s holding."],
	["Ona’s egg went into the watch breakfast. We shared it four ways.","I made sure the relief got your stew before it went cold."],
	["Jori helped me set your stone. No more catching my heel.","Your fish fed three of us. Nessa kept the bones for stock."]
]

static func wet(s: State) -> bool:
	return s != null and s.weather in ["rain","storm","drizzle"]

static func forge_day(s: State) -> bool:
	if s == null or not s.flags.get("southbank",false) or not s.flags.get("northgate_life",false) or wet(s):
		return false
	# Respect old construction on the few previously buildable cells.
	for p: Vector2i in [Vector2i(-5,-3),Vector2i(-4,-3),Vector2i(-1,0),Vector2i(2,0),Vector2i(3,0)]:
		if s.blocks.has(p) and s.blocks[p] != ["floor"]:return false
	return true

static func walking(s: State) -> bool:
	return s.minute > OUT and s.minute < BACK and forge_day(s)

static func forge_point(minute: int) -> Vector2i:
	var remaining := clampi(mini(minute-OUT,BACK-minute),0,ARRIVE-OUT)
	var here: Vector2i = FORGE_WALK[0]
	for i in range(1,FORGE_WALK.size()):
		var d: Vector2i = FORGE_WALK[i]-here
		var length := absi(d.x)+absi(d.y)
		if remaining <= length:return here+d.sign()*remaining
		remaining -= length
		here = FORGE_WALK[i]
	return here

static func at_forge(s: State) -> bool:
	return s.minute >= ARRIVE and s.minute <= LEAVE and walking(s) and s.near("garrett") and s.near("vendor_5") \
		and not preload("res://community/voices.gd").resting(s,"garrett")

static func smith_line(s: State, fallback: String) -> String:
	if not at_forge(s):return fallback
	if s.flags.has("lamp_fitted") and s.flags.lamp_fitted != s.day:
		return "After you helped with Mina’s lamp, half the street came asking for a hinge like hers."
	if s.flags.get("lamp_fitted",0) == s.day:
		return "Hear that little ring? Good seam. Aven’s got a steady hand, and so have you."
	return "Keep a thumb on that lid for Aven. I’ve only got two hands."

static func greeted(s: State, id: String) -> bool:
	return s.social.talk.get(id,0) == s.day

static func bond(s: State, id: String, amount: int) -> void:
	var old := int(s.social.bonds.get(id,0))
	s.social.bonds[id] = mini(1000,old+amount)
	if old < 100 and old+amount >= 100:s.sound("quest")

static func greet(s: State, id: String) -> void:
	s.social.talk[id] = s.day
	bond(s,id,20)
	s.award("social",5)
	s.sound("talk")

static func story(s: State, id: String) -> String:
	var details: Array = STORIES[id]
	var points := int(s.social.bonds.get(id,0))
	var line: String = details[3] if points >= 40 and s.day%2 == 0 else details[2]
	var item: String = details[1]
	if id=="vendor_5" and s.flags.has("lamp_fitted"):
		item="brass hinge"
		line=details[3]
	return "%s   ·   %s   ·   %d points\n%s" % [details[0],item,points,line]

static func lamp_visit(s: State) -> String:
	if s.flags.get("lamp_fitted",0)==s.day:
		return "That seam rings true. Mina gets her light at five."
	if s.flags.has("lamp_fitted"):
		return "The watch wants a hinge like Mina’s. I kept the pattern."
	if preload("res://community/voices.gd").resting(s,"garrett"):
		return "Garrett’s resting. I’ll keep the lamp until he’s back on his feet."
	if s.minute < ARRIVE:
		return "Walk with me. Garrett’s fixing Mina’s lamp at 08:40. I could use another pair of hands."
	if s.minute <= LEAVE:
		if not s.near("garrett"):return "Come round to Garrett’s side of the fire. We need him here for the seam."
		return "The hinge keeps slipping. Hold the lid for me while Garrett closes the seam?"
	return "The hinge didn’t hold. I’ll bring it back on a dry morning."

static func lamp_home(s: State) -> bool:
	var day := int(s.flags.get("lamp_fitted",0))
	if day <= 0:return false
	if s.day != day:return s.day > day
	var early: bool = s.flags.get("errand_0",0)==s.day and int(s.flags.get("return_0",1440))<1020
	return s.minute >= (1020 if early else 1032)

static func mina_line(s: State) -> String:
	var day := int(s.flags.get("lamp_fitted",0))
	if day <= 0:return ""
	if day == s.day:
		if s.flags.get("errand_0",0)==s.day and int(s.flags.get("return_0",1440))<1020:
			if s.minute < 1020:return "Aven’s dropping the lamp off at five. I can go straight home."
			return "Aven came by with Mum’s lamp. We lit it on the step."
		if s.minute < 1020:return "Aven’s got Mum’s lamp working! I’ll take it up the hill at five."
		if s.minute < 1032:return "Mind the flame. I’m taking it home."
		return "I’ve put Mum’s lamp back by the front step. You can see the whole way up."
	if day == s.day-1:return "Last night I saw the late shift coming up the steps. Every face."
	return ""
