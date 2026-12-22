extends SceneTree
## In-memory provider only. No user:// files or actual network.
const Planner = preload("res://sync/planner.gd")
class MockProvider:
	var record: Dictionary = {}
	var bytes := PackedByteArray()
	var token := ""
	var revision := 0
	func put(candidate: Dictionary, payload: PackedByteArray, expected: String) -> bool:
		if not Planner.cas_allowed(expected,token) or not Planner.payload_matches(candidate,payload):
			return false
		record = candidate.duplicate(true)
		bytes = payload.duplicate()
		revision += 1
		token = "opaque%d" % revision
		return true
var failures := 0
var checks := 0
func check(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("CLIENT FAIL ",why)
func record(journey: String, id: String, parent: String, bytes: PackedByteArray) -> Dictionary:
	return {"journey":journey,"id":id,"parent":parent,"digest":Planner.digest_payload(bytes),"size":bytes.size()}
func _initialize() -> void:
	var journey := Planner.new_id()
	var seed := PackedByteArray([1,2,3])
	var a := record(journey,Planner.new_id(),"",seed)
	var bytes_b := PackedByteArray([2,3,4])
	var bytes_c := PackedByteArray([3,4,5])
	var b := record(journey,Planner.new_id(),a.id,bytes_b)
	var c := record(journey,Planner.new_id(),a.id,bytes_c)
	var remote := MockProvider.new()
	remote.token = "initial"
	check(remote.put(a,seed,"initial"),"initialize mock")
	var both_read_token: String = remote.token
	check(Planner.classify([a,b],b.id,a.id).kind == "upload","first client advances")
	check(remote.put(b,bytes_b,both_read_token),"first CAS committed")
	var remote_before: Dictionary = remote.record.duplicate(true)
	var bytes_before: PackedByteArray = remote.bytes.duplicate()
	check(not remote.put(c,bytes_c,both_read_token),"stale other client denied")
	check(remote.record == remote_before and remote.bytes == bytes_before,"stale write preserves remote")
	check(Planner.classify([a,b,c],c.id,remote.record.id).kind == "conflict","both branches kept")
	check(not remote.put(c,PackedByteArray([4,5,6]),remote.token),"corruption denied")
	check(remote.record == b and remote.bytes == bytes_b,"failed upload preserves bytes")
	var missing := Planner.classify([b,c],c.id,b.id)
	check(missing.kind == "unknown","incomplete lineage fails closed")
	var aborted_token: String = remote.token
	check(remote.token == aborted_token and remote.record == b,"cancel before commit changes nothing")
	print("Mock client checks %d failures %d" % [checks,failures]); quit(1 if failures else 0)
