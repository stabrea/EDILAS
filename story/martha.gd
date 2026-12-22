extends RefCounted
## Optional care arc. No offscreen deterioration or shop lockout. A confirmed
## delivery consumes an exact grade, even when stock changes before the click.
const State = preload("res://core/state.gd")
const Community = preload("res://community/social.gd")
const Stock = preload("res://craft/stock.gd")

const ACTORS := ["martha", "elena", "martha", "bar", "martha"]
const ITEMS := ["herb", "crystal", "tonic", "fish_pie", "stew"]
const STEPS := [
	"Bring an herb to Martha in Haven.",
	"Show a crystal to Dr. Elena.",
	"Take a tonic to Martha after clearing the Grove.",
	"Bring a fish pie to the tavern bar after serving one guest.",
	"Take a root stew to Martha.",
	"Completed   •   The shop bell rings again.",
]
const VOICES := ["martha", "elena", "martha", "harold", "martha"]
const PAGES := [
	"Martha drops your change. As she stoops to pick it up she coughs a fine black powder into her apron. You saw the same dust fall from the first gate.\n\n“It's got as far as the watch,” she says. “Would you mind putting a little bitterleaf on that cloth?”",
	"Elena holds the rolled herb to the light. The black threads in it bend towards the wall that faces Rotwood.\n\n“I could trap one in a crystal. Show me what you found underground.”",
	"The crystal shows a thirsty root. Since the dark came it's been listening to the heart for rain. The Grove must be quiet before Elena's tonic can call the root out.\n\nMartha writes the method on a sack of flour. Two herbs, a berry, time in a brewing stand.",
	"The threads are closing around the stopper now. Martha can take a full breath. The only other person who knows who's ill is Harold. He'll talk when he trusts you with a shift.\n\nCook a fish pie with fish, carrot and herb. Keep one in your pack after running the bar.",
	"Harold shows you the names on his slate. Every one of the sick had the same watch. Every one ate from the same pot. The last root is hiding in the iron.\n\nMartha heats a poker and draws a new ward on the bottom of the pot. “Let's try one bowl. Then I’ll do the rest.”",
]
const OUTCOMES := {
	"public":"You put the recipe on the board and stand outside while Martha teaches the night watch what to listen for. They take turns ringing the shop bell on their way out. Nobody coughs.\n\nAt the bottom of your copy she has written, “For the one who held the door.” You know how to resist the spores now. +10% exposure resistance.",
	"quiet":"“I could use a quiet supper,” she says. You turn the sign. Together you fill jars until every name is crossed off. Come morning there are two clean bowls on the step and a lifetime promise of a little off the bill.\n\nMartha adds your name to the guild ledger. +5% shop discount.",
}

static func stage(s: State) -> int:
	return clampi(s.story.get("care", 0), 0, 5)

static func _place(s: State, step: int) -> bool:
	return s.near(ACTORS[step]) and (s.mode == "field" or (s.mode == "room" and s.place == "tavern"))

static func _blocked(s: State, step: int) -> String:
	if step == 2 and not s.story.clears.has(1):
		return "The corruption in the Grove is still calling."
	if step == 3 and int(s.social.get("inn", {}).get("total", 0)) < 1:
		return "Harold needs help serving a guest first."
	if not _place(s, step):
		return "Reopen this page beside " + ["Martha", "Dr. Elena", "Martha", "the tavern bar", "Martha"][step] + "."
	return ""

static func ingredient(s: State, item: String) -> String:
	for quality: int in Stock.QUALITY.size():
		var candidate := item if quality == 0 else "%s@%d" % [item, quality]
		if s.count(candidate) > 0:
			return candidate
	return ""

static func panel(s: State) -> Dictionary:
	var phase := stage(s)
	var title := "A cough behind the counter"
	var back := s.row("back", "Back")
	if phase == 5:
		return {"title":title, "portrait":"martha", "body":OUTCOMES[s.story.remedy], "rows":[back]}
	var options := []
	var held := ingredient(s, ITEMS[phase])
	var text: String = PAGES[phase] + "\n\n" + STEPS[phase]
	var reason := _blocked(s,phase)
	if reason != "":
		text += " " + reason
	elif held == "":
		text += " You have none in your pack."
	else:
		var item_name := Stock.title(held)
		if phase == 4:
			options.append(s.row("care:4:public:" + held, "Teach the watch", "Offer 1 %s   •   +10%% exposure resistance" % item_name))
			options.append(s.row("care:4:quiet:" + held, "Close the shop for supper", "Offer 1 %s   •   +5%% shop discount" % item_name))
		else:
			options.append(s.row("care:%d:give:%s" % [phase, held], "Give 1 " + item_name, "Help " + VOICES[phase].capitalize()))
	options.append(back)
	return {"title":title, "portrait":VOICES[phase], "body":text, "rows":options}

static func deliver(s: State, action: String) -> String:
	var phase := stage(s)
	var parts := action.split(":")
	if s.chapter < 2 or phase == 5 or parts.size() != 4 or str(phase) != parts[1]:
		return ""
	if _blocked(s, phase) != "":
		return ""
	if phase < 4 and parts[2] != "give" or phase == 4 and not OUTCOMES.has(parts[2]):
		return ""
	if parts[3].is_empty() or ingredient(s, ITEMS[phase]) != parts[3] or not s.trade({parts[3]:1},{}):
		s.notify("Your pack has changed. Check the offering again.")
		return ""
	s.story.care = phase + 1
	Community.reward(s, VOICES[phase], 50)
	if phase == 4:
		s.story.remedy = parts[2]
		var bonus := "discount" if parts[2] == "quiet" else "resistance"
		var value := 0.05 if parts[2] == "quiet" else 0.10
		s.modifiers[bonus] = float(s.modifiers.get(bonus,0.0)) + value
		s.sound("heal")
	s.award("social", 15)
	s.notify(STEPS[phase+1])
	return "page:martha"
