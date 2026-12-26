extends RefCounted

# World coordinates index whole columns. Layer is an attribute of the block,
# not its array index. A freestanding stove needs no floor under it.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Book = preload("res://craft/book.gd")
const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const DIRECTIONS := ["+X", "+Y", "−X", "−Y"]
const RADIUS := 16.0
const REACH := 6.0
const FIELD_KIT := ["campfire", "bridge", "lantern", "floor", "flag"]
const SPAN := 3
const REINFORCED := 7
const BRICKS := int(Book.RECIPES.fired_brick.count)
const WASHES := {
	"sage":["Sage green", "herb", Color("4f9580")],
	"rose":["Rosehip red", "berry", Color("a3334e")],
	"chalk":["Chalk white", "stone", Color("f3e4c4")]
}

# The material receipt is also the work in progress. Removing the wall or
# undoing its placement already returns exactly these quantities.
static func brick_count(s: State, p: Vector2i) -> int:
	var bill: Dictionary = s.craft.get("paid",{}).get(p,{}).get("wall",{})
	return clampi(int(bill.get("fired_brick",0)),0,BRICKS) if bill.has("mortar") else -1

static func wash(s: State, p: Vector2i) -> String:
	var color := str(s.craft.get("wall_paint",{}).get(p,""))
	return color if color in WASHES else ""

static func course_size(laid: int) -> int:
	# Alternate three stretchers with two stretchers between end headers.
	var index := laid % 7
	return (3 if index < 3 else 7) - index

static func finish_wall(s: State, p: Vector2i, cmd: String, token: int) -> void:
	if s.mode != "field" or s.pos.distance_to(Vector2(p)) > 2.1 or "wall" not in s.blocks.get(p,[]):
		s.notify("Stand beside your wall first.")
		return
	if token != s.craft.serial:
		s.notify("Check the wall again.")
		return
	var laid := brick_count(s,p)
	var bill := {}
	var note := ""
	if cmd == "bed" and laid < 0:
		bill = {"mortar":1}
		note = "Mortar spread. Lay the first brick."
	elif cmd in ["brick","course","finish"] and laid >= 0 and laid < BRICKS:
		var count := 1
		if cmd == "course":
			count = course_size(laid)
		elif cmd == "finish":
			count = BRICKS - laid
		bill = {"fired_brick":count}
		note = "Brickwork complete. Choose a paint or keep the red brick." if laid+count == BRICKS else "%d of %d bricks laid." % [laid+count, BRICKS]
	elif cmd in WASHES and laid == BRICKS and wash(s,p) != cmd:
		bill = {WASHES[cmd][1]:1}
		note = "Painted both sides in %s." % str(WASHES[cmd][0]).to_lower()
	else:
		return
	var issue := Stock.change(s.bag,bill,{},Stock.CAPACITY,false)
	if issue != "" or not s.trade(bill,{}):
		s.notify(issue if issue != "" else "Check your pack.")
		return
	if cmd in WASHES:
		# Pigment soaks into the bricks. It is never refunded as fresh food.
		s.craft.get_or_add("wall_paint",{})[p] = cmd
	else:
		var receipt: Dictionary = s.craft.paid.get_or_add(p,{}).get_or_add("wall",{})
		add_bill(receipt,bill)
	s.craft.serial += 1
	s.sound("pour" if cmd in WASHES or cmd == "bed" else "place")
	s.notify(note)

static func layer(id: String) -> int:
	return int(Book.BLOCKS[id][0]) if Book.BLOCKS.has(id) else -1

static func obstructs(stack: Array) -> bool:
	for id: String in stack:
		if id == "iron_beam" and "door" in stack:
			continue
		if Book.BLOCKS.has(id) and bool(Book.BLOCKS[id][2]):
			return true
	return false

static func cost(s: State, id: String) -> Dictionary:
	var bill: Dictionary = Book.BLOCKS[id][1].duplicate()
	var discount := clampf(s.mod("build"), 0.0, 0.5)
	for key: String in bill:
		bill[key] = maxi(1, ceili(float(bill[key]) * (1.0 - discount)))
	return bill

static func add_bill(bill: Dictionary, expense: Dictionary) -> void:
	for item: String in expense:
		bill[item] = int(bill.get(item, 0)) + int(expense[item])

static func price(s: State, additions: Dictionary) -> Dictionary:
	var bill: Dictionary = {}
	for column: Array in additions.values():
		for id: String in column:
			add_bill(bill, cost(s, id))
	return bill

static func rotated(offset: Vector2i, turn: int) -> Vector2i:
	for i: int in range(turn % 4):
		offset = Vector2i(-offset.y, offset.x)
	return offset

