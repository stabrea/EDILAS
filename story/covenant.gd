extends RefCounted
## Optional rites belong to a single pilgrimage. No purchase can alter
## the seals, Architect pact, ending, companion or permanent Mark statistics.
const State = preload("res://core/state.gd")
const FX = preload("res://combat/effects.gd")
const KEY := &"covenant"
const TERMS := &"nerez_offer"
const NONE := {"rev":0,"met":false,"branch":"open","returns":0,"prayer":"","day":0}
const GIFTS := {
	"lantern":["A lamp for the road","20% exposure resistance","lightning"],
	"hearth":["A fire for the weary","15% faster stamina recovery","campfire"],
	"orchard":["A table for strangers","+1 crop per garden harvest","garden"]
}

static func valid(flags: Dictionary) -> bool:
	if not flags.has(KEY):
		return true
	var c: Variant = flags[KEY]
	if c is not Dictionary or c.size()!=NONE.size():
		return false
	for key: String in NONE:
		if not c.has(key) or typeof(c[key])!=typeof(NONE[key]):
			return false
	if c.branch not in ["open","bound","freed","refused"]:
		return false
	if c.rev<0 or c.rev>2147483647 or c.returns<0 or c.returns>c.rev or c.day<0:
		return false
	if (c.prayer=="")!=(c.day==0) or (c.prayer!="" and not GIFTS.has(c.prayer)):
		return false
	if c.returns>0 and c.branch not in ["bound","freed"]:
		return false
	if c.branch=="freed" and not c.met:
		return false
	return c.prayer!="orchard" or (c.met and c.branch in ["freed","refused"])

static func _cost(c: Dictionary) -> int:
	return 10+mini(4,c.returns)*5

static func bonus(s: State, key: String) -> float:
	if not s.flags.has(KEY):
		return 0.0
	var c: Dictionary = s.flags[KEY]
	if c.branch=="bound":
		return -0.01*_cost(c) if key=="haste" and s.mode!="arena" else 0.0
	if s.day==c.day:
		match c.prayer:
			"hearth": return 0.15 if key=="haste" else 0.0
			"lantern": return 0.20 if key=="resistance" else 0.0
			"orchard": return 1.0 if key=="garden" else 0.0
	return 0.0

static func _local(s: State, site: String) -> bool:
	if s.hp<=0 or s.battle.get("aggro",false):
		return false
	match site:
		"altar": return s.mode=="field" and (s.near("altar") or s.near("eldric"))
		"tree": return s.mode=="room" and s.place=="world_tree" and s.near("yggdrasil")
		"palace": return s.mode=="room" and s.place=="hours_palace" and s.near("demon_palace")
	return false

static func _pulse(s: State, hue: Color, text: String) -> void:
	if s.battle.get("fx") is Array:
		FX.add(s,"burst",s.pos,s.pos,hue,0.65,"",1.3)
		FX.text(s,s.pos,text,hue)
	s.sound("mark")

static func _commit(s: State, c: Dictionary) -> void:
	c.rev = mini(2147483647,c.rev+1)
	s.flags[KEY] = c
	if s.has_meta(TERMS):
		s.remove_meta(TERMS)

static func reclaim(s: State) -> bool:
	# Run after the Hearth star's once-daily rescue. No forced relocation,
	# calendar reset or arena victory. Release is always free at the tree.
	if s.hp>0 or s.mode not in ["field","shadow_field","dungeon"] or not s.flags.has(KEY):
		return false
	var c: Dictionary = s.flags[KEY]
	if c.branch!="bound":
		return false
	c.returns = mini(2147483647,c.returns+1)
	_commit(s,c)
	s.hp = minf(s.max_hp,ceilf(s.max_hp/3.0))
	s.stamina = maxf(s.stamina,s.max_stamina*0.30)
	s.battle.immune = maxf(float(s.battle.get("immune",0)),2.5)
	s.exposure = minf(s.exposure,75.0)
	_pulse(s,Color("#d2a0ff"),"Borrowed hour")
	s.notify("Return %d  ·  Stamina recovery −%d%%. Ilyra can break the curse at Yggdrasil." % [c.returns,_cost(c)])
	return true

