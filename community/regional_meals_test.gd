extends SceneTree
## Real social commands and disk saves in a randomly named isolated directory.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Tavern = preload("res://community/tavern.gd")
const Stock = preload("res://craft/stock.gd")
const Market = preload("res://community/market.gd")
var game := Session.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("REGIONAL MEALS FAIL ", label)

func row(label: String) -> Dictionary:
	for entry: Dictionary in game.social.panel(game.s,"pennants").rows:
		if entry.label == label:
			return entry
	return {}

func cleanup(folder: String) -> void:
	var dir := DirAccess.open("user://" + folder)
	if dir:
		dir.list_dir_begin()
		var name := dir.get_next()
		while name != "":
			if not dir.current_is_dir():
				dir.remove(name)
			name = dir.get_next()
		dir.list_dir_end()
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + folder))

func _initialize() -> void:
	for base: String in Tavern.SIGNATURES:
		for grade: int in 5:
			for choice: String in ["supper","travel"]:
				game.begin(1,919,0)
				game.enter("tavern")
				var s = game.s
				var meal := base if grade == 0 else base + "@" + str(grade)
				check(s.trade({}, {meal:1}), "grant exact grade")
				var title := Market.title(meal)
				var label := ("Share " if choice == "supper" else "Pack ") + title
				var offer := row(label)
				check(not offer.is_empty(),"offer visible " + label)
				if offer.is_empty():
					continue
				check(offer.detail.contains(title) and offer.detail.contains("+5 renown" if choice == "supper" else "2 poultices"),"explicit cost and benefit")
				var stale: String = offer.id
				var prior_poultice: int = s.count("poultice")
				game.social.act(s,stale)
				check(s.count(meal)==0,"exact meal consumed")
				check(s.social.inn.get("regional_meals",{}).get(base,{}).get("choice","")==choice,"choice recorded")
				check((s.social.inn.rep == 5 and s.count("poultice") == prior_poultice) if choice == "supper" else (s.social.inn.rep == 0 and s.count("poultice") == prior_poultice + 2),"exact consequence")
				var previous := var_to_bytes([s.social.inn,s.bag])
				game.social.act(s,stale)
				check(var_to_bytes([s.social.inn,s.bag]) == previous,"stale action cannot repeat")
				check(s.trade({}, {meal:1}),"supply another helping")
				check(row(label).is_empty(),"same region cannot repeat even with more food")
				previous = var_to_bytes([s.social.inn,s.bag])
				var alternative := "travel" if choice == "supper" else "supper"
				game.social.act(s,"bar:%d:%s:%s" % [s.social.inn.rev,alternative,meal])
				check(var_to_bytes([s.social.inn,s.bag]) == previous,"fresh revision cannot change chosen region")
	# Unaffordable old action and a full bag must leave every state unchanged.
	game.begin(1,919,0)
	game.enter("tavern")
	var s = game.s
	check(s.trade({}, {"fern_roll@2":1}),"grant meal for failure cases")
	var menu := game.social.panel(s,"tavern")
	var entry_hint := ""
	for entry: Dictionary in menu.rows:
		if entry.id == "page:pennants":
			entry_hint = entry.detail
	check(entry_hint.contains("Regional table") and entry_hint.contains("once"),"tavern advertises once-only regional table")
	var old_inn := var_to_bytes(s.social.inn)
	game.social.panel(s,"pennants")
	check(var_to_bytes(s.social.inn) == old_inn and not s.social.inn.has("regional_meals"),"old save panel is read only")
	var offer := row("Pack Gold Fern Roll")
	check(not offer.is_empty(),"travel offer exists")
	if not offer.is_empty():
		var old_place: String = s.place
		s.place = "home"
		var before_remote := var_to_bytes([s.social.inn,s.bag])
		game.social.act(s,offer.id)
		check(var_to_bytes([s.social.inn,s.bag]) == before_remote,"cannot act outside the tavern")
		s.place = old_place
		s.social.inn.table = 0
		game.social.act(s,offer.id)
		check(var_to_bytes([s.social.inn,s.bag]) != before_remote and s.count("fern_roll@2")==1 and not s.social.inn.has("regional_meals"),"cannot interrupt service")
		s.social.inn.table = -1
		check(s.trade({"fern_roll@2":1},{}),"remove quoted meal")
		var before := var_to_bytes([s.social.inn,s.bag,s.gold])
		game.social.act(s,offer.id)
		check(var_to_bytes([s.social.inn,s.bag,s.gold]) == before,"unaffordable action is atomic")
		check(s.trade({}, {"fern_roll@2":2,"poultice":97}),"prepare remaining stacks")
		var filler := (36 - Stock.slots(s.bag)) * 99
		check(s.trade({}, {"filler":filler}),"fill inventory")
		check(Stock.slots(s.bag)==36,"bag genuinely full")
		before = var_to_bytes([s.social.inn,s.bag,s.gold])
		game.social.act(s,offer.id)
		check(var_to_bytes([s.social.inn,s.bag,s.gold]) == before,"full bag exchange is atomic")
		check(s.trade({"filler":99},{}),"make space")
		game.social.act(s,offer.id)
		check(s.count("fern_roll@2")==1 and s.count("poultice")==101,"exchange succeeds after making room")
	var folder := "regional_meals_test_" + Crypto.new().generate_random_bytes(12).hex_encode()
	var archive := Archive.new(folder)
	check(archive.write(s),"write first slot " + archive.error)
	game.begin(2,991,0)
	check(archive.write(game.s),"write separate slot " + archive.error)
	var saved = archive.read_slot(1)
	var other = archive.read_slot(2)
	check(saved != null and saved.social.inn.get("regional_meals",{}).get("fern_roll",{}).get("choice","")=="travel","choice survives disk reload")
	check(other != null and other.social.inn.get("regional_meals",{}).is_empty(),"slot isolation")
	if saved != null:
		game.restore(saved)
		check(row("Pack Gold Fern Roll").is_empty(),"consumed region stays closed after restore")
	cleanup(folder)
	print("Regional meals checks=",checks," failures=",failures)
	quit(1 if failures else 0)
