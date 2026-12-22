extends RefCounted
## Optional expeditions below the five authored Old Mines floors. State is
## plain data. The session owns the physical trip and ordinary floor checks.
const State = preload("res://core/state.gd")
const World = preload("res://world/world.gd")
const Stock = preload("res://craft/stock.gd")
const Social = preload("res://community/social.gd")
const Cargo = preload("res://depths/cargo.gd")
const Lamp = preload("res://depths/lamp.gd")
const SERVICE := ["", "Rotwood","Ashlands","Drowned Depths","Bone Wastes","Void"]

var lamp := Lamp.new()

func start(s: State) -> void:
	if not s.flags.has("depths"):
		s.flags["depths"] = _initial()
	else:
		s.flags.depths.merge(_initial(),false)

func _initial() -> Dictionary:
	return {"highest":5,"found":{},"hauls":{},"restored":{},"verdict":"","proof":{},"sent":{},"kit":"","begin":0}

func _landing(s: State) -> bool:
	return s.unlocked >= 1 and s.mode == "field" and s.near("dungeon0")

func _shaft(s: State) -> bool:
	return s.mode == "dungeon" and s.place == "strata" and s.floor_no >= 6 and s.floor_no <= 120

func _counter(s: State) -> bool:
	return _landing(s) or (_shaft(s) and s.floor_no % 5 == 0 and s.near("stairs"))

func allowed(s: State, n: int) -> bool:
	if n < 6 or n > 116 or n % 5 != 1 or not _landing(s):
		return false
	var highest := int(s.flags.get("depths",{}).get("highest",5))
	return n <= highest + 1 and s.unlocked >= World.strata_region(n)

func status(s: State) -> String:
	return World.strata_name(s.floor_no) if _shaft(s) else ""

func bonus(s: State, key: String) -> float:
	if not s.flags.has("depths"):
		return 0.0
	var d: Dictionary = s.flags.depths
	if not d.has("kit"):
		return 0.0
	var effect := 0.0
	if _shaft(s) and Cargo.KITS.has(d.kit) and s.floor_no >= d.begin and s.floor_no < d.begin + 5:
		effect += float(Cargo.KITS[d.kit][3].get(key,0))
	for seam: int in d.restored:
		if Cargo.RESTORE.has(seam) and Cargo.RESTORE[seam][2] == key:
			effect += float(Cargo.RESTORE[seam][3])
	if d.verdict in Cargo.VERDICTS and Cargo.VERDICTS[d.verdict][3] == key:
		effect += float(Cargo.VERDICTS[d.verdict][4])
	return effect

func inspect(s: State, a: Dictionary) -> String:
	if not _shaft(s) or a.get("kind","") != "ledger" or not s.near("ledger"):
		return ""
	start(s)
	var d: Dictionary = s.flags.depths
	var n := s.floor_no
	if not d.found.has(n):
		d.found[n] = World.strata_text(n)
		var witness := World.strata_region(n)
		var first := n - posmod(n-1,5)
		var gathered := 0
		for f: int in range(first,first+5):
			if d.found.has(f):
				gathered += 1
		if gathered >= 3 and not d.proof.has(witness):
			d.proof[witness] = true
			s.notify("Three records agree. Nell can vouch for " + World.strata_name(n) + ".")
			s.sound("quest")
		else:
			s.sound("pick")
		s.award("exploration",5)
	return "go:mines:ledger:%d" % n

func finish(s: State) -> String:
	if not _shaft(s) or not s.near("stairs") or not Cargo.CASES.has(s.floor_no):
		return ""
	start(s)
	var d: Dictionary = s.flags.depths
	var n := s.floor_no
	if n > int(d.highest) + 5 or World.strata_region(n) > s.unlocked:
		return ""
	if not d.hauls.has(n):
		d.hauls[n] = "sealed"
		d.highest = maxi(d.highest,n)
		s.award("mining",45)
		s.sound("quest")
		s.notify("Hoist repaired. The crew will hold this crate for you.")
	return "go:mines:hold:%d" % n

func _credited(d: Dictionary, stop: int) -> int:
	var votes := 0
	for n: int in range(stop-4,stop+1):
		if n in d.found:
			votes += 1
	return votes

func _label(n: int) -> String:
	return "%d–%d   ·   %s" % [n-4,n,World.strata_name(n)]

