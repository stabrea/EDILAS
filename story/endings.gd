extends RefCounted
const State = preload("res://core/state.gd")

# Choice keys are stable, while the three Ascension laws share one ending.
const TITLES := {
	"paradise":"Paradise", "sacrifice":"Sacrifice",
	"heal":"Ascension   •   Renewal", "haven":"Ascension   •   Safe passage", "mercy":"Ascension   •   Mercy",
}
const COSTS := {
	"paradise":"Stay in the garden. Your body can never leave. A Rememberer will carry your living reflection into Haven so you can still act, love and build there. The wound goes on bleeding.",
	"sacrifice":"Break the Gate. Paradise is lost. Corruption recedes. Return to your own life with a faded Mark. The five artifacts keep your learned powers alive.",
	"heal":"Take the Architects' place. Heal Rotwood. Its wounded land will be the first to recover.",
	"haven":"Take the Architects' place. Extend Haven's ward along the roads.",
	"mercy":"Take the Architects' place. Temper the world's guardians so their trials are less punishing.",
}
const LAWS := ["heal", "haven", "mercy"]
const ACTS := {
	"heal":"You touch the dark knot that is Rotwood. For the first time in years the Green Mother can breathe without listening to hear whether the tree is breathing too.",
	"haven":"You draw a finger along the roads. One by one, lights blink on where people used to sleep in ditches with one eye open.",
	"mercy":"You take a grain of cruelty from each of the guardians. When you open your hand you have a mountain of salt.",
}

static func oath(s: State, choice: String) -> String:
	if not s.flags.get("deal", false):
		return ""
	if choice == "sacrifice":
		return "\n\nThe Sovereign will release you from your oath. +2 armor."
	return "\n\nYou will break your promise to the Sovereign. The black thread burns. −2 armor."

static func _loved(s: State) -> String:
	var partner: String = s.social.get("partner", "")
	if not partner.is_empty():
		return partner.capitalize()
	var bonds: Dictionary = s.social.get("bonds", {})
	var friend := ""
	var best := 299
	for npc: String in bonds:
		if int(bonds[npc]) > best:
			var market:=preload("res://community/northgate.gd")
			var stall:=market.merchant(npc)
			var cottage:=market.resident(npc)
			if stall>=0:friend=market.TRADERS[stall][0]
			elif cottage>=0:friend=market.NEIGHBORS[cottage][0]
			else:friend=npc.capitalize()
			best = int(bonds[npc])
	return friend

static func commit(s: State, choice: String) -> void:
	if s.ending != "" or not TITLES.has(choice) or not s.story.get("source", false):
		return
	var law: bool = choice in LAWS
	s.ending = "ascension" if law else choice
	s.flags.ending = s.ending
	s.flags.law = choice if law else ""
	s.story.loved = _loved(s)
	s.story.vow = not str(s.social.get("partner", "")).is_empty()
	s.story.read_letter = s.story.leaves.has(11)
	if s.flags.get("deal", false):
		var change := 2 if choice == "sacrifice" else -2
		s.modifiers["armor"] = s.modifiers.get("armor", 0.0) + change
		s.notify("Oath kept   •   +2 armor" if change > 0 else "Oath broken   •   −2 armor")
	s.sound(s.ending)

static func frames(s: State) -> Array:
	var friend: String = s.story.get("loved", "")
	var close: bool = s.story.get("vow", false)
	var letter: bool = s.story.get("read_letter", false)
	var person := "Somebody"
	if not friend.is_empty():
		person = friend
	match s.ending:
		"paradise":
			var wait := "At first they celebrate. By the third morning someone asks why you haven't come back."
			if not friend.is_empty():
				wait = "%s sits at the gate for three mornings with your last gift and a coat in case you're cold." % friend if close else "%s takes your shift on the wall. Nobody will take your chair at supper." % friend
			return [
				["The morning after", wait + "\n\nIn the garden your grandmother has saved you a plot. Every pear falls into your hand a second before you ask. You try to find the path back. It is the only thing you cannot have."],
				["The other side of the glass", "A letter arrives on the farmhouse table.\n\n“Tell them I have company now. I used to say a gate works both ways. I was almost right. Hold the bowl up to the light.”\n\nA stranger calling herself the Rememberer turns a blue bowl in her hands. There, in the glaze, you're waving.", "grandmother"],
				["A place kept", "You fall asleep in the garden and wake in your own reflection. %s reaches out. The hand you offer is warm. You can feel the chips in the rim.\n\nA child is born two streets away with a mark like yours. The test goes on. You live here now as a waking dream." % person],
			]
		"sacrifice":
			var home := "The watch lets down the bar for you. One of the guards nods."
			if not friend.is_empty():
				home = "%s runs out before they can lift the bar and takes your face in both hands. For a while neither of you says anything." % friend if close else "%s is waiting at the gate. You make it as far as the first word before the two of you are laughing and crying." % friend
			return [
				["The walk home", "Five artifacts turn backwards. The Gate comes apart like a handful of seed. Light runs down into the fracture.\n\nIn the desert the soldiers lie down. Under the ocean a woman takes one long breath. A shoal of tiny silver fish makes its way up a black river."],
				["Haven", home + "\n\nThe Mark has faded to a narrow seam of skin. The five little things in your pocket still sing when you touch them."],
				["A letter on the table", "“I'm proud of you. You went where I couldn't go. Now try the much harder thing and stay. Plant something. If it doesn't take, plant it again.”\n\nUnder her name, a ring from a wet cup of tea.", "grandmother"],
				["An ordinary day", "The garrison is planting beans along the wall. The business of growing things will take a while. Far away in the hills something with sharp teeth is still hungry.\n\n" + ("A boot taps twice at your door. Both hands full." if letter else "Someone has brought bread. You get up to open the door.")],
			]
		"ascension":
			return [
				["One breath", "For one breath you see all the roads at once. The cities beat like hearts. A thousand small fevers flare beneath the earth. Under your feet, the fault is still open. You could change so much. You begin with one thing."],
				["The first act", ACTS[s.flags.law] + "\n\n%s looks up into the light and shades their eyes. You turn it down." % person],
				["A small voice", "“You can hear everyone now, dear. Give them time to finish a sentence.”\n\nYour grandmother's voice comes from the rain. It sounds just like her. You choose a body small enough to fit through the door of the farmhouse.", "grandmother"],
			]
	return []
