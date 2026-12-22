extends RefCounted
## A preparation is a plan until the plate is confirmed. Hands, stock, spice
## doses and XP meet in one successful command. Reopening never rolls a dish.

const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Works = preload("res://craft/workshop.gd")
const Art = preload("res://kitchen/pot.gd")
const CAP := 12
const REGIONS := ["Haven","Rotwood","Ashlands","Drowned Depths","Bone Wastes","Void","EDILAS"]
const SPICE := ["Honey fennel","Cedar salt","Fire flakes","Kelp seed","Sun anise","Violet dust","Crystal sugar"]
const GUEST := ["Nell","Cor","Venn","Mira","Orla","Senn","Lady Iven"]
const DISH := ["root_glaze","fern_roll","fire_ribs","tide_chowder","dune_cake","dusk_fillet","sunrise_roast"]
const COST := [
	{"carrot":1,"berry":1}, {"herb":1,"carrot":1,"berry":1}, {"meat":1,"berry":1,"herb":1},
	{"fish":1,"carrot":1,"herb":1}, {"egg":1,"berry":1,"carrot":1}, {"fish":1,"berry":1,"herb":1},
	{"meat":1,"carrot":1,"berry":1,"herb":1}
]
const TALES := [
	"Nell eats this on the tower steps. Leave the stem on each carrot so she can keep one hand on the rail.",
	"Cor used to tuck the letter inside the leaves to keep it dry. He stopped after he ate a wedding invitation.",
	"Venn swore you could sear a whole rack on the forge door. He was right. The smith still charges him rent.",
	"Mira taught me to shake the seeds loose over the steam. On cold nights she warms her fingers round the bowl first.",
	"Orla sent this in a box lined with sand. Shake out the crumbs and you can smell the anise for a week.",
	"Senn swears he tasted two suppers on one fork. Berries at dusk, then a sliver of trout from a river gone dry.",
	"Lady Iven once had a dining room where the sun never set. She prefers our kitchen at dawn."
]
# A sequence encodes a reachable endpoint, never a required order of operations.
const PATTERNS := ["021","112","001","221","011","220","000"]
const MOVES := [
	["Sear the edges", Vector2i(2,0),"Edges crisp in the hot pan."],
	["Baste with the juices", Vector2i(1,2),"The glaze clings to the spoon."],
	["Fold in cold stock", Vector2i(-1,1),"A breath of steam. The sauce loosens."]
]
var _art := Art.new()

func start(s: State) -> void:
	if not s.flags.has("kitchen"):
		s.flags.kitchen = {"jars":{}, "pot":{}, "serial":1, "best":{}, "last":""}

func forage(s: State, region: int) -> void:
	if region < 0 or region > mini(s.unlocked,6):
		return
	start(s)
	var jars: Dictionary = s.flags.kitchen.jars
	var known := jars.has(region)
	var before := int(jars.get(region,0))
	if before < CAP:
		jars[region] = before + 1
		if not known:
			s.notify("%s found. Visit a stove to learn %s." % [SPICE[region],Stock.title(DISH[region])])
		elif before == 0:
			s.notify("Refilled  ·  " + SPICE[region])

func _at_stove(s: State) -> bool:
	return s.hp > 0 and Works.station_key(s,"stove") != null

func _tables(s: State, k: Dictionary) -> Dictionary:
	var rows: Array = []
	for region: int in range(mini(s.unlocked + 1,7)):
		var found: bool = k.jars.has(region)
		if not found:
			rows.append(s.row("page:find:%d" % region, "A taste of " + REGIONS[region],
				"Gather wild plants, wood or ore in %s." % REGIONS[region], "herb"))
			continue
		var item: String = DISH[region]
		var best := "" if not k.best.has(region) else "   ·   Best " + _quality(k.best[region])
		var detail := "%s   ·   %s %d/%d%s\n%s" % [REGIONS[region],SPICE[region],k.jars[region],CAP,best,Stock.list(COST[region])]
		rows.append(s.row("begin:%d:%d" % [region,k.serial], Stock.title(item), detail, item))
	rows.append(s.row("back","Return to the stove"))
	var body := "Gather a seasoning in the wild to learn its dish. Use one pinch to cook and a second for a special finish. Only the final plate costs supplies."
	if k.last != "":
		body = str(k.last) + "\n" + body
	return {"title":"Harold’s tasting table", "body":body, "rows":rows, "sigil":_art.pot(0,0,0,false)}