func _routes(s: State,d: Dictionary,rows: Array) -> void:
	if d.highest < 120:
		var n := int(d.highest) + 1
		if allowed(s,n):
			rows.append(s.row("page:kit:%d" % n,"Descend to " + _label(n+4),"The next five floors. A hoist waits at the last one.","lantern"))
		else:
			rows.append(s.row("go:story:journal","Hoist locked   ·   " + _label(n+4),
				"Open the road to %s to release this cable." % SERVICE[World.strata_region(n)],"key"))
	if d.highest >= 10:
		rows.append(s.row("page:repeat","Take a working hoist","Revisit cleared floors. Extract ore or recover missing records.","gear"))

func _lift(s: State,d: Dictionary,rows: Array) -> String:
	if not _landing(s):
		rows.append(s.row("close","Back to the road"))
		return "Reach the Old Mines in Haven after defeating the Harvest Horror."
	rows.append(s.row("do:enter:dungeon0","Visit the fifth floor","The Ancient Spirit waits beyond the old workings.","book"))
	_routes(s,d,rows)
	var held := 0
	for n: int in d.hauls:
		if d.hauls[n] == "sealed":
			held += 1
	if _homecoming(d):
		rows.append(s.row("page:letter","A letter under the latch","A note from the lamp tower.","journal"))
	if d.highest == 120:
		rows.append(s.row("page:council","Nell’s hearing","The record is ready. %d of 5 witness statements."%d.proof.size(),"journal"))
	rows.append(s.row("page:manifest","Haven’s freight office","%d waiting   ·   %d of 5 projects repaired"%[held,d.restored.size()],"chest"))
	rows.append(s.row("page:archive","Nell’s shift book","%d of 115 fragments   ·   %d of 5 witnesses"%[d.found.size(),d.proof.size()],"journal"))
	var body := "Nell, the lamplighter, lays a bundle of frayed pay slips across your palm. “My brother worked twelve years for the pit. They say he owes them for the pleasure.”"
	if d.highest > 5:
		body = "Cable working to floor %d. One crate per new landing. Two crates from the same seam rebuild a project in Haven." % d.highest
	body += "\n\nLook for a record on every floor. Three from the same five floors confirm a witness. Retreat keeps your finds and resets the lift."
	return body

func _hold(s: State,d: Dictionary,rows: Array,n: int) -> Dictionary:
	var entry: Array = Cargo.CASES[n]
	var seam := World.strata_region(n)
	var job: Array = Cargo.RESTORE[seam]
	var done: bool = d.restored.has(seam)
	var label := Stock.list(entry[3])
	var state: String = d.hauls[n]
	var body: String = entry[1]
	if state == "sealed":
		body += "\n\n%s   ·   %s"%[entry[2],label]
		if not done:
			rows.append(s.row("share:%d"%n,"Send to Haven   ·   " + job[0],"%d/2 sent   ·   %s   ·   +25 friendship with %s"%[d.sent.get(seam,0),job[4],str(job[1]).capitalize()],"town"))
		rows.append(s.row("keep:%d"%n,"Take the supplies",label,"bag"))
		body += "\nChoose when ready. Sealed crates wait at the freight office."
	elif state == "kept":
		body += "\n\nYou collected " + label + "."
		if not done and _landing(s):
			rows.append(s.row("refund:%d"%n,"Replace the crate for " + job[0],"Pay " + label + " from your bag.","town"))
	else:
		body += "\n\nSent to " + job[0] + ". " + (str(job[5]) if done else "One more shipment will finish the work.")
	if _shaft(s):
		rows.append(s.row("do:exit","Ride the hoist up","Return to the Old Mines entrance. Any sealed cargo stays with the clerk.","return"))
		rows.append(s.row("close","Keep exploring this floor"))
	else:
		rows.append(s.row("back","Return to the freight office"))
	return {"title":"%d   ·   %s" % [n,entry[0]],"body":body,"rows":rows}

func _manifest(s: State,d: Dictionary,rows: Array) -> String:
	for seam: int in Cargo.RESTORE:
		var job: Array = Cargo.RESTORE[seam]
		rows.append(s.row("page:project:%d"%seam,job[0],"%d/2   ·   %s"%[d.sent.get(seam,0),job[4]],"town"))
	return "Every restored workshop benefits you permanently. Send any two crates from that seam. If you took the contents, replace them from your pack."

