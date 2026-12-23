extends RefCounted
## A regular's favourite supper can be remembered at another doorstep.
## One bounded entry per guest, independent of the till and guestbook rewards.
const State = preload("res://core/state.gd")
const KEY := "table_talk"
# Guest, linked resident, first reaction, greeting, one-heart recollection,
# and the two possible return orders after answering the guestbook.
const STORIES := {
	"nell":[
		"martha",
		"Martha taught me to hold a carrot by the top. One hand for the stew, one for the ladder.",
		"Nell told me about the stew. Ask her what happened the first time she carried a bowl up that ladder.",
		"I was on that ladder when Nell tipped her first bowl. Your gran caught the carrots in her apron. We had seconds.",
		"Dad wants his stew up on the hill. Says the new wick needs watching.",
		"Dad sits under his lamp now. You can spot him by the moths."
	],
	"cor":[
		"rosalind",
		"Rosalind asked for a handful of this mix. She picks out all the red berries.",
		"Cor brought me your trail mix. The courier maps needed red ink. The rest went rather well with tea.",
		"I draw a red dot wherever Cor stops for supper. On bad nights I join them up until he's home.",
		"The families gave me three suppers. Just a handful for the road, please.",
		"Two new riders took the trail from your map. Have you any mix left?"
	],
	"mira":[
		"silas",
		"See the little scales on this crust? Silas used to press them in with a thimble.",
		"Mira noticed the pie crust. I wore that thimble to mend nets. Never could find it on baking day.",
		"Mira thought I lost that thimble. Truth is, I left it in the flour so she'd come round and bake with me.",
		"We've got fry behind glass. The children want a pie with a window in it.",
		"The bay's thick with little blue tails. Plenty of time for pie."
	],
	"venn":[
		"garrett",
		"Listen to this mug. Garrett can tell by the ring which of us has finished his ale.",
		"Venn rapped his mug on the counter. Six men answered. I could make a bell that sounds like that.",
		"Venn taps his mug seven times. I used to make eight. My place at that table is still there.",
		"Two rings for daylight. I heard the second all the way from the lift.",
		"My crew wore the varnish off that bench already. Seven pairs of muddy boots."
	],
	"orla":[
		"elena",
		"Elena taught me to warm a cup of tonic between my palms. Look. Steady again.",
		"Orla said she could hold her tonic in one hand today. I made her show me twice.",
		"Orla steadied my hands through my first stitch. It took me years to notice hers were shaking too.",
		"I slept through the supper bell. Is there any tonic left?",
		"My apprentice tied her first splint today. I've promised her the good cup."
	],
	"senn":[
		"lily",
		"Don't throw the stick away. Lily plants a name at the end of every row.",
		"Senn's skewer is marking the saffron bed. The fox keeps digging it up for a second helping.",
		"I wrote his mother's name on Senn's skewer. He comes to weed that row even in his good clothes.",
		"The tin's sold. I still know the smell of it. What have you got on the fire?",
		"I keep smelling Mother's saffron all the way down the lane."
	],
	"iven":[
		"thomas",
		"Thomas keeps putting me at the head of the feast. The jokes are all at this end.",
		"Lady Iven wants a round table for the next feast. She drew it on the back of my agenda.",
		"Iven saved me the chair next to her. First feast in years I sat down before the pudding.",
		"I've counted every fork but five. Anyone seen a blacksmith?",
		"One of my plates has a chip already. At last I can tell them apart."
	],
	"ash":[
		"harold",
		"Harold remembered the cordial. More to the point, he forgot to call me sir.",
		"The envoy sang after that cordial. Knew every verse except the one about the League.",
		"That verse about the League? Our envoy wrote it. You never heard that from me.",
		"The League wants six copies of the receipt. I'll settle for one glass.",
		"Same stool, same cordial. Put it under my name again."
	]
}

static func _record(s: State, guest: String) -> Dictionary:
	var records: Variant = s.flags.get(KEY,{})
	if records is not Dictionary or not STORIES.has(guest):
		return {}
	var record: Variant = records.get(guest,{})
	if record is not Dictionary or record.get("heard") is not int or record.heard not in [0,1,2] or record.get("day") is not int:
		return {}
	return record

static func supper(s: State, guest: String, usual: String) -> String:
	if not STORIES.has(guest) or not _record(s,guest).is_empty():
		return usual
	if s.flags.get(KEY) is not Dictionary:
		s.flags[KEY] = {}
	s.flags[KEY][guest] = {"heard":0,"day":0}
	return STORIES[guest][1]

static func order(inn: Dictionary, guest: String, usual: String) -> String:
	var decision: Variant = inn.get("answers",{}).get(guest)
	if decision is int and decision in [0,1] and STORIES.has(guest):
		return STORIES[guest][4+decision]
	return usual

static func _guest_for(id: String) -> String:
	for guest: String in STORIES:
		if STORIES[guest][0]==id:
			return guest
	return ""

static func greet(s: State, id: String) -> void:
	var record := _record(s,_guest_for(id))
	if record.is_empty() or record.day>=s.day:
		return
	var level := 2 if s.social.bonds.get(id,0)>=100 else 1
	if record.heard<level:
		record.heard = level
		record.day = s.day

static func line(s: State, id: String) -> String:
	var guest := _guest_for(id)
	var record := _record(s,guest)
	if record.is_empty() or record.day!=s.day or record.heard==0:
		return ""
	return STORIES[guest][1+record.heard]