static func footprint(s: State, p: Vector2i, id: String) -> Dictionary:
	if id == "remove":
		return {p:[]}
	if id != "blueprint":
		return {p:[id]} if Book.BLOCKS.has(id) else {}
	var rows: Dictionary = {}
	for offset: Vector2i in s.craft.prints:
		rows[p + rotated(offset, s.craft.turn)] = s.craft.prints[offset].duplicate()
	return rows

static func capture(s: State) -> bool:
	if s.mode != "field":
		s.notify("Stand in your building to copy its plan.")
		return false
	var center := Vector2i(s.pos.round())
	var plan: Dictionary = {}
	var facing: Dictionary = {}
	for x: int in range(-2, 3):
		for y: int in range(-2, 3):
			var offset := Vector2i(x, y)
			var p := center + offset
			var ids: Array = s.blocks.get(p, []).duplicate()
			ids.erase("flag")
			if ids.is_empty():
				continue
			plan[offset] = ids
			facing[offset] = int(s.craft.rot.get(p, 0))
	if plan.is_empty():
		s.notify("No building pieces in the 5 × 5 area around you.")
		return false
	if not stable(s, plan, plan, true):
		s.notify("Include the supports in the 5 × 5 area, or leave out that roof.")
		return false
	s.craft.prints = plan
	s.craft.print_rot = facing
	s.craft.turn = 0
	s.notify("Copied %d tiles. Stock, crops and residents stay here." % plan.size())
	return true

static func flag_points(s: State) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for p: Vector2i in s.blocks:
		if "flag" in s.blocks[p]:
			result.append(p)
	return result

static func claimed(p: Vector2i, flags: Array[Vector2i]) -> bool:
	if p.length() <= RADIUS:
		return true
	for f: Vector2i in flags:
		if f.distance_to(p) <= RADIUS:
			return true
	return false

# A roof may extend along other roof pieces, but the chain must end at a
# grounded post. A ring with no post never counts as support.
static func supported(blocks: Dictionary, p: Vector2i) -> bool:
	var queue: Array[Vector2i] = [p]
	var distance := {p:0}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		var column: Array = blocks.get(here, [])
		if "wall" in column or "door" in column:
			if int(distance[here]) <= SPAN or "iron_beam" in column:
				return true
		if int(distance[here]) >= REINFORCED:
			continue
		for dir: Vector2i in DIRS:
			var step := here + dir
			if not distance.has(step) and "roof" in blocks.get(step, []):
				queue.append(step)
				distance[step] = int(distance[here]) + 1
	return false

static func on_bank(s: State, blocks: Dictionary, p: Vector2i) -> bool:
	var queue: Array[Vector2i] = [p]
	var seen := {p:true}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		for dir: Vector2i in DIRS:
			var step := here + dir
			if seen.has(step):
				continue
			seen[step] = true
			if "bridge" in blocks.get(step, []):
				queue.append(step)
				continue
			var tile := s.tile(step)
			if not tile.get("solid", true) and tile.get("ground", "") != "water":
				return true
	return false

static func stable(s: State, blocks: Dictionary, check: Dictionary, copying: bool = false) -> bool:
	for p: Vector2i in check:
		var ids: Array = blocks.get(p, [])
		if "iron_beam" in ids and "wall" not in ids and "door" not in ids:
			return false
		if "roof" in ids and not supported(blocks, p):
			return false
		if not copying and "bridge" in ids and not on_bank(s, blocks, p):
			return false
	return true

