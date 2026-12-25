extends RefCounted
## Validated snapshot for a picker result. Opening this page never writes a record.
const Archive = preload("res://core/archive.gd")
const Transfer = preload("res://sync/transfer.gd")
const State = preload("res://core/state.gd")
var _bytes:=PackedByteArray()
var _caption:=""
var _local:=""
var _guide:=""
var _id:=""

func clear() -> void:
	_bytes=PackedByteArray()
	_caption=""
	_local=""
	_guide=""
	_id=""

static func _summary(data:State) -> String:
	return "%s  ·  Day %d  ·  Ch. %d  ·  Lv. %d  ·  %dg"%[Archive.area_label(data),data.day,data.chapter,data.level,data.gold]

func stage(bytes:PackedByteArray,local:Archive) -> String:
	clear()
	var invalid:="This file isn’t a compatible EDILAS record."
	if bytes.size()<Archive.HEADER+Archive.DIGEST or bytes.size()>Archive.LIMIT:return invalid
	var src:=Archive.new("sync_test_reader",true)
	var slot:=int(bytes.decode_u16(10))
	if slot<1 or slot>Archive.SLOT_COUNT or not src._envelope(bytes,slot):return invalid
	var state:=src._hydrate(bytes,slot)
	if not state:return invalid
	var incoming:=Transfer.History.get_trail(state)
	_caption=_summary(state)
	_guide=Transfer.tag(incoming)
	# Match on revision ancestry, never on day, seed, file name or modification time.
	var ref:=Archive.new(local._directory.get_file(),true)
	for i in range(1,Archive.SLOT_COUNT+1):
		if not ref.occupied(i):continue
		var saved:=ref.read_slot(i)
		if not saved or not ref.warning.is_empty():continue
		var label:="Record %02d"%i
		var relation:=Transfer.comparison(Transfer.History.get_trail(saved),incoming,label)
		if not relation.is_empty():
			_guide=relation
			_local=label+" here\n"+_summary(saved)
			break
	_bytes=bytes.duplicate()
	_id="confirm_copy:"+str(Time.get_ticks_usec())
	return ""

func pending() -> bool:
	return not _bytes.is_empty()

func panel() -> Dictionary:
	var r:=State.new()
	var rows:Array[Dictionary]=[]
	if pending():
		rows.append(r.row(_id,"Keep a separate copy","Your original stays in place.","book"))
	rows.append(r.row("back","Cancel"))
	var body:=_guide+"\nIncoming\n"+_caption if pending() else "No file selected."
	if not _local.is_empty():body+="\n\n"+_local
	return {"title":"Compare records","body":body,"rows":rows}

func accept(id:String) -> String:
	if not pending() or id!=_id:return ""
	var copy:=_bytes
	clear()
	var branch:="sync_branch_"+Crypto.new().generate_random_bytes(12).hex_encode()
	var transfer:=Transfer.new()
	if not transfer.import_bytes(copy,branch,1):return transfer.error
	return "Saved separately · Open copy "+branch.trim_prefix("sync_branch_").left(6).to_upper()
