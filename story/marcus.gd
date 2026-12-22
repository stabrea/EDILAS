extends RefCounted
## An optional homecoming thread. Choices are kept in the story record and do
## not remove Marcus's injury or promise offscreen mechanical improvements.
const State = preload("res://core/state.gd")
const Community = preload("res://community/social.gd")

static func available(s: State) -> bool:
	return bool(s.flags.get("injured", false))

static func phase(s: State) -> int:
	if not available(s):
		return 0
	if not s.story.has("marcus_watch"):
		return 1
	if not s.story.arrivals.has(4) and s.ending.is_empty():
		return 2
	return 4 if s.story.get("marcus_watch_heard", false) else 3

static func visit(s: State) -> bool:
	var n := phase(s)
	if n == 1 and not s.story.get("marcus_watch_seen", false):
		s.story.marcus_watch_seen = true
		return true
	if n == 3 and not s.story.get("marcus_watch_return_seen", false):
		s.story.marcus_watch_return_seen = true
		return true
	return false

static func panel(s: State) -> Dictionary:
	var n := phase(s)
	var rows := []
	var body := ""
	if n == 0:
		body = "There is nothing to add yet."
	elif n == 1:
		body = "Marcus has laid the two halves of his walking stick across the table. He catches you looking.\n\n“I'm still here, kid. But every time someone asks when I'll go back out, I have to tell them again.” He slides over a map and a watch roster. “Help me find a way to be useful from here.”"
		if s.near("marcus"):
			rows.append(s.row("watch:roads", "Plan routes with Marcus", "He will gather reports from returning scouts."))
			rows.append(s.row("watch:people", "Make a watch roster", "He will help new volunteers learn the gate."))
		else:
			body += "\n\nFind Marcus in Haven to make the decision together."
	elif n == 2:
		body = _choice(s) + "\n\nThe work has just begun. Return to Marcus after reaching Grimwatch."
	else:
		if n == 3 and not s.near("marcus"):
			body = _choice(s) + "\n\nVisit Marcus in Haven to hear how the work is going."
			rows.append(s.row("back", "Back"))
			return {"title":"Marcus • A place on the watch", "portrait":"marcus", "body":body, "rows":rows}
		body = _result(s)
		if not s.ending.is_empty():
			match s.ending:
				"paradise": body += "\n\nHe touches your reflected hand. “Warm enough. You can help me fold this map.”"
				"sacrifice": body += "\n\nHe looks at your faded Mark. “You came home. That's all I wanted to know.”"
				"ascension": body += "\n\nHe looks up, then pulls out a chair. “Sit down. You're blocking the light.”"
		if n == 3:
			if s.near("marcus"):
				rows.append(s.row("watch:listen", "Stay and listen", "Remember this conversation."))
			else:
				body += "\n\nVisit Marcus in Haven to hear the rest."
	rows.append(s.row("back", "Back"))
	return {"title":"Marcus • A place on the watch", "portrait":"marcus", "body":body, "rows":rows}

static func _choice(s: State) -> String:
	if s.story.get("marcus_watch", "") == "roads":
		return "Marcus pins the map beside the gate. Returning scouts leave him notes on the roads, and he asks what they noticed on the way home."
	return "Marcus takes the roster. He starts with the volunteers who have never held a spear, and asks them to learn each other's names."

static func _result(s: State) -> String:
	if s.story.get("marcus_watch", "") == "roads":
		return "Marcus has covered the map in scraps of paper. A scout's note describes a bridge that was gone on the outward journey and repaired by strangers on the way back.\n\n“I used to think the useful part was getting there first,” he says. “Now I get to hear how everybody got home.”"
	return "A young volunteer calls the change of watch. She gets the words wrong, and Marcus lets her finish before showing her where to stand.\n\n“I kept thinking I was holding everyone back,” he says. “Turns out there were people waiting for someone to teach them.”"

static func act(s: State, action: String) -> String:
	if not available(s) or not s.near("marcus"):
		return ""
	var n := phase(s)
	if n == 1 and action in ["watch:roads", "watch:people"]:
		s.story.marcus_watch = action.trim_prefix("watch:")
		Community.reward(s, "marcus", 50)
		s.award("social", 15)
		s.notify("Marcus's watch • Return after reaching Grimwatch")
		return "page:marcus_watch"
	if n == 3 and action == "watch:listen":
		s.story.marcus_watch_heard = true
		Community.reward(s, "marcus", 50)
		s.award("social", 15)
		return "page:marcus_watch"
	return ""