func _quality(n: int) -> String:
	return "Normal" if n == 0 else str(Stock.QUALITY[n]).strip_edges()

func _goal(region: int, made: int) -> Vector2i:
	var point := Vector2i(1,0)
	for i: int in 3:
		var code := int(str(PATTERNS[region])[i])
		# Later batches call for a different treatment. Targets are frozen when
		# starting and always have at least one exact three-move recipe.
		if made > 0 and i == made % 3:
			code = (code + 1 + made % 2) % 3
		point = _next(point,code)
	return point

func _next(at: Vector2i, move: int) -> Vector2i:
	var v: Vector2i = at + MOVES[move][1]
	v.x = maxi(v.x,0)
	return v

func _distance(at: Vector2i, goal: Vector2i) -> int:
	var diff := (at-goal).abs()
	return diff.x + diff.y

func _loss(at: Vector2i, goal: Vector2i, steps: int) -> int:
	if steps == 0:
		return _distance(at,goal)
	var best := 99
	for move: int in MOVES.size():
		best = mini(best,_loss(_next(at,move),goal,steps-1))
	return best

func _grade(s: State, pot: Dictionary) -> int:
	var miss := _distance(pot.at,pot.goal)
	var tier := 2 if miss == 0 else (1 if miss <= 2 else 0)
	var trained := int(s.craft.mastery.get(DISH[pot.region],0)) >= 5
	return tier + int(pot.extra) + int(trained and miss == 0)

func _item(s: State, pot: Dictionary) -> String:
	var tier := _grade(s,pot)
	return str(DISH[pot.region]) + ("@%d" % tier if tier > 0 else "")

func _issue(s: State, k: Dictionary, r: int, extra: bool) -> String:
	if r < 0 or r > mini(s.unlocked,6) or int(k.jars.get(r,0)) < 1 + int(extra):
		return "Gather another pinch in " + REGIONS[clampi(r,0,6)] + "."
	return Stock.change(s.bag,COST[r],{},Stock.CAPACITY,false)

func _cook(s: State, k: Dictionary) -> Dictionary:
	var pot: Dictionary = k.pot
	var r: int = pot.region
	var token := ":%d" % k.serial
	var rows: Array = []
	var text: String = TALES[r] if pot.steps == 0 else pot.note
	var title := Stock.title(DISH[r])
	var prompt := "  ·  Heat %d / %d   Glaze %d / %d" % [pot.at.x,pot.goal.x,pot.at.y,pot.goal.y]
	if pot.steps < 3:
		text += "\n\nTurn %d of 3%s\nMatch both targets for Gold." % [pot.steps+1,prompt]
		var best := _loss(pot.at,pot.goal,3-pot.steps)
		for i: int in MOVES.size():
			var to := _next(pot.at,i)
			var tip := ""
			if (s.difficulty == 0 or pot.hint) and _loss(to,pot.goal,2-pot.steps) == best:
				tip = "  ·  Harold’s pick"
			rows.append(s.row("move:%d" % i + token, MOVES[i][0], "Heat %d   ·   Glaze %d%s" % [to.x,to.y,tip]))
		if not pot.hint and s.difficulty != 0:
			rows.append(s.row("hint" + token,"Ask Harold","Show the best next move. No quality penalty."))
	else:
		var item := _item(s,pot)
		var tier := _grade(s,pot)
		var issue := _issue(s,k,r,pot.extra)
		if issue == "":
			issue = Stock.change(s.bag,COST[r],{item:1},Stock.CAPACITY,false)
		text += "\n\n%s%s\n%s\n%s is especially fond of this dish." % [_quality(tier),prompt,Works.meal_label(item),GUEST[r]]
		if issue != "":
			text += "\n" + issue
		var cost_text := Stock.list(COST[r]) + "   ·   %d %s" % [1+int(pot.extra),SPICE[r]]
		rows.append(s.row("plate" + token,"Plate " + Stock.title(item),cost_text,DISH[r]))
		if pot.extra:
			rows.append(s.row("finish" + token,"Save the extra pinch","Lower quality by one tier."))
		else:
			rows.append(s.row("finish" + token,"Finish with " + str(SPICE[r]),"Raise one tier. Uses 2 pinches total. You have %d." % k.jars[r]))
		if int(s.craft.mastery.get(DISH[r],0)) < 5:
			text += "\nPlate five portions to master the recipe. Then a perfect seasoned dish earns Mythic."
	if pot.steps > 0:
		rows.append(s.row("redo" + token,"Rehearse again","No supplies used."))
	rows.append(s.row("clear" + token,"Clear the board","Discard this plan and choose another dish."))
	return {"title":title,"body":text,"rows":rows,"sigil":_art.pot(r,pot.steps,pot.at.x,pot.extra)}

