extends RefCounted
## Character colors follow the hand-painted portraits and the Haven sprite sheet.
## Parts are indexed by their stationary joint, in local coordinates.
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const BRASS := "ecb05b"
const LEATHER := "62382e"
const WHITE := "ffebbf"
const BLACK := "281e35"
const STEEL := "93acba"
const CLOTHES := {
	"marcus":["23616b","c37a3a","798ca4","c6794c","hunter"],
	"martha":["9f4f3d","66946e","79392d","e59465","apron"],
	"lily":["4b8058","d26479","99602e","cf8150","flowers"],
	"thomas":["3b6992","e09b46","d7ccb1","935042","chain"],
	"garrett":["914336","8994af","322738","8d4c3f","smith"],
	"eldric":["664798","649bba","eee3cf","df9464","wizard"],
	"elena":["e6d8b7","358489","35263a","9d523a","doctor"],
	"rosalind":["b8536b","cb9849","78372d","edaa82","glasses"],
	"silas":["5084a9","daa14e","7b4134","bb6c44","angler"],
	"harold":["984e30","d39749","886059","e89975","inn"],
	"grimm":["6d7996","bf313f","8a5a4b","c07346","forge"],
	"steel":["758296","c98537","463241","bb6f49","guard"],
	"wanderer":["523a78","33828a","2c243d","ba6943","hood"],
	"server":["598a64","bd783a","9e7a73","be7545","apron"],
	"cleaner":["416f98","d6c6ac","42334d","9b4b3b","inn"],
	"local_florist":["b65351","60a89c","532434","ce8755","flowers"],
	"local_woodman":["307071","e69642","99543b","9f5742","hunter"],
	"patron0":["327275","487da6","bd7737","994e42","apron"],
	"patron1":["985040","d6c6ac","4f3b66","da8c66","hood"],
	"patron2":["528261","bd7737","d6c6ac","bb6642","smith"],
	"patron3":["bd7737","d84137","985040","ed9b77","chain"],
	"patron4":["c95d72","528261","d6c6ac","854334","glasses"],
	"patron5":["487da6","4f3b66","42334d","da8c66","guard"],
	"patron6":["7451a0","717f9f","9e7a73","c4774a","angler"],
	"patron7":["4f3b66","c95d72","985040","d98b65","inn"],
	"worker0":["528261","bd7737","9e7a73","994e42","hunter"],
	"worker1":["985040","487da6","bd7737","c6794c","smith"],
	"worker2":["bd7737","487da6","42334d","8e443e","flowers"],
	"worker3":["717f9f","327275","d6c6ac","e18d66","guard"]
}

static func _shade(code: String, shade: float) -> String:
	var c := Color(code)
	return (c.darkened(-shade) if shade < 0.0 else c.lightened(shade)).to_html(false)

