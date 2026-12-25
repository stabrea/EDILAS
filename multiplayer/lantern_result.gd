extends RefCounted
## Short-lived host decisions, independent for each button. No guest text or
## world IDs on the wire. Older surveys have no marker and older guests skip it.
enum { NONE, HEALED, FULL, FAR, BLOCKED, RESTING, CASTING,
	HIT, EMPTY, SAFE, RECOVERING, MISSED, COVER, MENDING, CHARGING }
const MESSAGES := [
	"", "Mend +%s HP", "Mend · HP full", "Mend · Move closer", "Mend · Path blocked",
	"Mend · Recharging", "Mend · Finish cast", "Cast · %s damage", "Cast · No foe in reach",
	"Cast · Safe zone", "Cast · Recharging", "Cast · Target lost", "Cast · Path blocked",
	"Cast · Mending", "Cast · Charging"
]
const TAG := 0x4c31
const DURATION := 2.2
const MEND := 104
const CAST := 109
const SLOT := 114

var code := NONE
var amount := 0.0
var at := 0.0
var target := ""

func record(now: float, outcome: int, value := 0.0, foe := "") -> void:
	code = outcome
	amount = value
	at = now
	target = foe

func write(data: PackedByteArray, offset: int, now: float) -> void:
	var age := maxf(now-at,0.0)
	if code==NONE or age>=DURATION: return
	data[offset] = code
	data.encode_u16(offset+1,clampi(roundi(amount*100),0,2700))
	data.encode_u16(offset+3,floori(age*1000))

static func read(data: PackedByteArray, offset: int) -> Dictionary:
	var kind := data[offset]
	if offset==MEND and (kind<HEALED or kind>=HIT): return {}
	if offset==CAST and (kind<HIT or kind>=MESSAGES.size()): return {}
	var value := data.decode_u16(offset+1)
	var age := data.decode_u16(offset+3)*0.001
	if age>=DURATION: return {}
	var text: String = MESSAGES[kind]
	var success := kind==HEALED or kind==HIT
	if success:
		if kind==HEALED and value>700: return {}
		if kind==HIT and (value<500 or value>2700 or value%100!=0): return {}
		text = text % (String.num(value*0.01,2).trim_suffix(".0") if value else "<0.01")
	elif value: return {}
	return {"label":text,"age":age,"success":success,"charging":kind==CHARGING}
