extends SceneTree
const Session = preload("res://core/session.gd")
const Tavern = preload("res://community/tavern.gd")
var failures := 0
var checks := 0
func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)
func _initialize() -> void:
	var game := Session.new()
	game.begin(1, 1927, 1)
	game.enter("tavern")
	var s = game.s
	check(s.trade({}, {"root_glaze@2":1}), "seed dish")
	var panel: Dictionary = game.social.panel(s,"pennants")
	check(panel.body.length() < 280, "overview concise")
	for base: String in Tavern.SIGNATURES:
		var id := "page:pennant:" + base
		var has_row := false
		for row: Dictionary in panel.rows:
			if row.id == id:
				has_row = true
		check(has_row,"region card " + base)
		var detail: Dictionary = game.social.panel(s,"pennant:" + base)
		check(detail.title.contains(str(Tavern.SIGNATURES[base][2])),"region detail " + base)
	var share := false
	var pack := false
	for row: Dictionary in panel.rows:
		if str(row.id).contains(":supper:root_glaze@2"):
			share = str(row.detail).contains("+5 renown")
		if str(row.id).contains(":travel:root_glaze@2"):
			pack = str(row.detail).contains("2 poultices")
	check(share and pack,"exact choices remain visible")
	var snapshot := var_to_bytes([s.bag,s.social.inn])
	var haven: Dictionary = game.social.panel(s,"pennant:root_glaze")
	check(str(haven.body).contains("80 satisfaction") and str(haven.body).contains("2 poultices"),"region displays rules and reward")
	check(var_to_bytes([s.bag,s.social.inn]) == snapshot,"opening detail does not mutate")
	check(not str(haven.body).contains(Tavern.SIGNATURES.root_glaze[3]),"unearned dialogue remains hidden")
	s.social.inn.pennants = {0:true}
	check(str(game.social.panel(s,"pennant:root_glaze").body).contains(Tavern.SIGNATURES.root_glaze[3]),"earned dialogue stays accessible")
	s.social.inn.regional_meals = {"root_glaze":{"choice":"travel","meal":"root_glaze@2"}}
	var history: Dictionary = game.social.panel(s,"pennant:root_glaze")
	check(str(history.body).contains(Tavern.REGIONAL_MEALS.root_glaze[1]),"chosen regional history remains available")
	print("Tavern visual flow: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