static func _site(s: State, p: Vector2i, ids: Array, flags: Array[Vector2i], blocks: Dictionary) -> String:
	if s.pos.distance_to(Vector2(p)) > REACH:
		return "Move closer. Build within 6 tiles."
	var tile := s.tile(p)
	# Aven needs a clear route, but paving the old garden crossings leaves
	# them passable. Keep walls and all other work off the protected lane.
	var garden_path:bool=s.mode=="field" and s.flags.get("northgate_life",false) and ids==["floor"] and p in [
		Vector2i(-5,-3),Vector2i(-4,-3),Vector2i(-1,0),Vector2i(2,0),Vector2i(3,0)]
	if tile.is_empty() or (bool(tile.get("protected", false)) and not garden_path):
		return "Keep roads, landmarks and paths clear."
	if int(tile.get("region", 0)) > s.unlocked:
		return "Open this region first."
	var water: bool = tile.get("ground", "") == "water"
	if tile.get("ground", "") == "hazard":
		return "Find safe ground."
	if bool(tile.get("solid", false)) and not water or tile.get("object", "") != "":
		return "Find a clear tile."
	var column: Array = s.blocks.get(p, []).duplicate()
	for id: String in ids:
		if not Book.BLOCKS.has(id):
			return "Unknown building piece."
		if id == "flag":
			if flags.size() >= 3:
				return "All three settlement flags are in use."
			if p.length() <= 32.0 or claimed(p, flags):
				return "Found a settlement more than 32 tiles from Haven and other flags."
			for flag: Vector2i in flags:
				if p.distance_to(flag) <= 32.0:
					return "Keep over 32 tiles between flags."
		elif id not in FIELD_KIT and not claimed(p, flags):
			return "Build within 16 tiles of Haven or a flag. Field gear works here."
		if (id == "bridge") != water:
			return "Only bridges span water." if water else "Place a bridge on water."
		if not column.is_empty() and layer(id) <= layer(column.back()):
			return "Remove the top piece first."
		if "garden" in column and id != "roof":
			return "Leave space for the crop."
		column.append(id)
	if obstructs(column) and not obstructs(s.blocks.get(p, [])):
		if _occupied(s, p) or s.blocked(p):
			return "That space is occupied."
	blocks[p] = column
	return ""

# Match the square footprint used by combat/space.gd, including corners.
static func _occupied(s: State, p: Vector2i) -> bool:
	var delta := (s.pos - Vector2(p)).abs()
	if maxf(delta.x, delta.y) <= 0.725:
		return true
	for mob: Dictionary in s.battle.get("mobs", []):
		if mob.hp > 0.0 and Vector2(mob.p).distance_squared_to(Vector2(p)) < 1.1:
			return true
	if not s.companion.is_empty() and s.battle.has("companion"):
		return Vector2(s.battle.companion).distance_squared_to(Vector2(p)) < 1.1
	return false

# Keep a route beyond the edited area even when the pack has no room for
# salvage. Search ends on the first clear exit. Doors and bridges stay open.
static func _exit(s: State, changed: Dictionary) -> bool:
	var origin := Vector2i(s.pos.round())
	var seen := {origin:true}
	var frontier: Array[Vector2i] = [origin]
	while not frontier.is_empty():
		var here: Vector2i = frontier.pop_back()
		if here.distance_squared_to(origin) > 49:
			return true
		for dir: Vector2i in DIRS:
			var next := here + dir
			if seen.has(next):
				continue
			seen[next] = true
			if changed.get(next, false) or s.blocked(next):
				continue
			frontier.append(next)
	return false

static func _trapped(s: State, changed: Dictionary) -> bool:
	return not changed.is_empty() and not _exit(s, changed) and _exit(s, {})

static func _can_take(s: State, p: Vector2i, id: String) -> String:
	if s.pos.distance_to(Vector2(p)) > REACH:
		return "Move closer. Build within 6 tiles."
	match id:
		"flag":
			return "Settled land belongs to its residents. The flag stays."
		"garden":
			if int(s.craft.plots.get(p, {}).get("stage", 0)) > 0:
				return "Harvest the crop first."
		"coop":
			var hen: Dictionary = s.craft.hens.get(p, {})
			if hen.get("fed", false) or int(hen.get("eggs", 0)) > 0:
				return "Collect the eggs first."
		"bridge":
			if _occupied(s, p):
				return "Clear the bridge first."
		"chest":
			if not s.craft.chests.get(p, {}).is_empty():
				return "Empty the chest first."
		"brew", "furnace":
			if s.craft.jobs.has(p):
				return "Collect or cancel the current batch first."
	return ""

