extends SceneTree
## Deterministic command-level checks. Simulates arena callbacks and final stairs;
## exercises no world input, disk saves, or implicit autoloads.
const State = preload("res://core/state.gd")
const Story = preload("res://story/story.gd")
const Stock = preload("res://craft/stock.gd")
const Community = preload("res://community/social.gd")
const World = preload("res://world/world.gd")
var story := Story.new()
var world := World.new()
var social := Community.new()
var anchor := ""
var checks := 0
var errors := 0
var grants := 0
var routes := 0

func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 20:
			printerr("FAILED ", reason)

func _near(id: String) -> bool:
	return anchor == id

func _grant(_s: State, _skill: String, points: int) -> void:
	grants += points

func _state() -> State:
	var s := State.new()
	story.start(s)
	s.near_fn = _near
	s.award_fn = _grant
	s.trade_fn = Stock.trade
	s.companion = "marcus"
	s.social = {"partner":"lily", "bonds":{"lily":1200}}
	return s

func _reload(s: State) -> State:
	# Mirror the save codec. Rebind transient callbacks as the Session would.
	var next := _state()
	var data := {}
	for name: String in ["mode","place","region","floor_no","chapter","unlocked","ending","cycle","gold","companion","bag","flags","story","social","modifiers"]:
		data[name] = s.get(name)
	var decoded: Dictionary = bytes_to_var(var_to_bytes(data))
	for prop: String in decoded:
		next.set(prop, decoded[prop])
	_check(story.target(next) == story.target(s) and story.objective(next) == story.objective(s), "restore target")
	return next

func _view(s: State, id: String) -> Array[String]:
	var key := id.trim_prefix("go:story:").trim_prefix("page:")
	if key.get_slice(":",0) in ["intro","ember","water","altar","renewal","betrayal","harbor","verdict","herald","herald_down","fate","laws","arrival","found","gate","after","ending","spirit","pact","confirm"]:
		var expected := "fate" if key.begins_with("confirm:") else key
		_check(story.resume_page(_reload(s), key) == expected, "resume " + key)
	var encoded := var_to_bytes([s.story,s.flags,s.ending,s.bag,s.gold,s.modifiers])
	var data := story.panel(s, id.trim_prefix("go:story:").trim_prefix("page:"))
	_check(not data.title.is_empty() and not data.body.is_empty() and not data.rows.is_empty(), "panel " + id)
	var rows: Array[String] = []
	for row: Dictionary in data.rows:
		_check(not row.label.is_empty() and not row.id.is_empty() and row.id not in rows, "row " + id)
		rows.append(row.id)
	_check(encoded == var_to_bytes([s.story,s.flags,s.ending,s.bag,s.gold,s.modifiers]), "panel must be pure")
	return rows

func _visit(s: State, id: String) -> String:
	anchor = id
	var route := story.interact(s, id)
	if route.begins_with("go:story:"):
		_view(s, route)
	return route

