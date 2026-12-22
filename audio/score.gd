extends RefCounted

## One continuous 6/8 transport. Every cue shares D as a tonal centre so the
## tail of a note can ring over a doorway or the first beat of a duel.
const ORBITS := {
	# Scale degrees for each bar, numbered from the tonic = 0.
	"title": [0, 4, 5, 3, 0, 6, 3, 4, 2, 5, 3, 0, 1, 3, 4, 0],
	"town": [0, 3, 5, 4, 0, 2, 3, 4, 5, 2, 3, 0, 1, 3, 4, 0],
	"inn": [0, 0, 3, 4, 0, 5, 1, 4, 3, 0, 3, 4, 0, 3, 4, 0],
	"road": [0, 0, 6, 3, 5, 0, 4, 6, 0, 3, 5, 6, 2, 3, 6, 0],
	"rot": [0, 1, 0, 3, 5, 1, 3, 0, 0, 4, 5, 6, 3, 1, 1, 0],
	"ash": [0, 0, 5, 6, 0, 1, 3, 4, 0, 2, 3, 4, 5, 4, 3, 1],
	"tide": [0, 4, 5, 2, 3, 0, 6, 4, 5, 3, 0, 1, 3, 6, 4, 0],
	"sand": [0, 4, 1, 0, 3, 5, 1, 4, 3, 1, 4, 0, 3, 5, 1, 0],
	"rift": [0, 3, 1, 5, 0, 6, 4, 1, 1, 0, 4, 3, 1, 0, 1, 0],
	"light": [0, 1, 2, 4, 5, 4, 3, 0, 0, 1, 2, 4, 6, 5, 4, 0],
	"deep": [0, 0, 1, 0, 3, 4, 5, 0, 0, 0, 1, 3, 5, 5, 4, 0],
	"gate": [0, 0, 5, 3, 0, 6, 4, 1, 0, 0, 3, 5, 6, 5, 3, 4],
	"titan": [0, 1, 0, 5, 0, 1, 3, 4, 5, 6, 0, 3, 0, 5, 1, 0],
	"source": [0, 0, 6, 3, 0, 1, 4, 5, 2, 3, 4, 0, 1, 3, 6, 0],
}
const PULSE := {
	"title": 1.95, "town": 2.78, "inn": 4.72, "road": 2.23, "rot": 2.34,
	"ash": 2.86, "tide": 2.08, "sand": 2.50, "rift": 1.75, "light": 2.40,
	"deep": 2.42, "gate": 5.3, "titan": 4.27, "source": 4.83,
}
const LAND := ["road","rot","ash","tide","sand","rift","light"]
const IONIAN := [0,2,4,5,7,9,11]
const DORIAN := [0,2,3,5,7,9,10]
const PHRYGIAN := [0,1,3,5,7,8,10]
const AEOLIAN := [0,2,3,5,7,8,10]
const TIDE := [0,2,3,5,7,9,11]
const WASTES := [0,1,4,5,7,8,10]
const VOID := [0,1,3,5,6,8,10]
const LYDIAN := [0,2,4,6,7,9,11]
const MODES := [DORIAN, PHRYGIAN, AEOLIAN, TIDE, WASTES, VOID, LYDIAN]

# Vocal lines. Six pulses per bar, 1 = D4, 8 = D5, zero leaves space.
# The pilgrim's 1,2,5,3 becomes 1,2,flat-5,3 beyond the fracture.
const PILGRIM := [
	[1,0,2,5,0,3], [4,0,0,0,3,2], [1,0,0,6,0,0], [5,0,0,0,0,0],
	[0,0,0,1,2,3], [5,0,0,7,0,5], [6,0,5,4,0,0], [2,0,0,0,0,0],
	[8,0,0,5,0,3], [7,0,0,0,0,0], [6,0,0,4,5,6], [5,0,0,0,0,0],
	[0,0,0,4,0,2], [1,0,0,6,0,0], [5,0,2,3,0,2], [1,0,0,0,0,0],
]
const BALLAD := [
	[3,0,5,8,0,7], [8,0,0,5,0,3], [4,0,5,6,0,4], [5,0,0,0,0,0],
	[1,0,2,5,0,3], [6,0,0,8,0,6], [4,0,0,2,0,4], [5,0,0,0,0,0],
	[8,0,6,4,0,6], [5,0,0,3,0,0], [0,0,0,6,0,4], [2,0,0,5,0,0],
	[3,0,5,8,0,7], [6,0,0,4,0,6], [5,0,2,3,0,2], [1,0,0,0,0,0],
]
const CORRUPTION := [
	[1,0,0,0,0,2], [1,0,0,0,0,0], [0,0,0,0,6,0], [5,0,0,0,0,0],
	[1,0,2,0,0,1], [5,0,0,0,0,0], [4,0,0,2,0,0], [1,0,0,0,0,0],
	[0,0,0,8,0,6], [5,0,0,0,0,0], [0,0,0,0,0,0], [0,0,0,2,0,4],
	[6,0,0,0,5,0], [4,0,0,2,0,0], [0,0,0,0,0,2], [1,0,0,0,0,0],
]
const ARCHITECT := [
	[1,0,0,2,0,0], [3,0,0,0,0,0], [5,0,0,6,0,0], [7,0,0,0,0,0],
	[8,0,0,0,0,0], [0,5,0,0,3,0], [0,4,0,0,2,0], [1,0,0,0,0,0],
	[3,0,0,5,0,0], [6,0,0,4,0,0], [7,0,0,6,0,0], [5,0,0,0,0,0],
	[0,0,0,0,0,0], [8,0,0,7,0,6], [5,0,0,2,0,3], [1,0,0,0,0,0],
]