static func summary(s: State) -> String:
	var c: Dictionary = s.flags.get(KEY,NONE)
	if c.branch=="bound":
		return "Immortal  ·  %d returns  ·  −%d%% stamina recovery. Ask Ilyra at Yggdrasil for release." % [c.returns,_cost(c)]
	if c.day==s.day and GIFTS.has(c.prayer):
		return summary_for_gift(c.prayer)
	if c.branch=="freed":
		return "Free of Nerez after %d returns. Ilyra kept the empty hourglass." % c.returns
	if c.branch=="refused":
		return "You refused Nerez. Ilyra can teach you the orchard prayer at Yggdrasil."
	return "Pray at Eldric’s altar or visit Ilyra at Yggdrasil."

func _page(title: String, body: String, rows: Array) -> Dictionary:
	return {"title":title,"body":body,"rows":rows}

func _form(c: Dictionary, s: State, site: String, verb: String) -> String:
	return "vow:%s:%s:%d:%d" % [verb,site,c.rev,s.day]

func _wish(c: Dictionary, s: State, site: String, rows: Array) -> void:
	if c.branch=="bound" or c.day==s.day:
		return
	for gift: String in GIFTS:
		if gift=="orchard" and not (c.met and c.branch in ["freed","refused"]):
			continue
		var entry: Array = GIFTS[gift]
		rows.append(s.row(_form(c,s,site,gift),entry[0],str(entry[1])+" until midnight",entry[2]))

func _offer(c: Dictionary, s: State, site: String) -> bool:
	if c.branch!="open":
		return false
	return site=="palace" or (site=="altar" and c.met and c.day>0 and (s.minute<360 or s.minute>=1080))

func _price(c: Dictionary,s: State,site: String) -> Dictionary:
	return _page("The price of immortality",
		"Rise where you fall with one third of your health, every time. Duels and bosses keep their own rules.\n\nNo blessings. Stamina recovers 10% slower, then 5% slower per return, up to 30%. Only Ilyra at Yggdrasil can release you.",
		[s.row("back","Give me time","Keep the offer open."),
		s.row(_form(c,s,site,"accept"),"Accept the curse","Blessings paused. Release costs nothing.","veil_cloak"),
		s.row(_form(c,s,site,"refuse"),"Refuse Nerez for good","Remain mortal. Learn the orchard prayer from Ilyra.","garden")])

func _guardian(s: State,c: Dictionary) -> String:
	if not c.met:
		return "An elf threads a needle with a root. “I’m Ilyra. I guard the Tree of Life. Your grandmother wanted to know if it could grow another hour.”"
	if c.branch=="bound":
		if c.returns==0:
			return "“You haven’t spent an hour yet. Good. Don’t wait for him to collect the first one.”"
		var waiting := str(s.social.get("partner","")).capitalize()
		if waiting=="":
			waiting = s.companion.capitalize() if s.companion!="" else "Harold"
		return "“When you fell, %s sat down to supper. When you rose, the plates were clean. The hour between is in Nerez’s hall.”" % waiting
	if c.branch=="freed":
		return "Ilyra turns an empty hourglass. “I used to guard this tree by counting every leaf. Now I leave a branch for the birds.”"
	if c.branch=="refused":
		return "“The hours he couldn’t buy have gone to seed.” Ilyra shakes a branch. Something soft lands in your hands."
	return "“A root will hold you. So will a chain.” She points to the Palace of Borrowed Hours. “If Nerez has taken your name, bring it to me.”"

