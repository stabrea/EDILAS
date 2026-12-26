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
	"rowan":["175360","f9b552","733a26","bb754d","angler"],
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

const Anatomy=preload("res://pilgrimage3d/resident_anatomy.gd")

static func build(id: String, mobile := false) -> Dictionary:
	var spec: Array = CLOTHES.get(id,CLOTHES.harold)
	if id.begins_with("vendor_"):
		var i:=int(id.get_slice("_",1))
		var lane=preload("res://community/northgate.gd")
		spec=lane.PALETTES[i].duplicate()
		spec.append(lane.TRADERS[i][8])
	var seated := id.begins_with("patron") or id.begins_with("local_")
	var m := Ink.new()
	var parts := {}
	Anatomy.garment(m,spec,seated)
	parts.body = [Vector3(0,.836,0),m.finish()]
	var anchors := Anatomy.face(m,id,spec)
	parts.head = [Vector3(0,.738,-.053),Anatomy.finish_face(m,anchors)]
	Anatomy.limbs(m,parts,spec,mobile)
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
