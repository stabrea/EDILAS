extends RefCounted

## The same finite rules drive the visible moves, the Mark's hints and tests.
## Every floor's intermediate state belongs to the save, including its rift tier.
const State = preload("res://core/state.gd")
const NAMES := ["The counterweight", "One living root", "The blacksmith’s test",
	"The diving bell", "Yesterday’s bones", "The second sky"]
const RULES := [
	"At the bottom of the shaft, a rusted cage shudders. Balance it with the miners’ two tools.",
	"Three roots bleed black sap. Washing one also changes its immediate neighbours. Clear them all.",
	"Grimm scratched a warning on the valve. Strike only at two heat or more. Temper every link and leave no heat in the forge.",
	"The little tank holds three measures. The big one holds five. Leave exactly the requested air in the big tank. Ignore the little tank’s final reading.",
	"Carry the small bone and the great bone to dusk. A great bone can never rest on a small one. Only the top bone can move.",
	"The sky has four faces. Turning the near sky has no effect on its reflection. Exchange the skies to reach the far one."
]
const BOWLS := ["Left", "Middle", "Right"]
const SUNS := ["Dawn", "Noon", "Dusk"]
const SKY := ["North", "East", "South", "West"]
const FINISH := [
	"From far below, an empty cage comes up. A wet handprint steams on the rail.",
	"The last stain drains away. Under the bark something has begun to breathe.",
	"The links catch. You hear iron striking iron, a long way under your boots.",
	"The bell fills with air. A child’s drawing emerges from the side of the tank.",
	"The bones settle. You remember a day your grandmother never told you about.",
	"In the glass you are already on the far side, waiting patiently for yourself."
]

func _key(s: State) -> String:
	var tier := int(s.flags.get("rift_tier",1)) if s.place == "rift" else 0
	return "shrine/%d/%s/%d/%d" % [s.cycle, s.place, s.floor_no, tier]

func _mine_variant(s: State) -> bool:
	return s.place == "dungeon0" and s.region == 0 and s.floor_no in [2,3]

func _rule(s: State) -> int:
	if _mine_variant(s):
		# Saves created before these variants retain every original floor rule,
		# including untouched and currently open mechanisms.
		if s.flags.get("mine_ruleset",0) != 1:
			return 0
		var key := _key(s)
		var marker: Variant = s.flags.get(key + "/rule", null)
		if marker is int and marker in [0,1,3]:
			return marker
		# Existing untagged progress retains its original counterweight rules.
		if s.flags.has(key):
			return 0
		return 1 if s.floor_no == 2 else 3
	if s.place == "rift":
		return (int(s.flags.get("rift_tier",1)) + s.floor_no) % 6
	if s.region == 6:
		return (s.floor_no - 1) % 6
	if s.place == "shadow":
		return [5, 4, 1, 5][(s.floor_no - 1) % 4]
	return s.region

func _initial(rule: int, n: int) -> int:
	match rule:
		1: return [5,1,6,4,3,7][n % 6]
		4: return [0,1,4][n % 3]
		5: return [1,7,8,15][n % 4]
	return 0

func _goal(rule: int, n: int) -> int:
	match rule:
		0: return [3,1,4,6,2][n % 5]
		1: return 0
		2: return 10 * (2 + n % 3)
		3: return [2,4,1][n % 3]
		4: return 8
		5: return [6,2,3,9][n % 4]
	return 0

func _number(s: State) -> int:
	return s.floor_no - 1 + (int(s.flags.get("rift_tier",1)) if s.place == "rift" else 0)

func _read(s: State) -> int:
	return s.flags.get(_key(s), _initial(_rule(s), _number(s)))

func solved(s: State) -> bool:
	return s.mode == "dungeon" and _read(s) == _goal(_rule(s), _number(s))