static func _face(m: Ink, hair: String, skin: String, scarf: String, role: String, base: String) -> void:
	if role=="hood":
		m.loft([[-0.195,0.24,0.21,0,0],[-0.04,0.264,0.257,0,0],[0.144,0.22,0.22,0,-0.024],
				[0.225,0.176,0.155,0,-0.065],[0.31,0.015,0.018,0,-0.14]],Color(scarf),10)
		m.oval(Vector3(0,-0.018,0.145),Vector3(0.181,0.177,0.122),"161929",10,7)
		m.ring(Vector3(0,-0.01,0.209),Vector2(0.163,0.163),0.011,BRASS)
		for s: float in [-1.0,1.0]:
			m.oval(Vector3(s*0.067,-0.017,0.261),Vector3(0.024,0.04,0.015),"fff8a6",6,4)
		return
	# Narrow jaw, swept cheek, ears, brow and a raised triangular nose.
	m.loft([[-0.194,0.065,0.07,0,0.05],[-0.15,0.139,0.139,0,0.035],[-0.049,0.187,0.185,0,0.012],
			[0.082,0.184,0.179,0,0],[0.147,0.147,0.14,0,-0.012],[0.176,0.094,0.08,0,-0.012]],Color(skin),12)
	m.oval(Vector3(0,-0.037,0.188),Vector3(0.03,0.041,0.032),_shade(skin,0.13),6,4)
	var gentle := role in ["doctor","flowers","apron","glasses"]
	var beard := role in ["hunter","chain","smith","wizard","forge","inn","angler"]
	for sign_x: float in [-1.0,1.0]:
		m.oval(Vector3(0.18*sign_x,-0.017,-0.008),Vector3(0.038,0.058,0.041),skin,6,4)
		if gentle:
			m.oval(Vector3(0.205*sign_x,-0.08,0.012),Vector3(0.018,0.027,0.015),BRASS,5,3)
		var eye := Vector3(0.072*sign_x,0.003,0.176)
		m.oval(eye,Vector3(0.037,0.022,0.014),WHITE,6,3)
		m.oval(eye+Vector3(0,0,0.011),Vector3(0.018,0.025,0.012),BLACK,6,4)
		m.oval(eye+Vector3(-0.005,0.009,0.02),Vector3.ONE*0.007,"fff9de",4,3)
		m.rod(eye+Vector3(0.037*sign_x,0.043,-0.025),eye+Vector3(-0.037*sign_x,0.028,0.015),0.007,0.012,_shade(hair,-0.37),4)
		m.rod(Vector3(0,-0.096,0.191),Vector3(0.049*sign_x,-0.09,0.179),0.008,0.006,"602f39",5)
		if role in ["glasses","doctor","chain"]:
			m.ring(eye+Vector3(0,0,0.03),Vector2(0.061,0.054),0.008,BRASS)
			m.rod(Vector3(0,0.01,0.204),Vector3(0.021*sign_x,0.01,0.204),0.006,0.006,BRASS,4)
		if beard:
			m.tube([Vector3(0.16*sign_x,0.003,0.059),Vector3(0.141*sign_x,-0.101,0.081),
					Vector3(0.06*sign_x,-0.16,0.135),Vector3(0,-0.22,0.134)],[0.025,0.048,0.06,0.01],Color(hair),6)
			m.rod(Vector3(0,-0.064,0.202),Vector3(sign_x*0.104,-0.088,0.157),0.022,0.012,_shade(hair,0.08),6)
	if role=="wizard":
		m.loft([[-0.38,0.012,0.015,0,0.238],[-0.244,0.083,0.049,0,0.175],
				[-0.158,0.136,0.09,0,0.124],[-0.102,0.1,0.036,0,0.155]],Color(hair),8)
	# The hairline is tilted backwards to reveal the forehead.
	m.oval(Vector3(0,0.091,-0.055),Vector3(0.215,0.178,0.238),hair,10,6,Vector3(-0.28,0,0))
	m.oval(Vector3(-0.036,0.14,0.094),Vector3(0.189,0.094,0.12),hair,9,5,Vector3(-0.28,0,0.4))
	for j: int in 4:
		var x := -0.145+0.082*j
		m.rod(Vector3(x,0.159,0.153),Vector3(x-0.045,0.03+0.018*j,0.136),0.041,0.008,_shade(hair,0.026*j),6)
	if gentle:
		for side: float in [-1.0,1.0]:
			m.oval(Vector3(side*0.16,-0.067,-0.057),Vector3(0.065,0.148,0.074),hair,7,4)
	if role in ["apron","doctor","glasses"]:
		m.oval(Vector3(-0.056,0.193,-0.201),Vector3(0.137,0.13,0.134),hair,8,6)
		m.ring(Vector3(-0.046,0.2,-0.142),Vector2(0.112,0.093),0.018,scarf)
		m.tube([Vector3(-0.2,0.052,0.02),Vector3(-0.13,0.225,0.041),Vector3(0,0.262,0.042),
				Vector3(0.13,0.221,0.043),Vector3(0.199,0.041,0.02)],[0.016],Color(scarf),6)
	if role in ["angler","flowers","wizard"]:
		var wizard := role == "wizard"
		var tone := base if wizard else "e7af56"
		m.loft([[0.134,0.36,0.34,0,0],[0.145,0.39,0.36,0,0],[0.184,0.29,0.27,0,0],[0.203,0.16,0.159,0,0]],Color(tone),14)
		m.loft([[0.156,0.246,0.23,0,0],[0.299,0.2,0.194,-0.022,-0.013],
				[0.422 if wizard else 0.333,0.089 if wizard else 0.153,0.107 if wizard else 0.144,-0.045,-0.038]],Color(tone),12)
		if wizard:
			m.tube([Vector3(-0.045,0.411,-0.038),Vector3(-0.012,0.522,-0.04),Vector3(0.134,0.474,-0.036)],
					[0.092,0.053,0.004],Color(base),8)
		m.loft([[0.186,0.25,0.234,0,0],[0.235,0.24,0.226,-0.012,-0.003]],Color(scarf),12)
		if role=="flowers":
			for j: int in 5:
				var delta := Vector2.from_angle(j*TAU/5.0)*0.041
				m.oval(Vector3(-0.16+delta.x,0.22+delta.y,0.191),Vector3(0.028,0.028,0.021),"fa88a4",5,3)
			m.oval(Vector3(-0.16,0.22,0.212),Vector3(0.029,0.029,0.021),"fff5a1",5,3)
	if role in ["guard","forge"]:
		m.loft([[0.046,0.231,0.212,0,0],[0.17,0.22,0.21,0,0],[0.289,0.103,0.105,0,-0.049]],Color(STEEL),12)
		m.loft([[0.063,0.241,0.221,0,0],[0.082,0.241,0.221,0,0]],Color(BRASS),12)
		m.rod(Vector3(0,0.275,-0.037),Vector3(0,0.463,-0.092),0.06,0.005,scarf)
	if role=="smith":
		for side: float in [-1.0,1.0]:
			m.oval(Vector3(side*0.087,0.129,0.183),Vector3(0.076,0.066,0.057),BLACK,7,5)
			m.ring(Vector3(side*0.087,0.129,0.226),Vector2(0.062,0.051),0.01,BRASS)