var theme := "title"
var phase := 0
var region := 0
var night := false
var aggro := false
var pressure := 0.0
var neighbours := 0
var legacy := ""
var stanzas := 0
var renown := 0
var beat := 0
var remaining := 0.0
var _scale: Array = IONIAN

func advance(dt: float, play: Callable) -> void:
	var arena := theme in ["gate","titan","source"]
	pressure = move_toward(pressure, 1.0 if aggro or arena else 0.0, dt*.5)
	remaining -= dt
	if remaining > 0:
		return
	var rate := float(PULSE[theme])
	if arena:
		rate += .30 * clampi(phase-1,0,4)
	else:
		rate = lerpf(rate*(.83 if night else 1.0), maxf(3.9,rate), pressure)
	# Retain fractional time, never dump missed notes after a suspended window.
	remaining = maxf(.0, remaining + 1.0 / rate)
	var bar := (beat / 6) % 16
	var pulse := beat % 6
	var verse := (beat / 96) % 4
	beat = (beat + 1) % 384
	var root: int = ORBITS[theme][bar]
	var village := theme in ["title","town","inn"]
	_scale = IONIAN if village else MODES[region]
	if arena or theme == "deep":
		_scale = PHRYGIAN if region in [1,4,5] else AEOLIAN
	if theme == "source":
		# The mirror takes your own tune. Fragments use the five lands'
		# scales. In the blackout only the heart and Mark answer. The
		# last stand opens on a raised fourth, with five notes in concord.
		if phase == 2:
			_scale = MODES[1 + (bar/2)%5]
		elif phase == 3:
			if pulse == 0:
				play.call("heart", 0, -17.0)
			if pulse == 3 and bar%2 == 0:
				play.call("glass", -12 if bar%4 == 0 else -5, -18.0)
			return
		elif phase >= 4:
			_scale = LYDIAN
	var dark := theme in ["rot","rift","deep","ash"] or arena
	var space := theme in ["title","tide","light","rift","source"]
	var anchor := root if root < 4 else root-7
	var tonic := _pitch(anchor)
	if pulse == 0:
		play.call("bow" if dark or night else "bass", tonic, -16.0)
		if theme != "inn" and (bar % 2 == 0 or space):
			play.call("choir" if space or night else "wire", _pitch(anchor+4), -19.0)
		if arena or theme == "ash":
			play.call("bass", tonic-12, -13.0)
		if arena and (phase > 1 or bar%4 == 0):
			play.call("choir", _pitch(anchor+2), -16.5)
	if arena and pulse == 3:
		play.call("bow", _pitch(anchor+4), -18.0)
		if theme == "source" and phase >= 4:
			play.call("reed", _pitch(anchor+7)-12, -15.0)
		elif phase >= 3:
			play.call("knell", tonic, -19.0)
	# A thumb-picked repeating figure moves across the barline every other verse.
	if village or theme in ["road","sand","tide","light"]:
		var strings: Array = [0,4,7,2,4,7] if verse%2 == 0 else [0,2,4,7,4,2]
		if not night or pulse in [0,2,4]:
			if theme == "inn" or pulse != (bar+verse)%6:
				var note := _pitch(anchor+int(strings[pulse]))
				play.call("wire", note, -15.5 if pulse in [0,3] else -20.0)
		if theme in ["sand","inn"]:
			if pulse in [0,3]:
				play.call("skin" if theme == "inn" else "rim", -5, -21.0)
			elif pulse in [2,5]:
				play.call("rim" if theme == "inn" else "chink", 1, -25.0)
	elif pulse == 3 and not arena:
		play.call("swell" if theme == "rift" else "wire", tonic-5, -21.0)
	if theme == "deep" and pulse == 5 and bar%2 == 1:
		play.call("iron" if region == 0 else "drop", -10, -25.0)
	if theme == "ash" and pulse == 3:
		play.call("skin", -3, -16.0)
	# The final threshold revisits the voices of the towns in order.
	if (theme == "town" and not night) or theme == "light":
		var place := region if theme == "town" else (bar/2)%7
		match place:
			1, 5, 6:
				if pulse == 2 and bar%2 == 0:
					play.call("glass", _pitch(anchor+2), -20.0)
			2:
				if pulse == 3:
					play.call("iron", -8, -24.0)
			3:
				if pulse == 4:
					play.call("reed", _pitch(anchor)-12, -21.0)
			4:
				if pulse in [1,4]:
					play.call("rim", -7, -25.0)
	if theme in ["town","inn"]:
		_community(play,bar,pulse,anchor)
	var line: Array = BALLAD if theme == "inn" else PILGRIM
	if dark:
		line = CORRUPTION
	if theme == "source" and phase < 2:
		line = PILGRIM
	elif (theme == "source" and phase >= 4) or theme == "light" or (theme == "title" and verse%2 == 1):
		line = ARCHITECT
	var lead: int = line[bar][pulse]
	var rest := (verse == 1 and bar in [2,3,6,7,10,11]) or (verse == 3 and bar >= 8)
	if theme in ["deep","road","rot","tide","sand","rift"] and bar in [1,4,5,8,9,12,13]:
		rest = true
	if lead > 0 and not rest:
		var melody := _pitch(lead-1)
		if arena:
			play.call("bow", melody+12, -13.0)
			if phase >= 2:
				play.call("glass", melody, -17.0)
		elif night or space:
			play.call("glass", melody-12 if night else melody, -16.0)
		elif dark:
			play.call("swell" if theme == "rot" else "knell", melody, -19.0)
		else:
			play.call("reed" if verse != 2 else "glass", melody-12, -14.0)
	if pressure > .03:
		var accent := linear_to_db(pressure)
		if pulse in [0,3] or (pulse == 5 and (bar%2==1 or phase >= 2)):
			play.call("skin", -5 if theme == "titan" else 0, accent-11.0)
		if pulse in [1,2,4,5]:
			play.call("sand", 0, accent-24.0)
		if pulse == 3 or (pulse == 2 and bar%4 == 3):
			play.call("rim", -3, accent-17.0)
		if pulse in [0,2,3,5] or phase >= 2:
			var run: Array = [0,2,4,0,4,7] if bar%2 == 0 else [7,4,2,0,2,4]
			var drive := _pitch(anchor+int(run[pulse]))
			play.call("wire", drive, accent-16.0)
			if arena and pulse in [0,3] and bar%4 in [1,2]:
				play.call("reed", drive-12, accent-19.0)