func _project(s: State,d: Dictionary,rows: Array,seam: int) -> String:
	for n: int in Cargo.CASES:
		if World.strata_region(n) != seam or not d.hauls.has(n):
			continue
		var cargo: Array = Cargo.CASES[n]
		rows.append(s.row("page:hold:%d"%n,"%d   ·   %s   ·   %s" % [n,cargo[0],str(d.hauls[n]).capitalize()],Stock.list(cargo[3]),"chest"))
	rows.append(s.row("back","Other projects"))
	var job: Array = Cargo.RESTORE[seam]
	var body: String = "%s   ·   %s\n\n%s"%[World.strata_name(mini(120,seam*25)),str(job[1]).capitalize(),job[4]]
	body += "\n\n" + (str(job[5]) if d.restored.has(seam) else "%d of 2 crates delivered." % d.sent.get(seam,0))
	return body

func _homecoming(d: Dictionary) -> bool:
	return d.found.size() == 115 and d.restored.size() == 5 and d.verdict != ""

func _letter(d: Dictionary) -> String:
	var closing: String = {
		"charter":"Bess put my name on the office door. I rubbed it out and wrote everyone’s.",
		"table":"The sisters called the pig Nell. They’re already saving for a second one. I hope you’re ready.",
		"watch":"Yesterday someone rang the rescue bell for a cat. It took four of us to get him down. Nobody complained."
	}[d.verdict]
	return "You left the light on. I could see it through the bottom of the pit. From there it looked about the size of a seed.\n\n" + closing + "\n\nSome evenings I take the long way home so I can count the windows twice. Harold always lights his last. There are two hundred and six now, counting yours.\n\nNell"

func _council(s: State,d: Dictionary,rows: Array,confirmation: String) -> String:
	if d.verdict in Cargo.VERDICTS:
		var result: Array = Cargo.VERDICTS[d.verdict]
		rows.append(s.row("back","Leave the hearing"))
		return "%s\n\n%s\n\n%s" % [result[0],result[1],result[2]]
	if d.highest < 120:
		rows.append(s.row("back","Return"))
		return "The vault is beneath the last landing."
	if confirmation in Cargo.VERDICTS:
		var choice: Array = Cargo.VERDICTS[confirmation]
		rows.append(s.row("pledge:" + confirmation,"Sign the order",choice[2],"journal"))
		rows.append(s.row("back","Reconsider"))
		return "“%s,” you tell Nell.\n\nThis decision is permanent." % choice[0]
	for action: String in Cargo.VERDICTS:
		if action == "charter" and d.proof.size() < 5:
			continue
		var choice: Array = Cargo.VERDICTS[action]
		rows.append(s.row("page:confirm:"+action,choice[0],choice[2]))
	rows.append(s.row("back","Give me time"))
	var body := "A locked drawer gives up twenty years of missing wages. Nell wants to repay the families. The rescue team has been working with borrowed rope."
	if d.proof.size() == 5:
		body += "\n\nFive voices, one from each seam, have sworn to the theft. The crews can claim the pit."
	else:
		body += "\n\nWith evidence from all five seams you can demand ownership for the crews. Gather three records from one five-floor trip in each seam. %d of 5 ready." % d.proof.size()
	return body