func _route(verdict: String, faction: String, deal: bool, ending: String) -> void:
	var s := _state()
	s.cycle = routes % 4
	routes += 1
	_view(s, "intro")
	_check(story.target(s) == "home", "first objective")
	_check(_visit(s,"dungeon0") == "go:story:brief:0", "unmet request")
	_check(_visit(s,"gate0") == "go:story:blocked", "early gate")
	_check(story.act(s,"choose:" + ending) == "close" and s.ending == "", "premature choice")
	_check(story.won(s, "source") == "" and s.ending == "", "premature victory")
	s.mode = "room"
	s.place = "home"
	_check(_visit(s, "hearth") == "go:story:ember", "farmhouse")
	_check(_visit(s, "hearth") == "", "no duplicate ember")
	s.mode = "field"
	s.place = ""
	_visit(s, "well")
	_visit(s, "altar")
	_check(story.act(s, "seal:0") == "close" and s.story.seals == 0, "missing dust")
	for id: String in ["lily","eldric","furnace","market","bar"]:
		_visit(s, id)
	for i: int in 7:
		_check(s.unlocked == i and s.chapter == i + 1, "progression %d" % i)
		s.region = i
		var town := "town%d" % i
		var cave := "dungeon%d" % i
		var gate := "gate%d" % i
		_check(_visit(s, town) == "go:story:arrival:%d" % i, "arrival")
		if i == 3:
			s = _reload(s)
			_check(_visit(s, town) == "go:story:harbor", "faction recover")
			_check(story.act(s, "unity") == "" and not s.flags.has("faction"), "no cost paid")
			s.bag = {"stew@1":1,"tonic":1}
			_view(s, story.act(s, faction))
			_check(s.flags.faction == faction, "faction " + faction)
			_check((faction == "unity") == (s.count("stew@1") == 0 and s.count("tonic") == 0), "unity payment")
			var gold := s.gold
			story.act(s, "deceit")
			_check(s.gold == gold and s.flags.faction == faction, "duplicate faction")
		_check(_visit(s, cave) == "", "cave open")
		_check(_visit(s, gate) == "go:story:blocked", "no bypass")
		var ruin := "ruin%d" % i
		_visit(s,ruin)
		var amount := grants
		_visit(s,ruin)
		_check(grants == amount, "once-only ruin")
		s.place = cave
		s.mode = "dungeon"
		s.floor_no = world.floors(cave) - 1
		_check(_visit(s,"stairs") == "", "nonterminal stairs")
		s.floor_no += 1
		if i == 0:
			_check(_visit(s,"spirit") == "go:story:wall", "Spirit gated")
			_check(_visit(s,"stairs") == "do:boss:slime", "Slime King")
			var result := story.won(s, "slime")
			_check("do:exit" in _view(s,result), "mine exit")
			_check(story.won(s, "slime") == "", "duplicate dust")
		else:
			_check("do:exit" in _view(s,_visit(s,"stairs")), "dungeon exit")
		_check(_visit(s,"stairs") == "", "duplicate clear")
		s = _reload(s)
		s.mode = "field"
		s.place = ""
		s.floor_no = 1
		if i == 0:
			for step: int in 3:
				_visit(s, "altar")
				story.act(s, "seal:3")
				_check(int(s.story.seals) == step, "ritual order")
				_view(s, story.act(s,"seal:%d" % step))
				s = _reload(s)
				story.act(s,"seal:%d" % step)
				_check(int(s.story.seals) == step + 1, "ritual resume")
			_visit(s, "altar")
			_visit(s, "spirit")
			_visit(s, "hearth")
			_check(s.story.leaves.size() == 12, "all grandmother leaves")
			_visit(s, "rosalind")
			_check(s.flags.research == 5, "complete studies")
		if i == 2:
			_check(_visit(s, gate) == "go:story:blocked", "betrayal gating")
			_check(_visit(s, town) == "go:story:betrayal", "Grimm")
			_view(s, story.act(s, verdict))
			_check(s.flags.betrayal == verdict, "choice " + verdict)
			var gold := s.gold
			story.act(s, "trial")
			_check(s.gold == gold and s.flags.betrayal == verdict, "duplicate trial")
		if i == 6:
			_check(_visit(s, gate) == "go:story:herald", "Herald")
			_check(story.won(s, "source") == "", "no skip")
			_check(story.act(s, "fight:herald") == "do:boss:herald", "face herald")
			_view(s,story.won(s,"herald"))
			s = _reload(s)
		_check(_visit(s, gate) == "go:story:gate:%d" % i, "gate open")
		var foe: String = Story.BOSSES[i]
		if i == 5 and deal:
			_view(s, story.act(s, "deal"))
			_check(s.flags.deal and s.unlocked == 6, "deal")
		else:
			_check(story.act(s, "fight:" + foe) == "do:boss:" + foe, "fight " + foe)
			_view(s, story.won(s, foe))
		amount = grants
		_check(story.won(s, foe) == "" and grants == amount, "duplicate victory")
		if i == 1:
			_check(s.flags.injured and s.companion == "", "Marcus goes home")
		s = _reload(s)
	_check(s.flags.awakened and s.story.source and s.ending == "", "decision pending")
	_check("page:fate" in _view(s,"journal"), "resume after Source")
	_view(s, "fate")
	_view(s, "laws")
	_view(s, "confirm:" + ending)
	var armor: float = s.mod("armor")
	_view(s,story.act(s,"choose:" + ending))
	var expected := ending if ending in ["paradise","sacrifice"] else "ascension"
	_check(s.ending == expected, "ending " + ending)
	_check(s.flags.law == (ending if expected == "ascension" else ""), "law")
	var diff := 0.0
	if deal:
		diff = 2.0 if ending == "sacrifice" else -2.0
	s = _reload(s)
	story.act(s, "choose:paradise")
	_check(s.ending == expected and s.mod("armor") == armor + diff, "permanent finale")
	for frame: int in Story.Endings.frames(s).size():
		_view(s,"ending:%d" % frame)
	_check(story.act(s, "return") == "do:home", "ongoing play")
	_check(story.act(s, "return") == "close", "no teleport from history")
	_check(story.resume_page(s, "confirm:paradise") == "", "committed fate invalidates prior prompt")
	_visit(s,"bar")
	_check(s.story.song == 13, "ballad")
	for menu: String in ["journal", "grandmother", "ballad", "research", "chronicle", "ruins"]:
		for path: String in _view(s, menu):
			if path.begins_with("page:"):
				_view(s,path)
	_check(s.story.ruins.size() == 7 and s.story.clears.size() == 7, "artifacts and projector")

