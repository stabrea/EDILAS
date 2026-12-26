extends RefCounted
## The player chooses which small detail to hold on to. It belongs to this
## journey's story, never the pack, the ward materials or a carry-over reward.
const State = preload("res://core/state.gd")

static func memory(s: State) -> String:
	var kept: Variant = s.story.get("gate_memory","")
	return kept if kept in ["bowl","spoon"] else ""

static func open(s: State) -> bool:
	return s.chapter==1 and s.mode=="field" and s.region==0 and s.story.arrivals.is_empty() \
		and not s.story.get("ember",false) and not s.story.get("water",false) and memory(s).is_empty()

static func choose(s: State, action: String) -> String:
	if not open(s) or action not in ["rescue:bowl","rescue:spoon"] or not s.near("marcus"):
		return ""
	s.story.gate_memory=action.get_slice(":",1)
	s.sound("mark")
	return "page:rescue"

static func rescue(s: State) -> Dictionary:
	var text := "“In the reeds by the north gate. I sent you out for firewood. When the wolves came, you rang a spoon against this bowl. Two lost children followed the sound home.”"
	var rows: Array = []
	match memory(s):
		"bowl":
			text += "\n\nYour thumb finds a chip in the blue rim. You know which side to drink from."
		"spoon":
			text += "\n\nYou tap the spoon twice. Marcus answers with two knocks on the gate. “There you are.”"
		_:
			if open(s) and s.near("marcus"):
				text += "\n\nMarcus opens your pack. Something here feels familiar."
				rows.append(s.row("rescue:bowl","Trace the chip in the blue bowl","","stew"))
				rows.append(s.row("rescue:spoon","Tap the bent spoon twice","","mark"))
	if rows.is_empty():
		rows.append(s.row("close","Find Grandmother’s farmhouse","","home"))
		rows.append(s.row("go:story:journal","Check the journal","","book"))
	rows.append(s.row("back","Back"))
	return {"title":"What you carried","body":text,"rows":rows,"portrait":"marcus"}

static func ember(s: State) -> String:
	var opening := "Steam rises from cold bricks. For a heartbeat you remember your grandmother’s hands setting out two blue bowls."
	match memory(s):
		"bowl":opening = "Your grandmother sets out two blue bowls. She turns the chipped rim away from your lip. For a heartbeat you remember her hands."
		"spoon":opening = "Two taps. Your grandmother calls you to supper. For a heartbeat you remember her hands and the spoon against a blue bowl."
	var next := "The Spirit Ember catches on your Mark. A line of light runs one brick and stops."
	if s.story.get("well_first",false):
		next = "The Spirit Ember catches on your Mark. The water at your belt glows."
	return opening+"\n\n"+next+"\n\nHer note reads, “The ward needs all three. The ember lights it. Well water carries it to every door. Crystal Dust holds it there.”"

static func lit(s: State) -> bool:
	return s.story.get("ember",false) and not s.story.get("well_first",false)

static func water(s: State) -> String:
	var opening := "“Two hands, dear.” You know that voice."
	match memory(s):
		"bowl":opening = "“Mind the chip, dear.” You feel her thumb against yours."
		"spoon":opening = "You tap the well twice. Two knocks answer from below."
	var light := "The standing stones clear the black water. The ember lights a map of Haven in the bucket. One window goes dark. Then another."
	if not lit(s):
		light = "The standing stones clear the black water. A page snags on the rope. “This water carries the ward to every house. It needs a spark from my hearth.”"
	return opening+"\n\n"+light+"\n\nYou fill the ritual flask with Purified Water."

static func offering(s: State) -> String:
	match memory(s):
		"bowl":return "You give the moment she turned the chipped bowl for you."
		"spoon":return "You give the two taps that called you home to supper."
	return "You choose the sound of a spoon in a blue bowl."

static func light(s: State) -> String:
	match memory(s):
		"bowl":return "The walls light up. In the first window, a child turns a chipped bowl so her brother can drink."
		"spoon":return "The walls light up. Two taps at the north gate. From every kitchen in Haven, two taps in reply."
	return "The walls light up. The last dark window fills with gold."
