extends RefCounted
## A deliberately small, bounded JSON protocol. No objects are decoded.
const VERSION := 2
const LIMIT := 512
const MAX_SEQ := 2147483647

static func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and float(value) == floorf(float(value)) and float(value) >= low and float(value) <= high

static func _number(value: Variant, bound: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and absf(float(value)) <= bound

static func _valid(m: Dictionary) -> bool:
	if not _integer(m.get("v"), VERSION, VERSION) or m.get("t") is not String:
		return false
	var keys: Array = []
	match m.t:
		"hello":
			keys = ["v","t","nonce"]
			if not _integer(m.get("nonce"),1,MAX_SEQ): return false
		"input":
			keys = ["v","t","seq","dx","dy"]
			if not _integer(m.get("seq"),0,MAX_SEQ) or not _number(m.get("dx"),1) or not _number(m.get("dy"),1): return false
			if Vector2(float(m.dx),float(m.dy)).length_squared() > 1.002001: return false
		"welcome":
			keys = ["v","t","id","x","y","hx","hy","seed"]
			if not _number(m.get("hx"),100000) or not _number(m.get("hy"),100000) or not _integer(m.get("seed"),-2147483647,2147483647): return false
			if not _integer(m.get("id"),1,2) or not _number(m.get("x"),100000) or not _number(m.get("y"),100000): return false
		"state":
			keys = ["v","t","seq","x","y","hx","hy"]
			if not _number(m.get("hx"),100000) or not _number(m.get("hy"),100000): return false
			if not _integer(m.get("seq"),0,MAX_SEQ) or not _number(m.get("x"),100000) or not _number(m.get("y"),100000): return false
		"ping", "pong":
			keys = ["v","t","seq"]
			if not _integer(m.get("seq"),0,MAX_SEQ): return false
		_:
			return false
	if m.size() != keys.size(): return false
	for key: String in keys:
		if not m.has(key): return false
	return true

static func encode(m: Dictionary) -> PackedByteArray:
	if not _valid(m): return PackedByteArray()
	var out := JSON.stringify(m).to_utf8_buffer()
	return out if out.size() <= LIMIT else PackedByteArray()

static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > LIMIT: return {}
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_utf8()) != OK: return {}
	var decoded: Variant = parser.data
	if decoded is not Dictionary or not _valid(decoded): return {}
	return decoded
