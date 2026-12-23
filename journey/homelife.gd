extends RefCounted
## Home decoration lives in optional record flags. Visiting an older farmhouse
## shows its original quilt and lit lamps without changing that record.
const State = preload("res://core/state.gd")
const QUILTS := ["Grandmother’s patchwork","River reeds","Midnight stars"]
const QUILT := "farmhouse_quilt"
const LAMPS := "farmhouse_lamps"

static func _home(s: State) -> bool:
	return s != null and s.mode=="room" and s.place=="home"

static func available(s: State) -> bool:
	return _home(s) and s.hp>0 and (s.near("bed") or s.near("hearth"))

static func quilt(s: State) -> int:
	if not _home(s): return 0
	var value: Variant = s.flags.get(QUILT,0)
	if typeof(value)!=TYPE_INT or value<0 or value>=QUILTS.size():
		return 0
	return value

static func lit(s: State) -> bool:
	if not _home(s): return true
	var value: Variant = s.flags.get(LAMPS,true)
	return value if typeof(value)==TYPE_BOOL else true

static func signature(s: State) -> String:
	return ":home:%d:%d"%[quilt(s),int(lit(s))] if _home(s) else ""

static func decorate(s: State, data: Dictionary) -> void:
	if not available(s): return
	var rows: Array = data.rows
	# Keep Sleep first, and Stay up at the bottom. The lamp and bedding
	# controls are explicit requests so a repeated tap cannot undo a choice.
	data.body = "Sleep until seven to heal, grow crops and save."
	var at := rows.size()-1
	var turn := "off" if lit(s) else "on"
	rows.insert(at,s.row("home_decor:lamps:"+turn,"Turn lamps "+turn,"","lantern"))
	for i: int in QUILTS.size():
		var caption: String = QUILTS[i]
		if i==quilt(s): caption += "  ·  On bed"
		rows.insert(at+i+1,s.row("home_decor:quilt:%d"%i,caption,"","bed"))

static func change(s: State, id: String) -> bool:
	if not available(s): return false
	if id=="home_decor:lamps:on" or id=="home_decor:lamps:off":
		var value := id.ends_with(":on")
		if lit(s)==value: return false
		s.flags[LAMPS] = value
		return true
	for i: int in QUILTS.size():
		if id=="home_decor:quilt:%d"%i and quilt(s)!=i:
			s.flags[QUILT] = i
			return true
	return false
