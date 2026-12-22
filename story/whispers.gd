extends RefCounted
## A line is inscribed on the first authoritative milestone, once per journey.
## No dependency on frame count, viewport entry, or menu opening.
const State = preload("res://core/state.gd")
const LINES := {
	"mine":["First descent", "Careful. The step after the broken step is missing too."],
	"nexus":["The hidden chamber", "Number four. I still know the sound of your footsteps."],
	"guardian":["The first gate", "Remember what you planted."],
	"forest":["Rotwood", "The rot remembers what grew here. Try asking."],
	"friend":["Five hearts", "Connection detected. I did not know that would feel so good."],
	"defeat":["Carried home", "There you are. I thought I'd lost you."],
	"fire":["Ashlands", "The fire was meant for the forge. What have they done?"],
	"fifty":["Fifty victories", "You changed your mind halfway through a swing. That's why I chose you."],
	"house":["A first settlement", "A roof. A place to stop. We never thought to ask where you'd sleep."],
	"void":["The Void", "Before we go down there, I need to tell you whose voice this is."],
}

static func hear(s: State, id: String) -> void:
	if not s.story.has("whispers"):
		s.story.whispers = {}
	if s.story.whispers.has(id):
		return
	s.story.whispers[id] = s.day
	s.notify("“%s”" % LINES[id][1])
	s.sound("mark")

static func check(s: State) -> void:
	if s.flags.has("loss"):
		hear(s, "defeat")
	if int(s.battle.get("kills", 0)) >= 50:
		hear(s, "fifty")
	if not s.social.get("sites", {}).is_empty():
		hear(s, "house")
	var bonds: Dictionary = s.social.get("bonds", {})
	for friend: String in bonds:
		if int(bonds[friend]) >= 500:
			hear(s, "friend")
			break
	if s.mode == "field":
		match s.region:
			1: hear(s, "forest")
			2: hear(s, "fire")
			5: hear(s, "void")

static func panel(s: State) -> Dictionary:
	var notes: Array[String] = []
	var seen: Dictionary = s.story.get("whispers", {})
	for id: String in seen:
		notes.append("Day %d   •   %s\n“%s”" % [seen[id], LINES[id][0], LINES[id][1]])
	var body := "\n\n".join(notes) if not notes.is_empty() else "In the margins, room for a second hand."
	return {"title":"Whispers", "body":body, "rows":[s.row("back", "Back")]}
