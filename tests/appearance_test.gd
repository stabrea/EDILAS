extends SceneTree
## Only disposable records. The same archive and state used for play are exercised.
const Appearance = preload("res://actors/appearance.gd")
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const State = preload("res://core/state.gd")
const Cloak = preload("res://actors/cloak.gd")

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL appearance ",message)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	_contract()
	_legacy()
	_round_trip()
	print("Appearance checks ",checks," failures ",failures)
	quit(1 if failures else 0)

func _contract() -> void:
	expect(Appearance.normalize({}) == Appearance.preset(0),"canonical default")
	expect(Appearance.from_state(null) == Appearance.preset(0),"empty slot")
	expect(Appearance.preset(-1) == Appearance.preset(0),"negative preset")
	expect(Appearance.preset(999) == Appearance.preset(0),"unknown preset")
	var draft := Appearance.preset(0)
	draft.cloak = 3
	expect(Appearance.preset(0).cloak == 0,"preset remains immutable")
	for i: int in Appearance.PRESETS.size():
		var look := Appearance.preset(i)
		expect(Appearance.normalize(look)==look and look.outfit==i,"canonical preset %d" % i)
	for field: String in Appearance.SWATCHES:
		expect(Appearance.SWATCHES[field].size()==Appearance.OPTIONS[field].size(),"palette "+field)
		for swatch: Variant in Appearance.SWATCHES[field]:
			expect(swatch is Color,"typed swatch "+field)
	for field: String in Appearance.OPTIONS:
		var count: int = Appearance.OPTIONS[field].size()
		for index: int in count:
			expect(Appearance.normalize({field:index})[field] == index,"valid "+field)
		for invalid: Variant in [null, true, false, "1", -1, 1.0, 1.5, count, 999, {}, []]:
			expect(Appearance.normalize({field:invalid})[field] == 0,"invalid "+field)
	expect(not Appearance.normalize({"gold":999}).has("gold"),"discard non-cosmetic input")

func _legacy() -> void:
	var s := State.new()
	for style: int in Cloak.DYES.size()*Cloak.PINS.size():
		s.flags = {"pilgrim_style":style}
		var look := Appearance.from_state(s)
		expect(not s.flags.has("appearance"),"preview is read-only")
		Appearance.apply(s,look)
		expect(s.flags.pilgrim_style==style,"legacy style %d" % style)
		expect(look.cloak==floori(style/float(Cloak.PINS.size())) and look.pin==style%Cloak.PINS.size(),"legacy choices %d" % style)
	for invalid: Variant in [null,-1,17,"broken",[0,1],true]:
		s.flags = {"appearance":invalid,"pilgrim_style":11}
		var fallback := Appearance.from_state(s)
		expect(fallback.cloak==3 and fallback.pin==2,"legacy rescue")
		s.flags.pilgrim_style = invalid
		expect(Appearance.from_state(s)==Appearance.preset(0),"safe old style")
	s.flags = {"appearance":{"cloak":1,"pin":"bad","skin":3},"pilgrim_style":11}
	var partial := Appearance.from_state(s)
	expect(partial.cloak==1 and partial.pin==2 and partial.skin==3,"per-field recovery")

func _round_trip() -> void:
	var folder := "test_look_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	var archive := Archive.new(folder,true)
	var session := Session.new()
	session.begin(1,231,1)
	session.s.flags.pilgrim_style = 7
	expect(archive.write(session.s),"write legacy record "+archive.error)
	var s := archive.read_slot(1)
	if s == null:
		expect(false,"legacy read "+archive.error)
		return
	var original := Appearance.from_state(s)
	expect(original.cloak == 2 and original.pin == 1,"legacy save in real archive")
	var draft := Appearance.preset(2)
	draft.color = 4
	draft.hair = 3
	draft.pin = 2
	var before := s.flags.duplicate(true)
	Appearance.apply(s,draft)
	var unchanged := s.flags.duplicate(true)
	unchanged.erase("appearance")
	unchanged.pilgrim_style = 7
	expect(before==unchanged and s.seed_value==231 and s.difficulty==1,"cosmetic changes preserve gameplay")
	var expected := draft.duplicate()
	draft.pin = 0
	expect(Appearance.from_state(s)==expected and s.flags.pilgrim_style==5,"no draft alias and legacy ID synchronized")
	expect(archive.write(s),"save appearance "+archive.error)
	session.begin(2,345,2)
	Appearance.apply(session.s,Appearance.preset(1))
	expect(archive.write(session.s),"write neighbor")
	var reopened := Archive.new(folder,true)
	var restored := reopened.read_slot(1)
	if restored == null:
		expect(false,"reopen record "+reopened.error)
		return
	session.restore(restored)
	expect(Appearance.from_state(session.s)==expected,"restore all fields")
	var editor := Appearance.from_state(session.s)
	editor.skin = 5
	expect(Appearance.from_state(session.s)==expected,"canceled edits stay local")
	expect(Appearance.from_state(reopened.read_slot(2))==Appearance.preset(1),"neighbor isolated")
	restored.flags.appearance = {"cloak":"bad","beard":999,"pin":0,"hair":2,"other":"unused"}
	expect(reopened.write(restored),"malformed optional flags remain loadable")
	var safe := Appearance.from_state(archive.read_slot(1))
	expect(safe.cloak==1 and safe.pin==0 and safe.beard==0 and safe.hair==2 and not safe.has("other"),"salvage malformed record")
