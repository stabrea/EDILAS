extends RefCounted
## Pure advisory revision planning. No network, archive writes or authentication.
## IDs are independent of local slot numbers and save-generation counters.
const MAX_RECORDS := 4096
const MAX_PAYLOAD := 16 * 1024 * 1024
const MAX_TOKEN := 1024

static func valid_id(value: Variant) -> bool:
	if value is not String or value.length() != 32:
		return false
	for i: int in value.length():
		if not ((value.unicode_at(i) >= 48 and value.unicode_at(i) <= 57) or (value.unicode_at(i) >= 97 and value.unicode_at(i) <= 102)):
			return false
	return true

static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func _digest_ok(value: Variant) -> bool:
	if value is not String or value.length() != 64:
		return false
	return valid_id(value.substr(0,32)) and valid_id(value.substr(32,32))

static func valid_record(value: Variant) -> bool:
	if value is not Dictionary or value.size() != 5:
		return false
	if not valid_id(value.get("journey")) or not valid_id(value.get("id")):
		return false
	var parent: Variant = value.get("parent")
	if parent is not String or (parent != "" and not valid_id(parent)) or parent == value.id:
		return false
	return _digest_ok(value.get("digest")) and typeof(value.get("size")) == TYPE_INT and value.size > 0 and value.size <= MAX_PAYLOAD

static func digest_payload(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()

static func payload_matches(record: Variant, bytes: PackedByteArray) -> bool:
	return valid_record(record) and bytes.size() == record.size and digest_payload(bytes) == record.digest

static func cas_allowed(expected: String, actual: String) -> bool:
	# Opaque version tokens must be compared by the real provider atomically.
	return not expected.is_empty() and expected.length() <= MAX_TOKEN and expected == actual

static func classify(records: Array, local: String, remote: String) -> Dictionary:
	if records.size() > MAX_RECORDS or not valid_id(local) or not valid_id(remote):
		return {"kind":"invalid"}
	var by_id: Dictionary = {}
	var journey := ""
	for item: Variant in records:
		if not valid_record(item):
			return {"kind":"invalid"}
		if journey.is_empty():
			journey = item.journey
		elif journey != item.journey:
			return {"kind":"invalid"}
		if by_id.has(item.id) and by_id[item.id] != item:
			return {"kind":"invalid"}
		by_id[item.id] = item
	# Reject cycles even if a corrupt branch is not one of the requested heads.
	var checked: Dictionary = {}
	for candidate: String in by_id:
		var chain: Dictionary = {}
		var current := candidate
		while current != "" and by_id.has(current) and not checked.has(current):
			if chain.has(current):
				return {"kind":"invalid"}
			chain[current] = true
			current = by_id[current].parent
		for entry: String in chain:
			checked[entry] = true
	if not by_id.has(local) or not by_id.has(remote):
		return {"kind":"unknown"}
	var ancestry: Dictionary = {}
	for head: String in [local,remote]:
		var visited: Dictionary = {}
		var node := head
		while node != "":
			if visited.has(node):
				return {"kind":"invalid"}
			if not by_id.has(node):
				return {"kind":"unknown"}
			visited[node] = true
			node = by_id[node].parent
		ancestry[head] = visited
	if local == remote:
		return {"kind":"same"}
	if ancestry[remote].has(local):
		return {"kind":"download", "from":remote, "expected_local":local}
	if ancestry[local].has(remote):
		return {"kind":"upload", "from":local, "expected_remote":remote}
	return {"kind":"conflict", "local":local, "remote":remote}
