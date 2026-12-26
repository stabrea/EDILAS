extends RefCounted
## Situational guidance uses deliberate events and does not grant progress.
const State = preload("res://core/state.gd")

static func cue(s: State, key: Dictionary, gamepad: bool, touch: bool = false, use_3d: bool = false) -> String:
	if s.mode == "arena" or not s.flags.get("hints",true):
		return ""
	if s.battle.aggro:
		if s.hp <= s.max_hp*0.35 and s.count("poultice")>0:
			return _once(s,"aid","%s   Open your pack to bind wounds with a poultice." % key.inventory)
		if not _seen(s,"combat"):
			if touch:
				return _once(s,"combat","Draw your weapon. Hold Strike for a combo. Roll to dodge." if s.weapon=="dual" else "Draw your weapon. Hold Strike for a combo. Tap Guard to parry.")
			return _once(s,"combat","Hold %s to strike. Roll with %s or tap %s to parry." % [key.attack,key.dodge,key.guard])
	if s.mode == "room":
		if s.place == "tavern":
			return _once(s,"inn","Cook at the stove, then list a dish at Harold’s counter.")
		if s.place == "home" and s.story.get("ember",false):
			var door := "front" if use_3d else "bottom"
			if not s.story.get("water",false):
				var direction := "northeast" if use_3d and s.flags.get("southbank",false) else "east"
				return _once(s,"return","Leave by the %s door. The well is %s of the house." % [door,direction])
			return _once(s,"return","Leave by the %s door. Your chest and stove are here." % door)
	elif s.mode == "field":
		if s.elapsed < 12.0 and not _seen(s,"wake"):
			if touch:
				return _once(s,"wake","Drag the stick to move. Swipe to look. Pinch to zoom.")
			return _once(s,"wake",("Left stick" if gamepad else "Arrow keys") + " to move. Follow the gold arrow. %s opens your map." % key.map)
		if s.story.get("water",false) and s.story.get("ember",false) and not s.story.clears.has(0):
			return _once(s,"meal","Mine provisions · Cook one carrot and one herb at a stove.")
		if s.chapter >= 2 and s.region == 0:
			return _once(s,"mine","The old lift is working. Nell needs a witness below the fifth floor.")
		if s.level >= 3 and s.mark.points >= 3:
			return _once(s,"stats","Your Mark holds unused points. %s opens your attributes." % key.mark)
		if s.visited.get("town1",false):
			return _once(s,"travel","The map links towns you’ve visited. Travel takes 30 minutes.")
	elif s.mode == "dungeon":
		if not _seen(s,"shrine"):
			if touch:return _once(s,"shrine","Follow the gold arrow. Tap the map to find the shrine.")
			return _once(s,"shrine","Follow the arrow to the shrine. %s shows the room layout and cache." % key.map)
		if s.place == "strata":
			return _once(s,"evidence","Look for a ledger in every gallery. Three related accounts make a case.")
	return ""

static func _seen(s: State, id: String) -> bool:
	return s.flags.get("lessons",{}).has(id)

static func _once(s: State, id: String, text: String) -> String:
	if _seen(s,id):
		return ""
	s.flags.get_or_add("lessons",{})[id] = true
	return text