func _side_quests(outcome: String) -> void:
	var s := _state()
	social.start(s)
	s.bag = {"herb":1,"crystal":1,"fish_pie":1,"tonic@1":1,"stew":1}
	s.chapter = 2
	s.unlocked = 1
	s.story.clears = {0:true}
	for n: int in 5:
		anchor = Story.Martha.ACTORS[n]
		if n == 2:
			_check(_view(s,"martha") == ["back"],"locked by Grove")
			s.story.clears[1] = true
		if n == 3:
			_check(_view(s,"martha") == ["back"],"locked by guest")
			s.social.inn.total = 1
			s.mode = "room"
			s.place = "tavern"
		if n == 4:
			s.mode = "field"
			s.place = ""
		var rows := _view(s,"martha")
		var action := rows[1] if n == 4 and outcome == "quiet" else rows[0]
		var before := s.bag.duplicate()
		anchor = ""
		_check(story.act(s,action) == "" and s.bag == before,"delivery requires local NPC")
		anchor = Story.Martha.ACTORS[n]
		if n == 2:
			s.bag.tonic = 1
			_check(story.act(s,action) == "" and s.count("tonic@1") == 1, "stale grade")
			s.bag.erase("tonic")
		_check(story.act(s,action) == "page:martha" and s.story.care == n + 1, "progress care")
		s = _reload(s)
		var after := s.bag.duplicate()
		story.act(s,action)
		_check(s.bag == after and s.story.care == n + 1, "duplicate delivery")
	_check(s.story.remedy == outcome and s.bag.is_empty(), "Martha outcome " + outcome)
	_check(s.social.bonds.martha == 150 and s.social.bonds.elena == 50 and s.social.bonds.harold == 50,"friendship rewards")
	_check(s.mod("discount") == (0.05 if outcome == "quiet" else 0.0), "Martha discount")
	_check(s.mod("resistance") == (0.1 if outcome == "public" else 0.0), "Martha resistance")
	_view(s,"martha")
	for unsafe: String in ["", "gate:0001", "gate:-1", "arrival:7", "arrival:0:x", "do:home", "read:read:intro", "confirm:heal", "ending:0", "gate:2147483647", "verdict:deal"]:
		_check(story.resume_page(s,unsafe) == "", "nonresumable page " + unsafe)
	s.battle.kills = 50
	s.social.bonds.martha = 500
	s.flags.loss = 1
	s.social.sites = {Vector2i(0,1):{}}
	s.region = 1
	story.whispers(s)
	var heard: Dictionary = s.story.whispers.duplicate()
	var count := s.messages.size()
	story.whispers(s)
	_check(heard.size() == 5 and s.messages.size() == count, "whispers once")
	s = _reload(s)
	s.day += 1
	story.whispers(s)
	_check(heard == s.story.whispers and s.messages.is_empty(), "whispers survive a new day")

