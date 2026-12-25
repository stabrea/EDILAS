extends RefCounted
## An optional chapter after the keepsake. Leave the original pair record
## intact. A missed evening, an anniversary or a long journey costs nothing.
const State = preload("res://core/state.gd")
const KEY := "hearth_light_v1"
const LINES := {
	"marcus":{
		"title":"Off watch, again",
		"own":"Marcus turns the cedar key. “I keep listening for the gate. Help me give this lamp a different job?”",
		"shared":"Garrett’s iron key taps the glass. “Hear that? I still jump. Can we give this lamp a different job?”",
		"window":"Marcus lays a hand over his heart. “One light means you’re in. I think that’s my favourite order.”",
		"road":"You raise the lamp for the last watch. Marcus waves. Three lights bob back from the hill.",
		"inside":"He slept through the bell. “Woke up late and tried to put both feet in one boot. Best morning in years.”",
		"outside":"Garrett left a little brass bell. A twist of wool is stuffed inside. “For the captain’s day off.”",
		"reply":"Muffle the next bell together",
		"home":"Marcus sleeps through the first bell now.",
		"town":"The late watch always waves at your light."
	},
	"elena":{
		"title":"A house call",
		"own":"Mint steams in two cups. “Would you believe I’ve never seen our window lit from the outside?”",
		"shared":"Elena measures tea with Silas’s shell. “I used to watch for his light on my way home. Shall we put ours up?”",
		"window":"You take the long way round the house. Elena stops at the window. “Someone’s waiting up for me.”",
		"road":"Elena tips the lamp twice toward the harbour. A pinprick of gold answers from the water.",
		"inside":"There’s a knock. Elena has walked around the house again. “My turn to come home to tea.”",
		"outside":"Silas sends two cups with little boats painted inside. “You can’t see them till you’ve finished your tea.”",
		"reply":"Pour the first cup for Elena",
		"home":"Elena still comes round the long way for tea.",
		"town":"A boat answers every time Elena lifts the lamp."
	},
	"lily":{
		"title":"The night garden",
		"own":"A bud leans toward the lamp. “The little cheat. It’s waiting for us to go to bed. Shall we stay up?”",
		"shared":"The clinic sent back a cutting. “It’s got my grandmother’s nose for lamplight. Where shall we put it?”",
		"window":"You sit in the dark behind the lamp. One yellow flower opens against the glass. Lily forgets to take notes.",
		"road":"Lily holds the light over the path. A moth arrives wearing the same yellow dust as her cuffs.",
		"inside":"A perfect flower in the mist on the pane. Lily has drawn the two of you asleep beneath it.",
		"outside":"Elena found a yellow moth in the waiting room. Lily’s drawn a map of its whole night on the back of the note.",
		"reply":"Sketch the petals together",
		"home":"Two tiny sleepers shelter under Lily’s flower.",
		"town":"Lily counts the moths all the way to the clinic."
	},
	"wanderer":{
		"title":"The map at night",
		"own":"The Wanderer points to the carrot on your map. “Hard to see from the ridge. Could we mark home with a light?”",
		"shared":"Harold’s soup has a new name. “The Lost Road. We should give his customers a light to follow.”",
		"window":"Two shadows meet on the map. The Wanderer traces around them. “There. That’s how big home is.”",
		"road":"The lamp swings out over the lane. A traveller takes off a hat and bows. The Wanderer bows lower.",
		"inside":"A map lies on your pillow. The whole valley fits in a corner. Your house takes up the rest.",
		"outside":"Harold sends a folded menu. A stranger’s drawn a crooked path from the inn to your lamp.",
		"reply":"Ink in the kitchen door",
		"home":"On every map, home takes up half the page.",
		"town":"Strangers tip their hats at the bend in the road."
	}
}

static func read(s:State,r:Dictionary)->Dictionary:
	var d:Variant=s.flags.get(KEY)
	if d is not Dictionary or r.kept=="" or d.get("partner")!=r.partner or d.get("first")!=r.first or d.get("kept")!=r.kept:
		return {}
	if d.get("path") not in ["window","road"] or d.get("night") is not int or d.get("reply") is not int:
		return {}
	if d.night<r.first+2 or d.night>s.day or (d.reply!=0 and (d.reply<=d.night or d.reply>s.day)):
		return {}
	return d

static func stage(s:State,r:Dictionary)->String:
	if r.kept=="" or s.day<r.first+2:
		return ""
	var d:=read(s,r)
	if d.is_empty():
		# An unreadable entry must never become another reward.
		return "invite" if s.minute>=1080 and not s.flags.has(KEY) else ""
	if d.night==s.day:return d.path
	if d.reply==0:return "answer"
	return "remember"

static func memory(s:State,r:Dictionary)->String:
	var d:=read(s,r)
	if d.is_empty() or not d.reply:return ""
	return LINES[r.partner]["home" if d.path=="window" else "town"]
