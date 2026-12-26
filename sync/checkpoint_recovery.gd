extends RefCounted
## Keep only labels and the two ordered fingerprints between screens. Every
## commit reopens both originals and repeats strict validation.
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Memory = preload("res://story/gate_memory.gd")
const Stock = preload("res://craft/stock.gd")
const CHANGED := "The copies changed. Compare them again."
const TAKEN := "That record is no longer empty. Choose another."
var _folder := ""
var _slot := 0
var _captions: Array[Dictionary] = []
var _digests: Array[PackedByteArray] = []
var _pick := -1
var _destination := 0
var _token := ""

func clear() -> void:
	_folder = ""
	_slot = 0
	_captions.clear()
	_digests.clear()
	_pick = -1
	_destination = 0
	_token = ""

func _fail(message: String) -> Dictionary:
	clear()
	return {"error":message}

# Make closely matched records distinguishable without dumping raw flags.
func _difference(s: State, other: State) -> String:
	if Memory.memory(s)!=Memory.memory(other):
		return {"spoon":"Bent spoon","bowl":"Blue bowl"}.get(Memory.memory(s),"No keepsake")
	if s.story.get("water",false)!=other.story.get("water",false):
		return "Water drawn" if s.story.get("water",false) else "Before the well"
	for id: String in s.bag.keys()+other.bag.keys():
		if id.length()<=32 and id.is_valid_ascii_identifier() and s.count(id)!=other.count(id):
			return "%s × %d" % [Stock.title(id),s.count(id)]
	if s.difficulty!=other.difficulty:return ["Story","Normal","Hard"][s.difficulty]
	if s.xp!=other.xp:return "%d XP"%s.xp
	if s.hp!=other.hp:return "%.1f HP"%s.hp
	if s.pos!=other.pos:return "At %.1f, %.1f"%[s.pos.x,s.pos.y]
	return ""

func _caption(s: State, other: State, side: int, digest: PackedByteArray) -> Dictionary:
	var label := "Copy %s · %s" % ["AB"[side],Archive.area_label(s)]
	var chapter := "Ch. %d" % s.chapter if s.ending.is_empty() else s.ending.capitalize()
	var detail := "Day %d, %02d:%02d · %s · Lv. %d · %dg" % [s.day,floori(s.minute/60.0),s.minute%60,chapter,s.level,s.gold]
	var difference := _difference(s,other)
	detail += "\n%s · World %d · %s" % [Stock.title(s.weapon),s.seed_value,digest.hex_encode().left(8).to_upper()]
	if difference!="":detail = difference+" · "+detail
	return {"label":label,"detail":detail}

func _start(db: Archive, slot: int) -> Dictionary:
	clear()
	var pair := db.conflicting_records(slot)
	if pair.size()!=2:return _fail(CHANGED)
	_folder = db._directory
	_slot = slot
	_token = Crypto.new().generate_random_bytes(12).hex_encode()
	for side in 2:
		_digests.append(pair[side].digest)
		_captions.append(_caption(pair[side].state,pair[1-side].state,side,pair[side].digest))
	return {"route":"root:recover"}

func _commit(db: Archive) -> Dictionary:
	var pair := db.conflicting_records(_slot)
	if pair.size()!=2 or pair[0].digest!=_digests[0] or pair[1].digest!=_digests[1]:
		return _fail(CHANGED)
	if not db.recovery_empty(_destination):return _fail(TAKEN)
	# Rebind this fresh instance only. Its history still identifies the branch.
	var chosen: State = pair[_pick].state
	chosen.remove_meta(Archive.RECEIPT)
	chosen.slot = _destination
	if not db.write(chosen,true):return _fail(db.error)
	var restored := db.read_slot(_destination)
	if not restored or not db.warning.is_empty() or restored.get_meta(Archive.RECEIPT)!=chosen.get_meta(Archive.RECEIPT):
		return _fail("Check Record %02d before playing. Both originals are safe." % _destination)
	clear()
	return {"state":restored}

func _action(name: String, side: int, destination: int = 0) -> String:
	return "recover:%s:%s:%d:%d" % [name,_token,side,destination]

func act(local: Archive, route: String, id: String) -> Dictionary:
	var db := Archive.new(local._directory.get_file(),true)
	if db._directory.is_empty() or db._directory!=local._directory:return {}
	if route=="root:load":
		for slot in range(1,Archive.SLOT_COUNT+1):
			if id=="recover:open:%d"%slot:return _start(db,slot)
	if _token.is_empty() or db._directory!=_folder:return {}
	match route:
		"root:recover":
			for side in 2:
				if id==_action("side",side):
					_pick = side
					_destination = 0
					return {"route":"root:recover_slot"}
		"root:recover_slot":
			if _pick<0:return {}
			for n in range(1,Archive.SLOT_COUNT+1):
				if id==_action("into",_pick,n):
					if not db.recovery_empty(n):return _fail(TAKEN)
					_token = Crypto.new().generate_random_bytes(12).hex_encode()
					_destination = n
					return {"route":"root:recover_confirm"}
		"root:recover_confirm":
			if _destination>0 and id==_action("copy",_pick,_destination):
				return _commit(db)
	return {}

func panel(local: Archive, page: String) -> Dictionary:
	var r := State.new()
	var rows: Array[Dictionary] = []
	var title := "Compare copies"
	var body := "Return to Records and compare again."
	if not _token.is_empty() and local._directory==_folder:
		match page:
			"recover":
				body = "Record %02d has two paths. Choose one to copy. Both originals stay here." % _slot
				for side in 2:
					var info := _captions[side]
					rows.append(r.row(_action("side",side),info.label,info.detail,"book"))
			"recover_slot":
				if _pick>=0:
					var db := Archive.new(_folder.get_file(),true)
					title = "Choose a record"
					body = _captions[_pick].label
					for n in range(1,Archive.SLOT_COUNT+1):
						if db.recovery_empty(n):
							rows.append(r.row(_action("into",_pick,n),"Record %02d"%n,"Empty","book"))
					if rows.is_empty():
						body = "No empty records. Both originals are safe in Record %02d." % _slot
			"recover_confirm":
				if _destination>0:
					title = "Keep a copy"
					body = _captions[_pick].label+"\n"+_captions[_pick].detail
					rows.append(r.row(_action("copy",_pick,_destination),"Copy to Record %02d and play"%_destination,
						"Keep both originals in Record %02d."%_slot,"play"))
	rows.append(r.row("back","Back"))
	return {"title":title,"body":body,"rows":rows}