func _palace(s: State,c: Dictionary) -> String:
	match c.branch:
		"bound": return "Nerez taps a case of glass. “I keep every hour you didn’t live. Would you like to hear one?”\n\n"+summary(s)
		"freed": return "One clock in the palace runs backwards. Nerez has turned its face to the wall."
		"refused": return "The Hour-Thief sets a place for you each night. The cup is upside down."
	if s.ending=="paradise":
		return "“A body in the garden and a reflection in the world. Even a reflection can break.” Nerez offers you a chain of minute hands."
	if s.ending=="sacrifice":
		return "“The Gate is gone. The hours it stole are here.” Nerez winds a broken clock. “Care to buy some back?”"
	if s.ending=="ascension":
		return "“You changed a law. Can you change the last minute of a life?” Nerez sets your hourglass on the scales."
	return "A demon sits below a thousand stopped clocks. “I’m Nerez. Give me the hour after each death, and you’ll never need a grave.”"

func _content(s: State,page: String) -> Dictionary:
	var c: Dictionary = s.flags.get(KEY,NONE)
	var site := page.get_slice(":",0)
	if site=="record":
		return _page("A name in the roots",summary(s),[s.row("back","Return")])
	if not _local(s,site):
		return _page("Out of reach","Stand beside the speaker, away from danger.",[s.row("close","Return")])
	if page==site+":terms" and _offer(c,s,site) and s.get_meta(TERMS,"")==_form(c,s,site,"review"):
		return _price(c,s,site)
	if page=="tree:cut" and c.met and c.branch=="bound" and s.get_meta(TERMS,"")==_form(c,s,"tree","review"):
		return _page("One unborrowed hour","Ilyra holds out her shears. “You’ll lose this protection. You’ll keep every day you lived.”",
			[s.row("back","Keep the thread"),s.row(_form(c,s,"tree","cut"),"Cut the thread","Mortal again. Restore blessings and normal recovery for free.","sword")])
	var rows: Array = []
	var title := "Eldric’s altar"
	var body := "“A prayer is a place you keep for someone.” Eldric sets down a blue bowl. Choose one blessing today."
	if not s.ending.is_empty():
		body = "Three hands carved the stone. A green shoot leans towards the Gardener’s palm. Which blessing will you ask for?"
	match site:
		"tree":
			title = "Ilyra of Yggdrasil"
			body = _guardian(s,c)
			if not c.met:
				rows.append(s.row(_form(c,s,site,"meet"),"Hold the thread","Learn what your grandmother asked of Ilyra.","herb"))
			elif c.branch=="bound":
				rows.append(s.row(_form(c,s,site,"review"),"Ask for release","Break the curse without payment.","mark"))
			else:
				rows.append(s.row("page:tree:letter","A letter in the roots","Open Grandmother’s folded note.","book"))
		"palace":
			title = "Nerez, the Hour-Thief"
			body = _palace(s,c)
			if c.branch=="bound" and c.returns>0:
				rows.append(s.row("page:palace:glass","Listen through the glass","One hour from Haven.","day"))
		"altar":
			if c.branch=="bound":
				body = "Eldric pours water into the bowl. It vanishes before it hits the bottom.\n\n"+summary(s)
			elif _offer(c,s,site):
				body = "The blue bowl reflects a palace. A demon turns an hourglass. “Death only needs an hour of your time.”"
	if page=="tree:letter" and c.met:
		return _page("Under the second bowl","Dear heart,\nI asked Ilyra for one more hour. She gave me an acorn. I was furious.\n\nI planted it by the well. If you’ve ever sat in its shade, you’ve spent that hour with me.\n\nGrandmother",[s.row("back","Fold the letter")])
	if page=="palace:glass" and c.branch=="bound" and c.returns>0:
		var hour := [
			"Rain on the taproom roof. Harold whistles your part of the song. Somebody sets a full bowl on the empty stool beside him.",
			"A little girl asks the smith to put a handle on the moon. He tells her to come back tomorrow. You hear his hammer until the hour runs out.",
			"Martha shuts up shop. Halfway home she turns back. There’s still a light on in your window."
		]
		return _page("Hour %d" % c.returns,hour[(c.returns-1)%hour.size()],[s.row("back","Let the glass go quiet")])
	if _offer(c,s,site):
		rows.append(s.row(_form(c,s,site,"review"),"Hear his terms","Immortality has a price.","veil_cloak"))
	if site=="altar" or (site=="tree" and c.met):
		_wish(c,s,site,rows)
		if c.branch!="bound" and c.day==s.day:
			body += "\n\n"+summary(s)
	rows.append(s.row("close","Leave"))
	return _page(title,body,rows)