func _marcus_watch(choice: String, ending: String) -> void:
	var s := _state()
	social.start(s)
	s.flags.injured = true
	s.chapter = 3
	s.unlocked = 2
	anchor = "marcus"
	_check(_visit(s, "marcus") == "go:story:marcus_watch", "Marcus visit offered")
	_check(_visit(s, "marcus") == "", "ordinary talk remains available")
	_check("page:marcus_watch" in _view(s, "journal"), "Marcus journal access")
	var rows := _view(s, "marcus_watch")
	_check("watch:" + choice in rows, "watch choice visible")
	anchor = ""
	_check(story.act(s, "watch:" + choice) == "" and not s.story.has("marcus_watch"), "watch requires Marcus")
	anchor = "marcus"
	_check(story.act(s, "watch:" + choice) == "page:marcus_watch", "watch choice succeeds")
	_check(s.story.marcus_watch == choice and s.social.bonds.marcus == 50, "watch choice saved and rewarded")
	s = _reload(s)
	story.act(s, "watch:" + choice)
	_check(s.social.bonds.marcus == 50 and s.story.marcus_watch == choice, "watch choice exactly once")
	_check("watch:listen" not in _view(s, "marcus_watch"), "follow-up waits")
	s.chapter = 5
	s.unlocked = 4
	_check("watch:listen" not in _view(s, "marcus_watch"), "follow-up waits for Grimwatch arrival")
	s.story.arrivals[4] = true
	_check(_visit(s, "marcus") == "go:story:marcus_watch", "follow-up offered")
	_check(_visit(s, "marcus") == "", "follow-up does not block talk")
	anchor = ""
	_check(not "I used to think" in str(story.panel(s, "marcus_watch").body), "unheard account stays local")
	_check(story.act(s, "watch:listen") == "" and not s.story.get("marcus_watch_heard", false), "listen requires Marcus")
	anchor = "marcus"
	_check(story.act(s, "watch:listen") == "page:marcus_watch", "follow-up heard")
	s = _reload(s)
	story.act(s, "watch:listen")
	_check(s.story.marcus_watch_heard and s.social.bonds.marcus == 100, "follow-up exactly once")
	s.ending = ending
	var panel := story.panel(s, "marcus_watch")
	var ending_line: String = {"paradise":"reflected hand", "sacrifice":"faded Mark", "ascension":"blocking the light"}[ending]
	_check(ending_line in panel.body and "watch:listen" not in _view(s, "marcus_watch"), "post-ending recollection")
	_check(story.resume_page(s, "marcus_watch") == "marcus_watch", "resume local conversation")
	anchor = ""
	_check(story.resume_page(s, "marcus_watch") == "", "no remote conversation resume")

func _init() -> void:
	for choice: String in ["roads", "people"]:
		for ending: String in ["paradise", "sacrifice", "ascension"]:
			_marcus_watch(choice, ending)
	_side_quests("quiet")
	_side_quests("public")
	for verdict: String in ["forgive", "banish", "trial"]:
		for faction: String in ["guard","seekers","free","deceit","unity"]:
			for deal: bool in [false,true]:
				for ending: String in ["paradise","sacrifice","heal","haven","mercy"]:
					_route(verdict, faction, deal, ending)
	print("STORY  %d route fixtures   %d checks   %d failed" % [routes,checks,errors])
	quit(1 if errors > 0 or routes != 150 else 0)