static func _garment(m: Ink, base: String, accent: String, skin: String, role: String, seated: bool) -> void:
	var fitted := role in ["apron","flowers","glasses","doctor"]
	var armored := role in ["hunter","guard","forge"]
	var waist := 0.167 if fitted else 0.208
	var shoulder := 0.25 if fitted else 0.274
	var skirt := 0.27 if not seated else 0.212
	var hem := (-0.32 if fitted or role=="wizard" else -0.105) if not seated else -0.04
	m.loft([[hem,skirt,0.183,0,-0.012],[0.0,0.214,0.155,0,0],[0.155,waist-0.005,0.131,0,0],
			[0.356,shoulder,0.178,0,0.006],[0.48,shoulder,0.138,0,0],[0.555,0.13,0.099,0,0]],Color(base))
	m.loft([[hem,skirt+0.002,0.186,0,-0.012],[hem+0.027,skirt,0.183,0,-0.012]],Color(accent))
	m.rod(Vector3(0,0.494,0),Vector3(0,0.666,0.01),0.093,0.085,skin,10)
	if role in ["apron","smith","doctor","inn"]:
		var fabric := LEATHER if role=="smith" else WHITE
		m.quad(Vector3(-0.134,0.14,0.158),Vector3(0.134,0.14,0.158),
				Vector3(0.139,0.415,0.206),Vector3(-0.139,0.415,0.206),Color(fabric))
		m.quad(Vector3(-0.18,hem-0.028,0.206),Vector3(0.18,hem-0.028,0.206),
				Vector3(0.134,0.084,0.168),Vector3(-0.134,0.084,0.168),Color(fabric))
		for d: float in [-1.0,1.0]:
			m.rod(Vector3(d*0.134,0.41,0.192),Vector3(d*0.17,0.503,0.092),0.017,0.015,fabric,5)
	else:
		for d: float in [-1.0,1.0]:
			m.rod(Vector3(d*0.21,0.47,0.12),Vector3(0,0.281,0.195),0.014,0.01,accent,6)
		m.oval(Vector3(0,0.276,0.19),Vector3(0.038,0.057,0.018),BRASS,6,4)
		m.oval(Vector3(0,0.28,0.207),Vector3(0.018,0.029,0.009),"91ecdc",5,3)
	m.loft([[0.064,waist+0.044,0.173,0,0],[0.144,waist+0.026,0.166,0,0]],Color(LEATHER),12)
	m.box(Vector3(0,0.104,0.171),Vector3(0.092,0.076,0.021),BRASS)
	m.box(Vector3(0,0.104,0.183),Vector3(0.052,0.037,0.012),LEATHER)
	m.oval(Vector3(waist+0.02,0.062,0.092),Vector3(0.062,0.094,0.072),"874f34",7,4)
	m.oval(Vector3(waist+0.02,0.08,0.156),Vector3.ONE*0.015,BRASS,5,3)
	m.loft([[0.45,0.212,0.18,0,0.006],[0.495,0.253,0.177,0,0],[0.557,0.183,0.141,0,0],[0.596,0.131,0.127,0,0]],Color(accent),12)
	if armored or role in ["wizard","hood","chain"]:
		m.loft([[hem-0.093,0.263,0.069,0,-0.211],[0.316,0.248,0.058,0,-0.173],
				[0.496,0.215,0.088,0,-0.105]],Color(_shade(base,-0.16)),10)
		m.rod(Vector3(-0.19,0.442,-0.215),Vector3(0.19,0.442,-0.215),0.013,0.013,BRASS,5)
	if role=="chain":
		for i: int in range(-4,5):
			m.oval(Vector3(i*0.047,0.348+absf(i)*0.028,0.202-absf(i)*0.011),Vector3.ONE*0.022,BRASS,5,3)