func _community(play: Callable, bar: int, pulse: int, anchor: int) -> void:
	if theme == "inn":
		# More voices join Harold as he learns stanzas. Each verse adds
		# harmony to another bar. The final refrain is shared by the room.
		if pulse == 0 and bar < stanzas:
			play.call("choir", _pitch(anchor+2), -21.0)
		if pulse == 3 and stanzas >= 13:
			play.call("bow", _pitch(anchor+4), -19.0)
		if renown >= 10 and pulse in [1,4]:
			play.call("wood", 3 if pulse == 1 else -1, -24.0)
		if renown >= 25 and pulse == 5 and bar%2 == 1:
			play.call("glass", _pitch(anchor+4)-12, -20.0)
	elif neighbours > 0:
		if pulse == 3:
			play.call("bow", _pitch(anchor+4), -20.0)
		if neighbours >= 3 and pulse == 1 and bar%2 == 0:
			play.call("wire", _pitch(anchor+9), -19.0)
	# The same two notes return in the instrument of the player's choice.
	if bar%8 == 6 and pulse in [0,3]:
		var degree := anchor + (4 if pulse == 0 else 2)
		match legacy:
			"paradise": play.call("choir", _pitch(degree), -16.0)
			"sacrifice": play.call("wire", _pitch(degree)-12, -17.0)
			"ascension": play.call("glass", _pitch(degree), -19.0)

func _pitch(degree: int) -> int:
	return int(_scale[posmod(degree,7)]) + 12*floori(degree / 7.0)