func act(s: State,id: String) -> String:
	if not id.begins_with("vow:") or id.get_slice_count(":")!=5 or not valid(s.flags):
		return ""
	var verb := id.get_slice(":",1)
	var site := id.get_slice(":",2)
	var c: Dictionary = s.flags.get(KEY,NONE).duplicate()
	if not _local(s,site) or id!=_form(c,s,site,verb):
		return ""
	if verb=="review":
		var cutting: bool = site=="tree" and c.met and c.branch=="bound"
		if not cutting and not _offer(c,s,site):
			return ""
		s.set_meta(TERMS,id)
		return "page:"+site+(":cut" if cutting else ":terms")
	if verb=="meet" and site=="tree" and not c.met:
		c.met = true
		s.notify("Ilyra threads a green strand through your cuff.")
	elif verb in ["accept","refuse","cut"]:
		if s.get_meta(TERMS,"")!=_form(c,s,site,"review"):
			return ""
		if verb=="cut":
			if site!="tree" or not c.met or c.branch!="bound":
				return ""
			c.branch = "freed"
			s.notify("The clocks strike once. Your life is yours. You can pray again.")
			_pulse(s,FX.ROOT,"Released")
		elif not _offer(c,s,site):
			return ""
		elif verb=="accept":
			c.branch = "bound"
			s.notify("You took Nerez’s bargain. Ilyra at Yggdrasil can undo it.")
			_pulse(s,Color("#d2a0ff"),"Bound")
		else:
			c.branch = "refused"
			s.notify("You keep your hours. Meet Ilyra at Yggdrasil.")
			_pulse(s,FX.SUN,"Mortal")
	elif GIFTS.has(verb) and c.branch!="bound" and c.day!=s.day and (site=="altar" or (site=="tree" and c.met)):
		if verb=="orchard" and not (c.met and c.branch in ["freed","refused"]):
			return ""
		c.prayer = verb
		c.day = s.day
		s.notify(str(GIFTS[verb][0])+"  ·  "+summary_for_gift(verb))
		_pulse(s,FX.ROOT,"Blessing")
	else:
		return ""
	_commit(s,c)
	return "page:"+site if verb in ["accept","refuse","cut"] else ""

static func summary_for_gift(verb: String) -> String:
	return str(GIFTS[verb][1])+" until midnight."

# Private, cached illuminated cameos use the Mark's 58-pixel seal format.
# All points in a motif are authored on the left side and mirrored.
var _cameos: Dictionary = {}

