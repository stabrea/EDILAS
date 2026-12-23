extends RefCounted
## A short ancestry trail travels inside the existing archive. It is a hint for
## comparing copies, never an identity credential, lock or permission to replace.
const Planner = preload("res://sync/planner.gd")
const State = preload("res://core/state.gd")
const FIELD := "_transfer_trail_v1"
const META := &"_edilas_transfer_trail"
const KEEP := 16

static func valid(nodes: Variant) -> bool:
	if nodes is not Array or nodes.is_empty() or nodes.size()>KEEP:
		return false
	var seen := {}
	var previous := ""
	var journey := ""
	for row: Variant in nodes:
		if not Planner.valid_record(row) or seen.has(row.id):
			return false
		if journey.is_empty():
			journey = row.journey
		elif row.parent!=previous or row.journey!=journey:
			return false
		previous = row.id
		seen[row.id] = true
	return not seen.has(nodes[0].parent)

static func get_trail(state: State) -> Array:
	if not state or not state.has_meta(META):
		return []
	var nodes: Variant = state.get_meta(META)
	return nodes if valid(nodes) else []

static func _content(data: Dictionary) -> PackedByteArray:
	# A transfer can change slot, folder and generation without changing play.
	var snapshot := data.duplicate()
	snapshot.erase("slot")
	return var_to_bytes(snapshot)

static func prepare(state: State,data: Dictionary) -> Array:
	var nodes := get_trail(state).duplicate()
	var raw := _content(data)
	if raw.is_empty() or raw.size()>Planner.MAX_PAYLOAD:
		return []
	var digest := Planner.digest_payload(raw)
	if not nodes.is_empty() and nodes.back().digest==digest:
		return nodes
	var journey: String = nodes.back().journey if not nodes.is_empty() else Planner.new_id()
	var parent: String = nodes.back().id if not nodes.is_empty() else ""
	nodes.append({"journey":journey,"id":Planner.new_id(),"parent":parent,"digest":digest,"size":raw.size()})
	if nodes.size()>KEEP:
		nodes.pop_front()
	return nodes

static func restore(state: State,data: Dictionary,legacy: PackedByteArray) -> void:
	var nodes: Variant = data.flags.get(FIELD)
	data.flags.erase(FIELD)
	var raw := _content(data)
	if raw.is_empty() or raw.size()>Planner.MAX_PAYLOAD:
		return
	if valid(nodes) and Planner.payload_matches(nodes.back(),raw):
		state.set_meta(META,nodes)
	else:
		# Legacy transfers can prove an exact file match, nothing earlier.
		# This also detaches stale metadata if an older build edited a record.
		var fingerprint := legacy.hex_encode()
		state.set_meta(META,[{"journey":fingerprint.left(32),"id":fingerprint.right(32),"parent":"",
			"digest":Planner.digest_payload(raw),"size":raw.size()}])

static func compare(local: Array, incoming: Array) -> String:
	if not valid(local) or not valid(incoming):
		return "unknown"
	if local.back().journey!=incoming.back().journey:
		return "unrelated"
	# Trim both tails to an actual shared revision. After pruning, a missing
	# ancestor cannot prove that either player branched or played further.
	var positions := {}
	for i in local.size():
		positions[local[i].id] = i
	var base := -1
	for i in range(incoming.size()-1,-1,-1):
		if positions.has(incoming[i].id):
			base = i
			break
	if base<0:
		return "unknown"
	var at: int = positions[incoming[base].id]
	if local[at]!=incoming[base]:
		return "unknown"
	var records: Array = local.slice(at)
	records[0] = records[0].duplicate()
	records[0].parent = ""
	records.append_array(incoming.slice(base+1))
	var result := Planner.classify(records,local.back().id,incoming.back().id)
	match result.kind:
		"download": return "newer"
		"upload": return "older"
		"same": return "same"
		"conflict": return "parallel"
	return "unknown"