# Decimal pairs and bit masks make these reversible even on a web build. The
# bounded state space lets the hint find a path from any recoverable mistake.
@warning_ignore("integer_division")
func _moves(rule: int, at: int, goal: int) -> Dictionary:
	var out := {}
	var a := at / 10
	var b := at % 10
	match rule:
		0:
			if at <= 5: out["Hang a stone   +3"] = at + 3
			if at >= 2: out["Wind the crank   −2"] = at - 2
		1:
			for i: int in 3:
				out["Wash the %s root" % BOWLS[i].to_lower()] = at ^ [3,7,6][i]
		2:
			if b < 4: out["Work the bellows   +2 heat"] = at + 2
			if b > 0: out["Open the flue   −1 heat"] = at - 1
			if b >= 2 and a < goal / 10: out["Strike   +1 link, −2 heat"] = at + 8
		3:
			if a < 3: out["Fill the little tank"] = 30 + b
			if b < 5: out["Fill the big tank"] = 10 * a + 5
			if a > 0: out["Empty the little tank"] = b
			if b > 0: out["Empty the big tank"] = 10 * a
			if a > 0 and b < 5: out["Little to big"] = at - 9 * mini(a,5-b)
			if b > 0 and a < 3: out["Big to little"] = at + 9 * mini(b,3-a)
		4:
			var small := at % 3
			var large := at / 3
			for i: int in 3:
				if small != i:
					out["Small bone to " + SUNS[i]] = 3 * large + i
					if small != large and large != i:
						out["Great bone to " + SUNS[i]] = 3 * i + small
		5:
			out["Turn a quarter clockwise"] = (at + 1) % 4 + (at / 4) * 4
			out["Turn a quarter anticlockwise"] = (at + 3) % 4 + (at / 4) * 4
			if at % 4 != at / 4: out["Exchange the skies"] = (at % 4) * 4 + at / 4
	return out

@warning_ignore("integer_division")
func _reading(rule: int, at: int, goal: int) -> String:
	match rule:
		0: return "Weight  %d of 8     •     Target  %d" % [at,goal]
		1:
			var roots := PackedStringArray()
			for i: int in 3:
				roots.append(BOWLS[i] + (" stained" if at & (1 << i) else " clear"))
			return "    •    ".join(roots)
		2: return "Links  %d of %d     •     Heat  %d" % [at / 10, goal / 10, at % 10]
		3: return "Little  %d     •     Big  %d     •     Target  %d" % [at / 10,at % 10,goal]
		4: return "Small  %s     •     Great  %s" % [SUNS[at % 3], SUNS[at / 3]]
		5: return "Near  %s     •     Far  %s\nTarget  %s near, %s far" % [SKY[at % 4], SKY[at / 4], SKY[goal % 4], SKY[goal / 4]]
	return ""

func _hint(rule: int, at: int, goal: int) -> String:
	var steps: Array[int] = [at]
	var first := {at:""}
	for index: int in 64:
		if index >= steps.size():
			break
		var here := steps[index]
		var next := _moves(rule,here,goal)
		for move: String in next:
			var to: int = next[move]
			if to in first:
				continue
			first[to] = move if here == at else first[here]
			if to == goal:
				return first[to]
			steps.append(to)
	return ""

