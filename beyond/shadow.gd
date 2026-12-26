extends RefCounted
## Four optional echoes. Decisions survive retreat and pay only once when
## brought to Eldric after the spool is found. Existing saves need no migration.
const State = preload("res://core/state.gd")
const ECHOES := [
	{"title":"The empty table", "story":"A second Tankard stands in the mirror. A bowl is laid for someone who never came home. Harold's shadow asks what should fill it.", "a":"Leave the bowl for a guest", "b":"Keep it for the cook", "after_a":"Harold leaves a place for strangers. The cooks try their ideas.", "after_b":"Harold sits down with his cooks before service. Everyone eats.", "key_a":"quality", "key_b":"stamina", "amount_a":0.04, "amount_b":1.0, "effect_a":"+4 percentage points to meal quality chance", "effect_b":"+1 stamina recovery per second before haste"},
	{"title":"The wet garden", "story":"Lily's reflection carries water uphill to a garden with no plants. She offers you a seed and a lantern, but only one casts a shadow.", "a":"Give her the seed", "b":"Give her the lantern", "after_a":"Lily teaches children to save seed from the strongest plants.", "after_b":"Lily lights the path across the wet banks.", "key_a":"xp", "key_b":"speed", "amount_a":0.04, "amount_b":0.04, "effect_a":"+4% experience", "effect_b":"+4% movement speed"},
	{"title":"The watch at the door", "story":"An exhausted watchkeeper holds a door shut against a silent storm. The reflection of Marcus offers a shield. Another hand offers a road around it.", "a":"Hold the door together", "b":"Find the road around", "after_a":"The watch trains in pairs and takes turns resting.", "after_b":"The watch marks the paths where a patrol can withdraw.", "key_a":"guard", "key_b":"dodge", "amount_a":0.04, "amount_b":0.04, "effect_a":"+4 percentage points of guard", "effect_b":"+4% dodge stat"},
	{"title":"The hand at the window", "story":"The hand holding Eldric's thread is yours. In the glass, Haven is wounded but still standing. You can trace the wound or wrap the hand.", "a":"Trace the wound", "b":"Wrap the hand", "after_a":"Eldric and Elena teach Haven to recognize exposure early.", "after_b":"Eldric binds protective silver into the town's working clothes.", "key_a":"resistance", "key_b":"armor", "amount_a":0.05, "amount_b":1.0, "effect_a":"+5 percentage points of exposure resistance", "effect_b":"+1 armor"}
]

static func choices(s: State) -> Dictionary:
	var data: Variant = s.flags.beyond.get("shadow_echoes", {})
	return data if data is Dictionary else {}

static func available(s: State) -> bool:
	return s.mode == "dungeon" and s.place == "shadow" and s.flags.beyond.run.get("id","") == "shadow" and s.floor_no >= 1 and s.floor_no <= ECHOES.size() and s.near("shrine")

static func panel(s: State) -> Dictionary:
	var rows: Array = []
	var data := choices(s)
	var body := "Four echoes wait beside the shrines in the Shadow World. Each can be carried to Eldric after finding the spool. You can retreat and revisit missed echoes."
	var spool_found:bool=s.flags.beyond.finds.has("shadow")
	if spool_found:
		body = "The spool is accounted for. Share each memory beside Eldric in Haven. You can return to the shrines for any echoes you missed."
	if available(s):
		var n := s.floor_no - 1
		var echo: Dictionary = ECHOES[n]
		var saved: Dictionary = data.get(str(n), {})
		body = str(echo.story)
		if saved.is_empty():
			rows.append(s.row("shadow:choose:%d:a" % n, echo.a, "At home: " + str(echo.effect_a)))
			rows.append(s.row("shadow:choose:%d:b" % n, echo.b, "At home: " + str(echo.effect_b)))
			body += "\n\nChoose one. " + ("Take it to Eldric in Haven." if spool_found else "Take it to Eldric after you find the spool.") + " Existing stat caps still apply."
		else:
			body += "\n\nYou chose: " + str(echo[saved.choice])
		for index: int in ECHOES.size():
			if data.has(str(index)):
				rows.append(s.row("page:echo_record:%d" % index,ECHOES[index].title,"Read the memory"))
	else:
		for index: int in ECHOES.size():
			if not data.has(str(index)):
				continue
			var entry: Dictionary = data[str(index)]
			var echo: Dictionary = ECHOES[index]
			var delivered: bool = entry.get("delivered",false)
			var detail := str(echo["effect_"+str(entry.choice)]) + (" • shared" if delivered else " • waiting for Eldric")
			rows.append(s.row("page:echo_record:%d" % index,echo.title,detail))
			if not delivered and s.flags.beyond.finds.has("shadow") and s.mode in ["field","room"] and s.near("eldric"):
				rows.append(s.row("shadow:share:%d" % index,"Share " + str(echo.title),detail))
	rows.append(s.row("back","Back"))
	return {"title":"Echoes of Haven", "body":body, "rows":rows}

static func record(s: State, n: int) -> Dictionary:
	var data := choices(s)
	if n < 0 or n >= ECHOES.size() or not data.has(str(n)):
		return panel(s)
	var echo: Dictionary = ECHOES[n]
	var entry: Dictionary = data[str(n)]
	var choice: String = entry.choice
	var body: String = echo.story + "\n\nYou chose: " + str(echo[choice])
	if entry.get("delivered", false):
		body += "\n\n" + str(echo["after_"+choice]) + "\n" + str(echo["effect_"+choice])
	elif s.flags.beyond.finds.has("shadow"):
		body += "\n\nBring this memory to Eldric in Haven. Choose Share beside him in Echoes of Haven."
	else:
		body += "\n\nFind the spool and bring this memory to Eldric in Haven."
	return {"title":echo.title, "body":body, "rows":[s.row("back","Back")]}

static func act(s: State, action: String) -> String:
	var bits := action.split(":")
	if bits.size() < 3 or not bits[2].is_valid_int():
		return ""
	var n := int(bits[2])
	if n < 0 or n >= ECHOES.size():
		return ""
	var data := choices(s)
	var key := str(n)
	if bits[1] == "choose" and bits.size() == 4 and bits[3] in ["a","b"]:
		if not available(s) or s.floor_no != n + 1 or data.has(key):
			return ""
		# Create only on mutation so old saves and read-only panels remain unchanged.
		if not s.flags.beyond.has("shadow_echoes"):
			s.flags.beyond.shadow_echoes = {}
		s.flags.beyond.shadow_echoes[key] = {"choice":bits[3], "delivered":false}
		s.sound("mark")
		s.notify("Echo remembered. Bring it to Eldric after finding the spool.")
		return "page:echoes"
	if bits[1] == "share" and bits.size() == 3:
		if not data.has(key) or not s.flags.beyond.finds.has("shadow") or s.mode not in ["field","room"] or not s.near("eldric"):
			return ""
		var entry: Dictionary = data[key]
		if entry.get("delivered",false) or entry.get("choice","") not in ["a","b"]:
			return ""
		var echo: Dictionary = ECHOES[n]
		var option: String = entry.choice
		var benefit: String = echo["key_"+option]
		var amount: float = echo["amount_"+option]
		entry.delivered = true
		s.flags.beyond.benefits[benefit] = float(s.flags.beyond.benefits.get(benefit,0.0)) + amount
		s.sound("quest")
		s.notify(str(echo["effect_"+option]))
		return "page:echo_record:%d" % n
	return ""
