extends RefCounted

# One row = bank instrument, semitones above its root, gain in dB, onset in seconds.
# Grouping the note shapes with their IDs makes it possible to audition the
# entire foley and notification set without booting a character or a map.
const NOTES := {
	"swing": [["swish",2,-9.0,0]],
	"shoot": [["twang",0,-10,0],["swish",8,-14,.018]],
	"cast": [["ring",-7,-13,0],["swish",-3,-11,.04]],
	"hit": [["smash",3,-7,0],["wood",7,-12,.013]],
	"hurt": [["smash",-5,-6,0],["grit",2,-11,.018]],
	"critical": [["smash",0,-7,0],["iron",1,-11,0],["glass",7,-17,.035]],
	"parry": [["iron",0,-10,0],["ring",7,-8,.032]],
	"block": [["wood",-5,-8,0],["iron",-12,-14,.02]],
	"dodge": [["swish",-1,-12,0],["step",5,-15,.155]],
	"jump": [["step",4,-14,0],["swish",7,-18,.04]],
	"enemy": [["grit",-7,-14,0],["knell",-4,-15,.07]],
	"warning": [["twang",-8,-8,0],["ring",-2,-10,.065]],
	"death": [["knell",-7,-9,0],["bow",-1,-15,.36],["bow",-7,-13,.95]],
	"kill": [["grit",-4,-10,0],["skin",-3,-15,.06]],
	"loot": [["chink",-6,-12,0],["glass",7,-18,.054]],
	"victory": [["skin",3,-12,0],["wire",0,-11,0],["wire",7,-10,.175],["glass",0,-10,.33],["choir",4,-14,.36]],
	"blackout": [["heart",-3,-11,0],["glass",-12,-13,.42]],
	"concord": [["glass",-12,-11,0],["glass",-10,-13,.14],["glass",-6,-13,.28],["glass",-5,-13,.42],["glass",0,-11,.64]],
	"phase": [["skin",-5,-10,0],["knell",0,-11,.03],["iron",-6,-12,.21]],
	"quest": [["wire",0,-10,0],["wire",4,-11,.13],["wire",7,-12,.26],["glass",0,-11,.52],["choir",7,-14,.54]],
	"level": [["glass",-12,-12,0],["glass",-5,-13,.11],["glass",2,-12,.20],["glass",4,-11,.34],["choir",0,-13,.23]],
	"mark": [["ring",-5,-12,0],["glass",4,-15,.08]],
	"heal": [["drop",-4,-13,0],["ring",4,-14,.09]],
	"paradise": [["choir",0,-13,0],["swell",7,-15,.1],["glass",-5,-10,.5],["glass",2,-12,.94],["swell",1,-14,1.34]],
	"sacrifice": [["bow",0,-11,0],["wire",7,-11,.19],["wire",3,-11,.68],["wire",2,-13,1.01],["wire",0,-14,1.48]],
	"ascension": [["glass",-12,-12,0],["glass",-10,-14,.17],["glass",-6,-13,.38],["glass",-1,-12,.77],["choir",0,-12,.93]],
	"pick": [["grit",9,-15,0],["wire",7,-17,.055]],
	"chop": [["wood",-5,-8,0],["grit",2,-13,.044]],
	"mine": [["smash",5,-10,0],["iron",-7,-14,.014]],
	"fish": [["sizzle",5,-18,0],["drop",-9,-13,.07],["drop",1,-13,.20]],
	"plant": [["step",-4,-9,0],["grit",7,-14,.036]],
	"harvest": [["grit",7,-13,0],["wire",7,-15,.12]],
	"place": [["wood",-3,-11,0],["step",-3,-10,.035]],
	"remove": [["wood",1,-11,0],["grit",2,-10,.035]],
	"craft": [["wood",-2,-14,0],["iron",-8,-16,.095],["wire",7,-15,.21]],
	"cook": [["wood",3,-15,0],["sizzle",0,-16,.026],["drop",4,-17,.36]],
	"pour": [["drop",-12,-14,0],["drop",-7,-13,.075],["drop",-4,-12,.16],["wood",7,-16,.4]],
	"eat": [["wood",9,-15,0],["grit",8,-12,.026],["drop",-8,-16,.185]],
	"coin": [["chink",-2,-14,0],["chink",2,-13,.058],["ring",5,-17,.074]],
	"homecoming": [["wire",0,-16,0],["wire",2,-18,.17],["wire",7,-16,.38],["glass",-8,-15,.69]],
	"talk": [["wire",7,-18,0]],
	"door": [["wood",0,-14,0],["grit",-4,-17,.026],["wood",-7,-12,.224]],
	"travel": [["swish",-7,-14,0],["swell",0,-13,.03],["glass",-5,-14,.29]],
	"sleep": [["wire",7,-14,0],["wire",4,-15,.32],["wire",0,-16,.65]],
	"save": [["wire",0,-16,0],["glass",-5,-17,.112]],
	"ui": [["rim",6,-20,0],["ring",7,-24,.008]],
	"error": [["wood",-4,-15,0],["wood",-7,-16,.11]],
}
const CRITICAL := ["parry","warning","death","phase","hurt"]
const UI := ["ui","error","save","talk","coin","mark","level","quest"]
const TIMEOUTS := {"swing":.12, "hit":.06, "hurt":.09, "kill":.1, "loot":.13, "warning":.12,
	"ui":.044, "coin":.13, "victory":1.5, "quest":.42, "death":2.0, "phase":.62, "level":.8}
const ORGANIC := ["swing","shoot","hit","hurt","kill","enemy","dodge","chop","mine","plant","pick","harvest","place","remove","door","eat"]
