extends RefCounted

const State = preload("res://core/state.gd")
const Letters = preload("res://story/letters.gd")
const Scenes = preload("res://story/scenes.gd")
const SOURCES := {"hearth":0, "lily":1, "eldric":3, "town0":4, "furnace":5, "well":6, "spirit":7, "altar":8, "market":9, "bar":10}
const NEED := [1, 3, 5, 8, 12]

static func leaf(s: State, index: int) -> void:
	if s.story.leaves.has(index):
		return
	s.story.leaves[index] = true
	s.notify("Grandmother’s journal   •   " + Letters.TITLES[index])
	s.sound("pick")

static func visit(s: State, anchor: String) -> void:
	if SOURCES.has(anchor):
		if anchor in ["spirit", "altar"] and not s.flags.get("ritual", false):
			return
		leaf(s, SOURCES[anchor])
		if anchor == "hearth" and s.story.leaves.size() == 11:
			leaf(s, 11)
	if anchor == "rosalind":
		# All chapters she can currently decipher arrive in the same visit.
		var count: int = s.flags.get("research", 0)
		while count < NEED.size() and s.story.leaves.size() >= NEED[count]:
			count += 1
		if count > int(s.flags.get("research", 0)):
			s.flags.research = count
			s.sound("quest")
			s.notify("Luminara   •   Study %d now in the journal" % count)
			if count == NEED.size():
				s.modifiers["armor"] = s.modifiers.get("armor", 0.0) + 2.0
				s.notify("The chair at Rosalind's table   •   +2 armor")
	if anchor == "bar" or anchor == "harold":
		var stanzas := _verses(s)
		if stanzas > int(s.story.get("song", 0)):
			s.story.song = stanzas
			s.notify("Harold's ballad   •   %d verses in your journal" % stanzas)

static func _verses(s: State) -> int:
	if s.ending != "":
		return 13
	if s.story.get("source", false):
		return 12
	if s.flags.get("awakened", false):
		return 11
	if s.story.clears.has(4):
		return 10
	if s.story.arrivals.has(4):
		return 9
	if s.story.clears.has(3):
		return 8
	if s.flags.get("betrayal", "") != "":
		return 7
	if s.unlocked >= 2:
		return 6
	if s.story.clears.has(1):
		return 5
	if s.unlocked >= 1:
		return 4
	if s.flags.get("ritual", false):
		return 3
	return 2 if s.story.clears.has(0) else 1

static func spirit(s: State) -> int:
	if s.unlocked >= 6:
		return 3
	if s.story.clears.has(4):
		return 2
	return 1 if s.story.clears.has(2) else 0

static func rows(s: State) -> Array:
	return [
		s.row("page:grandmother", "Grandmother's journal", "%d / 12    •    Leads on missing leaves" % s.story.leaves.size(), "journal"),
		s.row("page:research", "Rosalind's Luminara", "%d / 5    •    Bring leaves to Rosalind" % s.flags.get("research", 0), "book"),
		s.row("page:ballad", "Harold's ballad", "%d / 13    •    Hear new verses at the bar" % s.story.get("song", 0), "ale"),
		s.row("page:ruins", "The Old World", "%d / 7    •    A broken machine" % s.story.ruins.size(), "crystal"),
	]

static func panel(s: State, page: String) -> Dictionary:
	var parts: PackedStringArray = page.split(":")
	var index: int = int(parts[1]) if parts.size() > 1 else -1
	var options: Array = []
	var text := ""
	match parts[0]:
		"grandmother":
			for i: int in 12:
				if s.story.leaves.has(i):
					options.append(s.row("page:leaf:%d" % i, "%02d   •   %s" % [i + 1, Letters.TITLES[i]]))
				else:
					options.append(s.row("page:hint:%d" % i, "%02d   •   Missing leaf" % (i + 1), Letters.HINTS[i]))
			return _page("Grandmother's journal", "Willowbrook   •   A thread of blue silk holds the leaves together.", options, "grandmother")
		"hint":
			if index >= 0 and index < 12:
				return _page("Missing leaf   •   %02d" % (index + 1), Letters.HINTS[index], [])
		"leaf":
			if s.story.leaves.has(index):
				return _page(Letters.TITLES[index], Letters.JOURNALS[index], [], "grandmother")
		"research":
			var stage: int = s.flags.get("research", 0)
			for i: int in stage:
				options.append(s.row("page:study:%d" % i, "Study %d" % (i + 1)))
			text = "Complete   •   The third chair protects you. +2 armor."
			if stage < NEED.size():
				text = "Bring %d journal leaves to Rosalind in Haven. You keep all the originals." % NEED[stage]
			return _page("Luminara", text, options, "rosalind")
		"study":
			if index >= 0 and index < int(s.flags.get("research", 0)):
				return _page("Study %d" % (index + 1), Letters.RESEARCH[index], [], "rosalind")
		"ballad":
			var count: int = s.story.get("song", 0)
			text = "Visit the bar inside the Rusty Tankard to hear Harold sing."
			if count > 0:
				text = "\n\n".join(Letters.BALLAD.slice(0, count))
			return _page("The Ballad of the Chosen", text, [], "harold")
		"ruins":
			if s.story.ruins.size() == 7:
				options.append(s.row("page:film", "Turn the crank", "Play the restored recording"))
			for i: int in 7:
				if s.story.ruins.has(i):
					options.append(s.row("page:memory:%d" % i, Scenes.REGIONS[i]))
			return _page("A broken machine", "Look for a ruin off the road in each land. Seven pieces make a projector.", options)
		"film":
			if s.story.ruins.size() == 7:
				return _page("Six minutes", Letters.RECORDING, [])
		"memory":
			if s.story.ruins.has(index):
				return _page("Old World   •   " + Scenes.REGIONS[index], Letters.RUINS[index], [])
	return _page("The book is closed", "This page has yet to be written.", [])

static func _page(title: String, text: String, options: Array, portrait: String = "") -> Dictionary:
	options.append({"id":"back", "label":"Back"})
	return {"title":title, "body":text, "rows":options, "portrait":portrait}