func panel(s: State, page: String) -> Dictionary:
	if s.mode != "dungeon" or not s.near("shrine"):
		return {"title":"The seal", "body":"Come closer to the shrine.", "rows":[s.row("close","Return")]}
	var rule := _rule(s)
	var at := _read(s)
	var goal := _goal(rule,_number(s))
	var rows: Array = []
	var title: String = NAMES[rule]
	var body: String = RULES[rule] + "\n\n" + _reading(rule, at, goal)
	var diagram: Array = []
	if rule == 0:
		if page == "weight_notes":
			return {"title":"The miners’ tools","body":RULES[0]+"\nHang a stone to add three. Wind the crank to take two off.","rows":[s.row("back","Back to the cage")]}
		body = "Hang the cage at the gold notch. Load %d   ·   Target %d" % [at,goal]
	elif _mine_variant(s) and rule == 1:
		title = "The drainage valves"
		for i: int in 3:
			var blocked := (at & (1 << i)) != 0
			diagram.append({"label":BOWLS[i],"value":"Blocked" if blocked else "Clear","active":blocked})
		body = "Clear all three drains. Turn a wheel at its post or here. Its neighbours change too."
	elif _mine_variant(s) and rule == 3:
		title = "The flooded lift"
		var little := floori(at / 10.0)
		var big := at % 10
		body = "Fill, empty and pour between the three- and five-measure tanks. Leave exactly %d measures in the big tank." % goal
		body += "\n\nLittle  %d / 3    •    Big  %d / 5    •    Target  %d" % [little,big,goal]
		diagram = [{"label":"Little tank","value":"%d / 3" % little,"active":little > 0},{"label":"Big tank","value":"%d / 5   ·   target %d" % [big,goal],"active":big == goal}]
	if at == goal:
		var finish: String = FINISH[rule]
		if _mine_variant(s) and rule == 1:
			finish = "The last drain runs clear. Water recedes from the passage."
		elif _mine_variant(s) and rule == 3:
			finish = "The tank settles at the marked level. The lift's lock releases."
		body = finish + "\n\nThe seal is open. Follow the stairs."
		rows.append(s.row("close", "Return to the passage"))
	else:
		var moves := _moves(rule,at,goal)
		for move: String in moves:
			var label := _mine_move(s,rule,move)
			rows.append(s.row("move:%d:%d" % [at,moves[move]], label))
		rows.append(s.row("guide", "Let the Mark guide one move", _mine_move(s,rule,_hint(rule,at,goal))))
		if at != _initial(rule, _number(s)):
			rows.append(s.row("reset", "Reset the mechanism"))
		if rule == 0:
			rows.append(s.row("page:weight_notes","Inspect the miners’ tools","","book"))
	var result := {"title": "%s   •   Floor %d" % [title,s.floor_no], "body":body, "rows":rows}
	if _mine_variant(s) and rule == 1:
		result.bank_view = true
	if rule == 0:
		result.counterweight = [at,goal]
	if not diagram.is_empty():
		result["diagram"] = diagram
	return result

func _mine_move(s: State, rule: int, move: String) -> String:
	if _mine_variant(s) and rule == 1:
		return move.replace("Wash the ","Turn the ").replace(" root"," valve")
	return move

func act(s: State, action: String) -> String:
	if s.mode != "dungeon" or not s.near("shrine") or solved(s):
		return "close"
	return _apply(s, action)

# Session.interact validates that the actual station anchor is nearby.
func act_station(s: State, id: String) -> String:
	if s.mode != "dungeon" or not _mine_variant(s) or s.flags.get("mine_ruleset",0) != 1 or solved(s):
		return ""
	var rule := _rule(s)
	var names := {
		"mine_valve_0":"Wash the left root", "mine_valve_1":"Wash the middle root", "mine_valve_2":"Wash the right root",
		"mine_tank_fill_small":"Fill the little tank", "mine_tank_fill_big":"Fill the big tank",
		"mine_tank_empty_small":"Empty the little tank", "mine_tank_empty_big":"Empty the big tank",
		"mine_tank_small_to_big":"Little to big", "mine_tank_big_to_small":"Big to little"}
	if (rule == 1 and not id.begins_with("mine_valve_")) or (rule == 3 and not id.begins_with("mine_tank_")) or rule not in [1,3]:
		return ""
	var at := _read(s)
	var moves := _moves(rule,at,_goal(rule,_number(s)))
	var name: String = names.get(id,"")
	if name not in moves:
		s.notify("That station cannot move any water right now.")
		return ""
	var result := _apply(s,"move:%d:%d" % [at,moves[name]])
	if not solved(s):
		var reading := _reading(rule,_read(s),_goal(rule,_number(s)))
		if rule == 1:
			reading = reading.replace("stained","blocked")
		s.notify(reading)
	return result

func _apply(s: State, action: String) -> String:
	var rule := _rule(s)
	var at := _read(s)
	var goal := _goal(rule,_number(s))
	var moves := _moves(rule,at,goal)
	var next := at
	if action == "reset":
		if _mine_variant(s):
			s.flags[_key(s) + "/rule"] = rule
		s.flags.erase(_key(s))
		return ""
	if action == "guide":
		next = moves.get(_hint(rule,at,goal),at)
	else:
		for dest: int in moves.values():
			if action == "move:%d:%d" % [at,dest]:
				next = dest
				break
	if next == at:
		return ""
	if _mine_variant(s):
		s.flags[_key(s) + "/rule"] = rule
	s.flags[_key(s)] = next
	if next == goal:
		s.notify("The seal opens. Find the stairs.")
		s.sound("mark")
		return "close"
	s.sound("ui")
	return ""