func _medal(demon: bool) -> Texture2D:
	if _cameos.has(demon):
		return _cameos[demon]
	var image := Image.create(58,58,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var shadow := Color("#170f22") if demon else Color("#08212b")
	var ground := Color("#7b2943") if demon else Color("#25605c")
	var jewel := Color("#ff754b") if demon else Color("#63f1c8")
	for y: int in 58:
		for x: int in 58:
			var r := Vector2(x-28.5,y-28.5).length()
			if r<28.5:
				var ink := shadow.lerp(ground,0.19+0.76*r/28.5)
				if r>=26.7 or absf(r-23.6)<0.48:
					ink = Color("#f3c97e") if x+y<55 else Color("#945236")
				image.set_pixel(x,y,ink)
	# Hood and gorget, rolled edges and shadow under the cheekbones.
	_plate(image,"171624",[7,48,18,42,17,29,12,19,21,11,29,9,29,55,19,54])
	_plate(image,"63273e" if demon else "226658",[9,48,21,41,28,51,28,55,18,53])
	_plate(image,"ba8653",[11,47,21,42,27,48,21,44])
	_plate(image,"e7b379",[18,52,14,49,25,53])
	if demon:
		# Curl of ram's horn, ridge, iron faceplate.
		_plate(image,"2e1c29",[19,27,7,22,6,9,12,3,22,13,19,16,13,12,14,18,21,19])
		_plate(image,"a6643f",[14,23,8,20,7,10,12,5,19,12,12,9,11,17])
		_plate(image,"ffdb8f",[8,16,7,10,12,5,17,10,12,7,9,11])
		_plate(image,"bb5542",[16,18,28,13,28,45,19,36])
		_plate(image,"662334",[18,25,24,31,27,41,19,35])
		_plate(image,"312137",[17,28,22,35,29,31,28,44,19,37])
		_plate(image,"bd8246",[18,29,23,34,28,31,28,34,23,36])
		_plate(image,"f7cd80",[11,16,22,20,28,8,28,22,24,22,24,27])
		_plate(image,"722d36",[17,21,21,23,23,26])
	else:
		# Leaf-shaped silver hair, a pointed ear, warm cheeks and crown.
		_plate(image,"8ec6ac",[14,24,17,15,25,10,29,10,29,18,20,25,17,41,11,45])
		_plate(image,"f3e7b6",[14,20,23,11,28,10,28,13,22,15])
		_plate(image,"e6a57d",[16,26,4,21,11,31,18,34,22,39,29,42,29,17,24,17])
		_plate(image,"95464c",[6,23,18,28,17,32,13,28])
		_plate(image,"b26556",[18,30,23,35,26,40,19,35])
		_plate(image,"fad29a",[28,28,26,33,28,33])
		_plate(image,"763742",[24,35,28,36,28,37])
		_plate(image,"edcf7c",[12,10,21,18,20,8,27,18,29,18,28,21,20,20])
		_plate(image,"d2f8d7",[17,22,24,15,20,25,17,44,14,45])
		_plate(image,"f8d671",[15,29,17,32,15,38,14,32])
	# The eyes, a bright facet on the brow, a gem at the clasp.
	_plate(image,"291829",[18,24,26,27,26,31,22,30])
	_plate(image,"fff3c2",[20,26,25,28,25,30,22,29])
	_plate(image,"ff8c4d" if demon else "007469",[22,27,24,27,24,30,22,30])
	_plate(image,"4b2130",[18,21,25,23,27,26,21,23])
	for eye: int in [23,34]:
		for y: int in range(27,30):
			image.set_pixel(eye,y,Color("#ffef92") if demon else Color("#191b2e"))
		image.set_pixel(eye-1,27,Color("#fffdea"))
	for cy: int in [19,48]:
		for row: int in range(-4,5):
			for dx: int in 4-absi(row):
				image.set_pixel(28-dx,cy+row,jewel.lightened(0.45))
				image.set_pixel(29+dx,cy+row,jewel.darkened(0.2))
	_cameos[demon] = ImageTexture.create_from_image(image)
	return _cameos[demon]

static func _plate(image: Image, hue: String, points: Array) -> void:
	var color := Color(hue)
	var poly := PackedVector2Array()
	var bounds := Rect2i(points[0],points[1],1,1)
	for i: int in range(0,points.size(),2):
		var p := Vector2i(points[i],points[i+1])
		poly.append(p)
		bounds = bounds.expand(p)
	for y: int in range(bounds.position.y,bounds.end.y+1):
		for x: int in range(bounds.position.x,mini(bounds.end.x+1,29)):
			if Geometry2D.is_point_in_polygon(Vector2(x,y),poly):
				image.set_pixel(x,y,color)
				image.set_pixel(57-x,y,color.darkened(0.14))

func panel(s: State,page: String) -> Dictionary:
	var data := _content(s,page)
	var site := page.get_slice(":",0)
	if page==site and site in ["tree","palace"] and _local(s,site):
		data.sigil = _medal(site=="palace")
	return data
