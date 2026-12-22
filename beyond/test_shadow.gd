extends "res://beyond/test.gd"
## Positioned integration fixtures, not a substitute for a human playthrough.
const Shadow = preload("res://beyond/shadow.gd")

func _run() -> void:
	var began := Time.get_ticks_msec()
	for combination: int in 16:
		if failures:
			break
		_journey(combination)
	_slot_isolation()
	_clear_test_slot()
	print("Shadow echoes | %d assertions | %d floors | %d failures | %d ms" % [cases,checked_floors,failures,Time.get_ticks_msec()-began])
	quit(1 if failures else 0)

func _journey(combination: int) -> void:
	var s := _fresh()
	var initial := s.flags.duplicate(true)
	_page("echoes")
	_check(s.flags == initial,"Old save panel is read only")
	_check(game.beyond.act(s,"shadow:choose:0:a") == "","No remote collection")
	_check(game.beyond.act(s,"shadow:share:0") == "","No remote sharing")
	_next_to("shadow")
	_check(game.beyond.act(s,"enter:shadow") == "do:enter:shadow","Enter at the actual portal")
	game.enter("shadow")
	for n: int in 4:
		_check(s.floor_no == n+1,"Actual floor checkpoint")
		_next_to("shrine")
		var choice := "b" if combination & (1 << n) else "a"
		var action := "shadow:choose:%d:%s" % [n,choice]
		_page("chronicle")
		_page("echoes")
		_check(game.beyond.act(s,"shadow:choose:%d:a" % ((n+1)%4)) == "","No other floor choice")
		_check(game.beyond.act(s,action) == "page:echoes","Remember choice")
		_check(game.beyond.act(s,action) == "","Choice cannot repeat")
		_check(game.beyond.act(s,"shadow:choose:%d:%s" % [n,"a" if choice=="b" else "b"]) == "","Choice cannot be replaced")
		_check(s.flags.beyond.benefits.is_empty(),"No home benefit before delivery")
		s = _round_trip()
		_check(s.flags.beyond.shadow_echoes[str(n)].choice == choice,"Choice survives reload")
		if n == 1:
			game.leave()
			_check(s.mode == "field" and s.flags.beyond.run.is_empty(),"Safe retreat")
			s = _round_trip()
			_next_to("shadow")
			_check(game.beyond.act(s,"enter:shadow") == "do:enter:shadow","Re-enter")
			game.enter("shadow")
			_check(s.floor_no == 2 and s.flags.beyond.shadow_echoes.size() == 2,"Floor and choices survive retreat")
		var result := _solve()
		_check(result == ("go:beyond:receipt" if n == 3 else ""),"Real shrine and stair progression")
	_check(s.flags.beyond.finds.has("shadow"),"Spool found")
	game.leave()
	_check(game.beyond.act(s,"shadow:share:0") == "","Cannot share away from Eldric")
	_next_to("eldric")
	var expected := {}
	for n: int in 4:
		var option := "b" if combination & (1 << n) else "a"
		var echo: Dictionary = Shadow.ECHOES[n]
		var bonus: String = echo["key_"+option]
		expected[bonus] = float(expected.get(bonus,0.0)) + float(echo["amount_"+option])
		_check(game.beyond.act(s,"shadow:share:%d" % n) == "page:echo_record:%d" % n,"Share at Eldric")
		_check(game.beyond.act(s,"shadow:share:%d" % n) == "","No duplicate payout")
		_page("echo_record:%d" % n)
	for bonus: String in expected:
		_check(is_equal_approx(game.beyond.bonus(s,bonus),expected[bonus]),"Exact lasting bonus "+bonus)
	s = _round_trip()
	for bonus: String in expected:
		_check(is_equal_approx(game.beyond.bonus(s,bonus),expected[bonus]),"Bonus survives reload "+bonus)
		_check(s.flags.beyond.shadow_echoes.size() == 4,"All memories survive")

func _slot_isolation() -> void:
	var first := _fresh()
	_next_to("shadow")
	game.beyond.act(first,"enter:shadow")
	game.enter("shadow")
	_next_to("shrine")
	game.beyond.act(first,"shadow:choose:0:a")
	game.leave()
	_next_to("eldric")
	_check(game.beyond.act(first,"shadow:share:0") == "", "Spool required even beside Eldric")
	_check(archive.write(first), "Save first slot")
	game.begin(3,1928,0)
	_check(archive.write(game.s), "Save second slot")
	var saved_first := archive.read_slot(2)
	var saved_second := archive.read_slot(3)
	_check(saved_first != null and saved_first.flags.beyond.shadow_echoes.has("0"), "First slot keeps echo")
	_check(saved_second != null and not saved_second.flags.beyond.has("shadow_echoes"), "Second slot has no echo")