func panel(s: State, page: String) -> Dictionary:
	var d: Dictionary = s.flags.depths if s.flags.has("depths") else _initial()
	var section := page.get_slice(":",0)
	var value := page.get_slice(":",1)
	var n := int(value)
	var title := "The Old Mines"
	var body := ""
	var rows: Array = []
	match section:
		"lift":
			body = _lift(s,d,rows)
		"kit":
			if allowed(s,n):
				title = _label(n+4)
				body = "Choose one tool for these five floors. Hang it back up when you leave.\n\nBreak ore in narrow tunnels for shortcuts. The ledger symbol on your map marks Nell’s papers."
				for id: String in Cargo.KITS:
					var gear: Array = Cargo.KITS[id]
					rows.append(s.row("lower:%d:%s" % [n,id], gear[0],gear[1],gear[2]))
		"repeat":
			title = "Working hoists"
			body = "You can return to any seam you have opened. Completed shrines stay lit, and mined ore grows back in two days."
			for stop: int in Cargo.CASES:
				if d.hauls.has(stop):
					rows.append(s.row("page:kit:%d"%(stop-4),_label(stop),"%d of 5 records   ·   Crate %s"%[_credited(d,stop),d.hauls[stop]],"lantern"))
		"ledger":
			if d.found.has(n):
				title = "Shift record   ·   %d" % n
				var stop := n + posmod(-n,5)
				var witness := "Witness secured" if d.proof.has(World.strata_region(n)) else "Three matching records secure a witness"
				body = "%s\n\n%s\n\n%d of 5   ·   %s" % [_label(stop),d.found[n],_credited(d,stop),witness]
				rows.append(s.row("back" if _landing(s) else "close","Fold the record"))
		"archive":
			title = "Nell’s shift book"
			body = "Each set of five fragments reconstructs a shift. Find the labelled crate on each floor to fill a gap."
			for stop: int in Cargo.CASES:
				var count := _credited(d,stop)
				if count == 0 and stop > d.highest:
					continue
				var proof := "   ·   Witness ready" if d.proof.has(World.strata_region(stop)) else ""
				rows.append(s.row("page:shift:%d"%stop,_label(stop),"%d/5 records%s"%[count,proof],"journal"))
		"shift":
			if Cargo.CASES.has(n):
				title = _label(n)
				for f: int in range(n-4,n+1):
					body += "%d   ·   %s\n\n" % [f,d.found.get(f,"Record missing")]
		"hold":
			if Cargo.CASES.has(n) and d.hauls.has(n):
				return _hold(s,d,rows,n)
		"manifest":
			title = "Freight office"
			body = _manifest(s,d,rows)
		"project":
			if Cargo.RESTORE.has(n):
				title = Cargo.RESTORE[n][0]
				body = _project(s,d,rows,n)
		"letter":
			if _homecoming(d):
				title = "The last light"
				body = _letter(d)
		"council","confirm":
			title = "Nell’s hearing"
			body = _council(s,d,rows,value)
	if rows.is_empty():
		rows.append(s.row("back","Return"))
	var result := {"title":title,"body":body,"rows":rows}
	if section in ["lift","ledger","council","confirm","archive","kit","letter"]:
		result.sigil = lamp.get_lamp(d.proof.size())
	elif section == "project" and Cargo.RESTORE.has(n):
		result.portrait = Cargo.RESTORE[n][1]
	return result

func _process_cargo(s: State,d: Dictionary,command: String,n: int) -> String:
	if not _counter(s) or not Cargo.CASES.has(n) or not d.hauls.has(n) or (_shaft(s) and n != s.floor_no):
		return ""
	var seam := World.strata_region(n)
	var job: Array = Cargo.RESTORE[seam]
	var stock: Dictionary = Cargo.CASES[n][3]
	var state: String = d.hauls[n]
	if command == "keep":
		if state != "sealed":
			return ""
		if not s.trade({},stock):
			s.notify("No room. The crate is safe at the freight office.")
			return ""
		d.hauls[n] = "kept"
		s.sound("loot")
		s.notify("Collected " + Stock.list(stock))
	else:
		if d.restored.has(seam):
			return ""
		if command == "share" and state != "sealed":
			return ""
		if command == "refund":
			if state != "kept" or not _landing(s):
				return ""
			if not s.trade(stock,{}):
				s.notify("To replace this crate, bring " + Stock.list(stock) + ".")
				return ""
		d.hauls[n] = "sent"
		d.sent[seam] = int(d.sent.get(seam,0)) + 1
		if d.sent[seam] == 2:
			d.restored[seam] = true
			s.notify(job[0] + " restored. " + job[4])
			s.sound("quest")
		else:
			s.notify("Delivered one crate to " + job[0] + ".")
			s.sound("coin")
		Social.reward(s,job[1],25)
		s.award("social",20)
	return ""

func act(s: State, action: String) -> String:
	if not s.flags.has("depths"):
		if not _landing(s):
			return ""
		start(s)
	var d: Dictionary = s.flags.depths
	var command := action.get_slice(":",0)
	var value := action.get_slice(":",1)
	match command:
		"lower":
			var n := int(value)
			var gear := action.get_slice(":",2)
			if not allowed(s,n) or not Cargo.KITS.has(gear):
				return ""
			d.begin = n
			d.kit = gear
			return "do:depth:%d" % n
		"keep","share","refund":
			return _process_cargo(s,d,command,int(value))
		"pledge":
			if not _landing(s) or d.highest != 120 or not Cargo.VERDICTS.has(value) or d.verdict != "":
				return ""
			if value == "charter" and d.proof.size() < 5:
				s.notify("Find evidence for all five crews first.")
				return ""
			d.verdict = value
			s.award("social",80)
			s.sound("quest")
			return "page:council"
	return ""