func panel(s: State, page: String) -> Dictionary:
	if not _at_stove(s):
		return {"title":"Harold’s tasting table","body":"Stand by a stove to cook. There’s one at home and another behind Harold’s bar.","rows":[s.row("back","Back")]}
	if page.begins_with("find:"):
		var r := clampi(int(page.get_slice(":",1)),0,6)
		return {"title":REGIONS[r], "body":"Collect wood, plants or ore in %s. Look in the spice tin for %s. It keeps up to twelve pinches, ready at every stove." % [REGIONS[r],SPICE[r]], "rows":[s.row("back","Back")]}
	if not s.flags.has("kitchen"):
		return {"title":"Harold’s tasting table","body":"Gather a wild ingredient to begin.","rows":[s.row("back","Back")]}
	var k: Dictionary = s.flags.kitchen
	return _tables(s,k) if k.pot.is_empty() else _cook(s,k)

func _plan(s: State, r: int) -> Dictionary:
	return {"region":r,"at":Vector2i(1,0),"goal":_goal(r,int(s.craft.mastery.get(DISH[r],0))),
		"steps":0,"extra":false,"hint":false,"note":""}

func act(s: State, action: String) -> String:
	if not s.flags.has("kitchen") or not _at_stove(s):
		s.notify("Return to the stove.")
		return "back"
	var k: Dictionary = s.flags.kitchen
	var parts := action.split(":")
	if parts.size() < 2 or str(k.serial) != parts[-1]:
		s.notify("The kitchen has moved on.")
		return ""
	var pot: Dictionary = k.pot
	if pot.is_empty():
		if parts.size()!=3 or parts[0] != "begin" or not parts[1].is_valid_int():
			return ""
		var r := int(parts[1])
		var missing := _issue(s,k,r,false)
		if missing != "":
			s.notify(missing)
			return ""
		k.pot = _plan(s,r)
		s.sound("pick")
	else:
		var r: int = pot.region
		match parts[0]:
			"move":
				if parts.size()!=3 or not parts[1].is_valid_int() or pot.steps >= 3:
					return ""
				var i := int(parts[1])
				if i < 0 or i >= MOVES.size():
					return ""
				pot.at = _next(pot.at,i)
				pot.steps += 1
				pot.note = MOVES[i][2]
				s.sound(["cook","pour","pick"][i])
			"hint": pot.hint = true
			"redo": k.pot = _plan(s,r)
			"clear": k.pot = {}
			"finish":
				if pot.steps != 3:
					return ""
				if not pot.extra and int(k.jars.get(r,0)) < 2:
					s.notify("This finish needs two pinches in all.")
					return ""
				pot.extra = not pot.extra
				s.sound("pick")
			"plate":
				if pot.steps != 3:
					return ""
				var item := _item(s,pot)
				var issue := _issue(s,k,r,pot.extra)
				if issue != "" or not s.trade(COST[r],{item:1}):
					s.notify(issue if issue else "Need room for the finished plate. Your ingredients are still safe.")
					return ""
				k.jars[r] -= 1 + int(pot.extra)
				k.last = "%s is in your pack. %s would order it at the Tankard." % [Stock.title(item),GUEST[r]]
				k.pot = {}
				k.serial += 1
				s.craft.mastery[DISH[r]] = int(s.craft.mastery.get(DISH[r],0))+1
				s.craft.finished += 1
				s.craft.serial += 1
				s.award("cooking",10)
				s.sound("cook")
				s.notify(k.last)
				k.best[r] = maxi(int(k.best.get(r,0)),Stock.grade(item))
				return "page:table"
			_: return ""
	k.serial += 1
	return "page:table"