static func build(id: String) -> Dictionary:
	var spec: Array = CLOTHES.get(id,CLOTHES.harold)
	var base: String = spec[0]
	var accent: String = spec[1]
	var hair: String = spec[2]
	var skin: String = spec[3]
	var role: String = spec[4]
	var seated := id.begins_with("patron") or id.begins_with("local_")
	var armored := role in ["hunter","guard","forge"]
	var m := Ink.new()
	var parts := {}
	_garment(m,base,accent,skin,role,seated)
	parts.body = [Vector3(0,0.78,0),m.finish()]
	_face(m,hair,skin,accent,role,base)
	parts.head = [Vector3(0,0.77,0.022),m.finish()]
	for side: float in [-1.0,1.0]:
		var suffix := "_l" if side<0 else "_r"
		m.rod(Vector3(0,0.014,0),Vector3(0,-0.311,0),0.093,0.075,base,8)
		m.oval(Vector3.ZERO,Vector3(0.124,0.105,0.128) if armored else Vector3(0.102,0.09,0.106),STEEL if armored else base,8,5)
		m.rod(Vector3(0,-0.066,0),Vector3(0,-0.088,0),0.111 if armored else 0.092,0.108 if armored else 0.088,BRASS if armored else accent,9)
		parts["arm"+suffix] = [Vector3(0.253*side,0.43,0),m.finish()]
		m.rod(Vector3(0,0.02,0),Vector3(0,-0.241,0.018),0.075,0.053,LEATHER if armored else skin)
		m.rod(Vector3(0,-0.176,0.01),Vector3(0,-0.22,0.018),0.069,0.063,accent)
		m.oval(Vector3(0,-0.286,0.027),Vector3(0.057,0.094,0.063),skin,7,5)
		m.rod(Vector3(-0.024*side,-0.234,0.065),Vector3(-0.052*side,-0.304,0.091),0.024,0.017,skin,5)
		for f: int in 4:
			var p := Vector3(side*0.01,-0.32,-0.012+0.028*f)
			m.rod(p,p+Vector3(-0.028*side,-0.064+absf(f-1.5)*0.009,0),0.014,0.011,skin,5)
		parts["wrist"+suffix] = [Vector3(0,-0.294,0),m.finish()]
		m.rod(Vector3(0,0.041,0),Vector3(0,-0.333,0),0.113,0.081,"393448",8)
		m.oval(Vector3(0,-0.322,0),Vector3(0.086,0.082,0.094),LEATHER,7,4)
		parts["leg"+suffix] = [Vector3(0.119*side,-0.025,0),m.finish()]
		m.rod(Vector3(0,0.021,0),Vector3(0,-0.353,0),0.087,0.065,"523332",8)
		m.rod(Vector3(0,-0.033,0),Vector3(0,-0.084,0),0.102,0.094,"835039",8)
		m.oval(Vector3(0,-0.356,0.047),Vector3(0.087,0.073,0.16),LEATHER,8,6)
		m.oval(Vector3(0,-0.404,0.045),Vector3(0.09,0.024,0.154),"352132",8,4)
		parts["shin"+suffix] = [Vector3(0,-0.326,0),m.finish()]
	if seated or id=="wanderer":
		m.rod(Vector3(0,-0.318,0.095),Vector3(0,-0.18,0.095),0.074,0.081,"96603d",9)
		m.rod(Vector3(0,-0.187,0.095),Vector3(0,-0.172,0.095),0.086,0.086,BRASS,9)
		m.rod(Vector3(0,-0.172,0.095),Vector3(0,-0.168,0.095),0.066,0.066,"542933",9)
		m.rod(Vector3(0,-0.312,0.095),Vector3(0,-0.297,0.095),0.079,0.081,BRASS,9)
		m.tube([Vector3(0,-0.201,0.036),Vector3(0,-0.221,-0.026),Vector3(0,-0.287,-0.026),
				Vector3(0,-0.301,0.036)],[0.013],Color(BRASS),6)
		m.oval(Vector3(0,-0.169,0.095),Vector3(0.067,0.017,0.067),"ffde9c",8,4)
		parts.cup = [Vector3.ZERO,m.finish()]
		m.rod(Vector3(0,-0.27,0.005),Vector3(0,-0.183,0.165),0.012,0.009,BRASS,5)
		m.oval(Vector3(0,-0.17,0.186),Vector3(0.032,0.016,0.05),BRASS,7,4)
		parts.spoon = [Vector3.ZERO,m.finish()]
	return parts