# Remove only complete top pieces. Reject a removal that would leave a
# dependent roof or bridge suspended. Salvage never recalculates a discount.
static func removal(s: State, parts: Dictionary, commit: bool) -> String:
	var blocks := s.blocks.duplicate()
	var refund: Dictionary = {}
	for p: Vector2i in parts:
		var stack: Array = blocks.get(p, []).duplicate()
		var items: Array = parts[p].duplicate()
		items.reverse()
		for id: String in items:
			if stack.is_empty() or stack.pop_back() != id:
				return "Remove the newer pieces first."
			var reason := _can_take(s, p, id)
			if not reason.is_empty():
				return reason
			add_bill(refund, s.craft.paid.get(p, {}).get(id, {}))
		if stack.is_empty():
			blocks.erase(p)
		else:
			blocks[p] = stack
	# Only bridge components touching a removed plank and roofs within the
	# maximum support span can lose support. Avoid rechecking distant towns.
	var affected: Dictionary = {}
	var missing: Dictionary = {}
	for p: Vector2i in parts:
		if "bridge" in parts[p]:
			missing[p] = true
			for dir: Vector2i in DIRS:
				if "bridge" in blocks.get(p + dir, []):
					affected[p + dir] = true
		if "roof" in parts[p]:
			for y: int in range(-REINFORCED, REINFORCED + 1):
				var left := REINFORCED - absi(y)
				for x: int in range(-left, left + 1):
					var cell := p + Vector2i(x,y)
					if "roof" in blocks.get(cell, []):
						affected[cell] = true
	if _trapped(s, missing):
		return "Reach the bank before removing that bridge."
	if not stable(s, blocks, affected):
		return "That supports a roof or bridge. Take the outer pieces down first."
	var issue := Stock.change(s.bag, {}, refund, Stock.CAPACITY, false)
	if not issue.is_empty() or not commit:
		return issue
	if not s.trade({}, refund):
		return "Make space for the returned materials."
	s.blocks.assign(blocks)
	for p: Vector2i in parts:
		for id: String in parts[p]:
			if s.craft.paid.has(p):
				s.craft.paid[p].erase(id)
				if s.craft.paid[p].is_empty():
					s.craft.paid.erase(p)
			if layer(id) == 1:
				s.craft.rot.erase(p)
			match id:
				"wall": s.craft.get("wall_paint",{}).erase(p)
				"garden": s.craft.plots.erase(p)
				"coop": s.craft.hens.erase(p)
				"chest": s.craft.chests.erase(p)
				"hopper": s.craft.hoppers.erase(p)
	s.sound("remove")
	s.notify("Recovered " + Stock.list(refund))
	return ""

static func check(s: State, p: Vector2i, id: String, commit: bool = false) -> String:
	if s.mode != "field":
		return "Build in the overworld."
	if id == "remove":
		if not s.blocks.has(p):
			return "Select the top of a built tile."
		var err := removal(s, {p:[s.blocks[p].back()]}, commit)
		if commit and err.is_empty():
			# Earlier placements at this location can no longer be undone by ID.
			for index: int in range(s.craft.history.size() - 1, -1, -1):
				if s.craft.history[index].has(p):
					s.craft.history.remove_at(index)
		return err
	var additions := footprint(s, p, id)
	if additions.is_empty():
		return "Copy a building plan first."
	var blocks := s.blocks.duplicate()
	var flags := flag_points(s)
	var obstacles: Dictionary = {}
	for cell: Vector2i in additions:
		var conflict := _site(s, cell, additions[cell], flags, blocks)
		if not conflict.is_empty():
			return conflict
		if obstructs(blocks[cell]) and not obstructs(s.blocks.get(cell, [])):
			obstacles[cell] = true
	if _trapped(s, obstacles):
		return "Leave a way out. Try a doorway."
	if not stable(s, blocks, additions):
		return "Use a wall or door beneath a beam or roof. Start bridges at a bank."
	var bill := price(s, additions)
	var issue := Stock.change(s.bag, bill, {}, Stock.CAPACITY, false)
	if not issue.is_empty() or not commit:
		return issue
	if not s.trade(bill, {}):
		return "The material cost changed. Check your pack."
	s.blocks.assign(blocks)
	for cell: Vector2i in additions:
		if not s.craft.paid.has(cell):
			s.craft.paid[cell] = {}
		for piece: String in additions[cell]:
			s.craft.paid[cell][piece] = cost(s, piece)
			if layer(piece) == 1:
				var offset := rotated(cell - p, 4 - int(s.craft.turn))
				var basis := int(s.craft.print_rot.get(offset, 0)) if id == "blueprint" else 0
				s.craft.rot[cell] = (basis + int(s.craft.turn)) % 4
			match piece:
				"garden": s.craft.plots[cell] = {"stage":0, "wet":false}
				"coop": s.craft.hens[cell] = {"fed":false, "eggs":0, "name":"Pip %d" % s.craft.next_hen}
				"hopper": s.craft.hoppers[cell] = true
				"chest": s.craft.chests[cell] = {}
			if piece == "coop":
				s.craft.next_hen += 1
	if id != "flag":
		s.craft.history.append(additions)
		if s.craft.history.size() > 10:
			s.craft.history.pop_front()
	s.sound("place")
	s.notify("Raised " + Stock.title(id) + "  ·  " + Stock.list(bill))
	return ""

static func undo(s: State) -> bool:
	if s.mode != "field" or s.craft.history.is_empty():
		s.notify("No recent placement here.")
		return false
	var err := removal(s, s.craft.history.back(), true)
	if not err.is_empty():
		s.notify(err)
		return false
	s.craft.history.pop_back()
	return true
