extends SceneTree
const Planner = preload("res://sync/planner.gd")
var failures := 0
var checks := 0
func check(value: bool, why: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("SYNC FAIL ",why)
func record(journey: String, id: String, parent: String, payload: PackedByteArray) -> Dictionary:
	return {"journey":journey,"id":id,"parent":parent,"digest":Planner.digest_payload(payload),"size":payload.size()}
func _initialize() -> void:
	var j := "1".repeat(32)
	var a := record(j,"a".repeat(32),"",PackedByteArray([1]))
	var b := record(j,"b".repeat(32),a.id,PackedByteArray([2]))
	var c := record(j,"c".repeat(32),a.id,PackedByteArray([3]))
	var graph: Array = [a,b,c]
	check(Planner.classify(graph,a.id,b.id).kind == "download", "remote descendant")
	check(Planner.classify(graph,b.id,a.id).kind == "upload", "local descendant")
	check(Planner.classify(graph,b.id,b.id).kind == "same", "same revision")
	check(Planner.classify(graph,b.id,c.id).kind == "conflict", "siblings retained")
	check(Planner.classify([b],b.id,a.id).kind == "unknown", "missing parent unknown")
	check(Planner.classify([b,a],a.id,b.id).kind == "download", "out of order completed")
	check(Planner.classify([a,a,b],a.id,b.id).kind == "download", "identical replay")
	var mutated := a.duplicate(true); mutated.digest = "f".repeat(64)
	check(Planner.classify([a,mutated,b],a.id,b.id).kind == "invalid", "duplicate id immutable")
	var other := c.duplicate(true); other.journey = "2".repeat(32)
	check(Planner.classify([a,other],a.id,other.id).kind == "invalid", "wrong journey")
	var cycle_a := a.duplicate(true); cycle_a.parent = b.id
	check(Planner.classify([cycle_a,b],a.id,b.id).kind == "invalid", "cycles rejected")
	check(Planner.classify([a,cycle_a,b],a.id,a.id).kind == "invalid", "conflicting duplicate rejected before cycle")
	check(Planner.classify([{"id":a.id}],a.id,a.id).kind == "invalid", "malformed rejected")
	var large := a.duplicate(true); large.size = 16777217
	check(Planner.classify([large],a.id,a.id).kind == "invalid", "oversized rejected")
	check(Planner.payload_matches(a,PackedByteArray([1])), "verified payload")
	check(not Planner.payload_matches(a,PackedByteArray([2])), "corruption rejected")
	check(Planner.valid_id(Planner.new_id()), "generated identity")
	# Explicit compare-and-swap decision is advisory only. The provider must implement it atomically.
	check(Planner.cas_allowed("opaque-old","opaque-old") and not Planner.cas_allowed("opaque-old","opaque-new"), "stale CAS rejected")
	check(not Planner.cas_allowed("", ""), "missing CAS token rejected")
	print("Sync planner checks %d failures %d" % [checks,failures]); quit(1 if failures else 0)
