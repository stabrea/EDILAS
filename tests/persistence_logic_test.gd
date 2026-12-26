extends SceneTree
## Simulated reconnects and separate save folders only. No transport is opened.
const Archive = preload("res://core/archive.gd")
const Session = preload("res://core/session.gd")
const Transfer = preload("res://sync/transfer.gd")
const History = preload("res://sync/history.gd")
const Forge = preload("res://community/forge_trade.gd")
const Water = preload("res://journey/waterworks.gd")
const Couch = preload("res://multiplayer/couch.gd")
const Encounters = preload("res://combat/encounters.gd")
const Field = preload("res://view/field.gd")

var checks:=0
var failures:=0

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL persistence ",why)

func _initialize()->void:
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run()->void:
	var suffix:=Crypto.new().generate_random_bytes(12).hex_encode()
	transfers(suffix)
	conflict(suffix)
	room_change()
	await process_frame
	print("Persistence logic ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

func transfers(key:String)->void:
	var session:=Session.new()
	session.begin(3,1927,0)
	var s:=session.s
	s.story.water=true
	s.story.gate_memory="spoon"
	s.pos=Vector2(3,2)
	session.water.act(s,"pail:draw:0")
	session.water.act(s,"pail:sip:1")
	s.pos=Vector2(7,1)
	for i in 750:session.step(1./30.,{"move":Vector2.ZERO})
	var origin:="sync_test_origin_"+key
	var branch:="sync_test_destination_"+key
	var db:=Archive.new(origin,true)
	var old_count:=s.count("sword")
	check(Forge.on_tray(s) and db.write(s),"save before purchase")
	var old_gold:=s.gold
	check(Forge.act(s,"blade:buy:1")=="close" and db.write(s),"purchase checkpoint")
	var t:=Transfer.new()
	var buf:=t.read_record(origin,3)
	check(not buf.is_empty() and t.import_bytes(buf,branch,5),"import into different slot")
	var copy:=Archive.new(branch,true)
	var restored:=copy.read_slot(5)
	check(restored!=null and restored.slot==5 and not copy.occupied(3),"isolated branch")
	if not restored:return
	check(History.compare(History.get_trail(s),History.get_trail(restored))=="same","transfer preserves history")
	session.restore(restored)
	check(Water.amount(restored)==7 and restored.story.gate_memory=="spoon","story and water unchanged")
	check(Forge.act(restored,"blade:buy:1")=="" and not Forge.on_tray(restored),"sold blade cannot be bought twice")
	check(restored.count("sword")==old_count+1 and restored.gold==old_gold-Forge.PRICE,"consistent payment and delivery")
	check(copy.write(restored),"save imported progress")
	check(t.read_record(origin,3)==buf and not db.occupied(5),"original untouched")

func put(path:String,bytes:PackedByteArray)->void:
	var writer:=FileAccess.open(path,FileAccess.WRITE)
	if writer:
		writer.store_buffer(bytes)
		writer.close()
	check(FileAccess.get_file_as_bytes(path)==bytes,"synthetic restore")

func conflict(key:String)->void:
	var session:=Session.new()
	session.begin(2,1927,0)
	var first:=Archive.new("sync_test_a_"+key,true)
	var second:=Archive.new("sync_test_b_"+key,true)
	var t:=Transfer.new()
	var a:=session.s
	check(first.write(a),"base save")
	var original:=t.read_record(first._directory.get_file(),2)
	check(t.import_bytes(original,second._directory.get_file(),2),"branch created")
	var b:=second.read_slot(2)
	if not b:
		check(false,"read branch")
		return
	a.gold+=6
	b.gold+=12
	check(first.write(a) and second.write(b),"divergent saves")
	var left:=first._path(2,0)
	var right:=first._path(2,1)
	var one:=FileAccess.get_file_as_bytes(right)
	var two:=FileAccess.get_file_as_bytes(second._path(2,1))
	check(one!=two and one.decode_u64(12)==two.decode_u64(12),"same sequence with different outcomes")
	# A user restoring just one file may pair two revisions with the
	# same serial. The filesystem's copy order cannot settle this fork.
	put(left,two)
	var old:=first.read_slot(2)
	check(old==null and first.error.contains("conflict"),"do not guess which side won")
	check(first.continue_preview(2).get("slot",2)==0,"no Continue into ambiguous slot")
	check(t.read_record(first._directory.get_file(),2).is_empty(),"do not send an arbitrary branch")
	check(not first.write(old if old else a),"no save over a fork")
	check(FileAccess.get_file_as_bytes(left)==two and FileAccess.get_file_as_bytes(right)==one,"both versions intact")
	put(right,two)
	var identical:=first.read_slot(2)
	check(identical and identical.gold==b.gold and first.write(identical),"two identical copies can still advance")
	var invalid:Dictionary=bytes_to_var(two.slice(Archive.HEADER,-Archive.DIGEST))
	invalid.gold=-1
	put(right,first._encode(2,two.decode_u64(12),var_to_bytes(invalid)))
	var recovered:=first.read_slot(2)
	check(recovered and recovered.gold==b.gold and not first.warning.is_empty(),"a broken twin still permits normal recovery")

func room_change()->void:
	var field:=Field.new()
	field.use_3d=true
	var game:=Session.new()
	game.begin(1,1927,1)
	var ally:=Couch.new()
	var s:=game.s
	check(ally.invite(s),"guest joins at gate")
	ally.steer(Vector2.ZERO,true,true)
	ally.step(s,field,1./60.)
	game.move_to("dungeon","dungeon0",0,1)
	s.pos=Vector2.ZERO
	s.block_fn=func(_p:Vector2i)->bool:return false
	s.hp=72.
	var mob:=Encounters.create(s,"dungeon0/1/0/0/2/0",Vector2(2,0),0,"Green Slime")
	mob.active=true
	s.battle.mobs=[mob]
	var health:=float(mob.hp)
	for i in 90:
		s.elapsed+=1./60.
		ally.steer(Vector2.ZERO,true,true)
		ally.step(s,field,1./60.)
	check(s.hp==72. and mob.hp==health and ally._wind==0.,"held guest inputs cannot hurt or heal in the next room")
	ally.steer(Vector2.ZERO,false,true)
	ally.step(s,field,1./60.)
	ally.steer(Vector2.ZERO,true,true)
	for i in 20:
		s.elapsed+=1./60.
		ally.step(s,field,1./60.)
	check(s.hp==72. and mob.hp==health-5,"one fresh cast without a stale mend")
	for i in 70:
		s.elapsed+=1./60.
		ally.steer(Vector2.ZERO,true,false)
		ally.step(s,field,1./60.)
	check(mob.hp==health-10,"same-room hold still repeats")
	ally.steer(Vector2.ZERO,false,true)
	ally.step(s,field,1./60.)
	check(s.hp==79.,"new mend remains available")
	ally.stop()
	field.free()
