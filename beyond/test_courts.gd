extends SceneTree
## Exhaust all valid five-turn argument trees. Check command ownership,
## witnessed and solo solutions, reload mid-round and both resolutions.
const Session = preload("res://core/session.gd")
const Courts = preload("res://beyond/courts.gd")
const Archive = preload("res://core/archive.gd")
var assertions := 0
var failures := 0
var paths := 0
var prefix := "beyond_courts_" + Crypto.new().generate_random_bytes(12).hex_encode()
var archive := Archive.new(prefix)

func _initialize() -> void:
	if DirAccess.dir_exists_absolute("user://" + prefix):
		quit(1)
		return
	for id: String in Courts.THRONES:
		for witness: bool in [false,true]:
			_check(trial(id,witness),id+" ran to completion")
	for n: int in 2:
		var file := "user://%s/2.%d.edilas" % [prefix,n]
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	DirAccess.remove_absolute("user://"+prefix)
	print("Courts | %d branches | %d checks | %d failures" % [paths,assertions,failures])
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		printerr("FAIL "+label)
		failures += 1

func trial(id: String, trust: bool) -> bool:
	var todo: Array[String] = [""]
	var wins: Array[String] = []
	var losses: Array[String] = []
	for i: int in range(365):
		if i >= todo.size():
			break
		var moves := todo[i]
		var state := Courts.forecast(id,moves,trust)
		if state.won or state.lost:
			paths+=1
			if state.won:
				wins.append(moves)
			else:
				losses.append(moves)
		else:
			_check(not state.options.is_empty(),"No stalled turns")
			for move: String in state.options:
				todo.append(moves+move)
	if wins.is_empty() or losses.is_empty():
		return false
	print("%s witness %s | %d wins %d losses | %s" % [id,trust,wins.size(),losses.size(),wins[0]])
	var game := Session.new()
	game.begin(2,1977,1)
	var s := game.s
	s.unlocked=6
	s.chapter=7
	var record: Dictionary = Courts.Errands.SITES[id]
	s.flags.beyond.finds[id] = true
	_check(game.beyond.act(s,"court:"+id+":r:s") == "" and Courts.history(s,id)=="","No early contact")
	s.ending = "paradise"
	s.flags.betrayal = "forgive"
	s.flags.faction = "free"
	if trust:
		s.flags.beyond.settled[id] = true
	_check(game.beyond.act(s,"court:"+id+":r:s") == "" and Courts.history(s,id)=="","No remote contact")
	game.move_to("dungeon",id,record.region,record.floors)
	s.pos = Vector2(game.world.lookup("stairs").p)
	_check(game.beyond.complete(s) == "go:beyond:court:"+id, "Court remains on revisit")
	var phase := "court:"+id
	_check(game.beyond.act(s,phase+":r:p") == "" and Courts.history(s,id)=="","No overspend")
	for route: String in [losses[0],wins[0]]:
		for index: int in route.length():
			var last := route.substr(0,index)
			var cmd := phase+":r"+last+":"+route[index]
			var found := false
			for row: Dictionary in game.beyond.panel(s,phase).rows:
				if row.id==cmd:
					found = true
			_check(found,"Legal choice advertised")
			game.beyond.act(s,cmd)
			game.beyond.act(s,cmd)
			_check(Courts.history(s,id)==last+route[index],"No repeated choice")
			if index == 1:
				_check(archive.write(s),"Save mid-audience")
				var copy := archive.read_slot(2)
				if not copy:
					return false
				game.restore(copy)
				s=game.s
				_check(Courts.history(s,id)==last+route[index],"Reload mid-audience")
		if route==losses[0]:
			game.beyond.act(s,phase+":r"+route+":retry")
			_check(Courts.history(s,id)=="","Free retry")
	var verb := "treaty" if trust else "crown"
	var key := phase+":r"+wins[0]+":"+verb
	_check(game.beyond.act(s,key) == "page:"+phase,"Accept terms")
	_check(Courts.outcome(s,id)==verb,"Accepted")
	_check(not game.beyond.panel(s,phase).body.is_empty(),"Narrative consequence")
	_check(game.beyond.act(s,key)=="" and game.beyond.act(s,phase+":r"+wins[0]+":treaty")=="","No double reward")
	_check(archive.write(s),"Save receipt")
	game.restore(archive.read_slot(2))
	s=game.s
	_check(Courts.outcome(s,id)==verb and s.ending=="paradise","Saved outcome and unchanged ending")
	game.go_home()
	var modifiers: Dictionary = Courts.THRONES[id][verb][2]
	for key_name: String in modifiers:
		_check(is_equal_approx(game.beyond.bonus(s,key_name),modifiers[key_name]),"Effective permanent consequence")
	return true
