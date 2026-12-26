extends RefCounted
## A 32-cell district owns its landscape and half of each shared trail.
## The first visit stamps a compact plan, independent of travel or camera order.

const SIDE := 32
const OFFSET := Vector2i(-13,-16)
const LIMIT := 36
const NAMES := ["Alder", "Copper", "Dawn", "Lantern", "Lark", "Moth", "Star", "Willow"]
const SITES := ["Fishery", "Quarry", "Orchard", "Timber Run", "Spore Ring", "Physic Garden"]
const YIELD := ["fish", "ore", "bush", "tree", "mushroom", "herb"]
const ENTRY := Vector2i(-21,-2)
enum Stamp { WILD, TRAIL, EARTH, POOL, ROCK, HARVEST, COMPANION }

class District:
	var center: Vector2i
	var kind: int
	var title: String
	var id: String
	var cells := PackedByteArray()

	func _init() -> void:
		cells.resize(SIDE*SIDE)

	func put(p: Vector2i, mark: int) -> void:
		cells[p.y*SIDE+p.x] = mark

	func segment(a: Vector2i, b: Vector2i) -> void:
		var step := (b-a).sign()
		while a != b:
			put(a,Stamp.TRAIL)
			a += step
		put(b,Stamp.TRAIL)

	# Two right-angle bends avoid diagonal pinches. The far portal is always
	# chosen by the same edge key on either side of the district boundary.
	func trail(edge: Vector2i, horizontal: bool) -> void:
		var middle := Vector2i((center.x + edge.x) >> 1,(center.y + edge.y) >> 1)
		var bend_a := Vector2i(middle.x,center.y) if horizontal else Vector2i(center.x,middle.y)
		var bend_b := Vector2i(middle.x,edge.y) if horizontal else Vector2i(edge.x,middle.y)
		segment(center,bend_a)
		segment(bend_a,bend_b)
		segment(bend_b,edge)

var _seed: int
var _districts: Dictionary[Vector2i,District] = {}
var _wilds := false
var _ford := Vector2i.ZERO
var _flow := 1

func _init(seed_value: int, wilds: bool = false) -> void:
	_seed = seed_value
	_wilds = wilds
	if wilds:
		_ford = crossing(_seed)
		_flow = 1 if _ford.y<0 else -1

func _roll(cell: Vector2i, salt: int) -> int:
	return _mix(_seed,cell,salt)

static func _mix(seed_value: int, cell: Vector2i, salt: int) -> int:
	var h := (seed_value ^ (cell.x * 374761393) ^ (cell.y * 668265263) ^ salt) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return h ^ (h >> 16)

static func crossing(seed_value: int) -> Vector2i:
	var row := Vector2i(-2,0)
	return Vector2i(-40+_mix(seed_value,row,1019)%3,OFFSET.y+7+_mix(seed_value,row,809)%18)

static func reef(seed_value: int) -> Vector2i:
	var ford := crossing(seed_value)
	return ford+Vector2i(0,8 if ford.y<0 else -8)

func _east(row: Vector2i) -> int:
	if row == Vector2i(-1,0):
		return 14
	if row == Vector2i(7,0):
		return 16
	return 7+_roll(row,809)%18

func _north_south(d: District, edge: Vector2i, y: int, river: bool = false) -> void:
	# Never route through a story town or a protected detour. North and south
	# stay connected around the outer ends of the authored east-west road.
	if edge.y in [-1,0] and edge.x >= 0 and edge.x <= 7:
		return
	var key := _roll(edge,4201)
	if posmod(edge.x,3) == 0 or key%4 != 0:
		var portal := Vector2i(7+(key>>4)%18,y)
		if river:
			# Retain the shared portal while giving the gorge a clear bank.
			d.trail(Vector2i(17,y),false)
			d.segment(Vector2i(17,y),portal)
		else:
			d.trail(portal,false)

static func _local_center(address: Vector2i, r: int) -> Vector2i:
	if address == Vector2i(-1,0):
		return ENTRY-OFFSET-address*SIDE
	return Vector2i(12+(r>>6)%9,12+(r>>13)%9)

static func _title(r: int) -> String:
	return NAMES[(r>>17)%NAMES.size()] + " " + SITES[r%SITES.size()]

# Resolve the existing discovery key from the original seed. Do not visit
# or cache thousands of distant terrain chunks each time the player pans.
func landmark(id: String) -> Dictionary:
	if id == "wild:moonwash" and _wilds:
		return {"p":_ford, "name":"Moonwash Narrows"}
	if not id.begins_with("wild:") or id.length()>24:return {}
	var parts := id.substr(5).split(",")
	if parts.size()!=2:return {}
	for part in parts:
		if part.length()>9 or not part.is_valid_int() or absi(part.to_int())>67108862:return {}
	var address := Vector2i(parts[0].to_int(),parts[1].to_int())
	if id!="wild:%d,%d"%[address.x,address.y]:return {}
	if address.y==0 and address.x>=0 and address.x<=7:return {}
	var r := _roll(address,179)
	return {"p":OFFSET+address*SIDE+_local_center(address,r), "name":_title(r)}

func _create(address: Vector2i) -> District:
	var district := District.new()
	var r := _roll(address,179)
	district.center = _local_center(address,r)
	district.kind = r%SITES.size()
	district.title = _title(r)
	district.id = "wild:%d,%d" % [address.x, address.y]
	_stamp_site(district,r)
	district.trail(Vector2i(0,_east(address+Vector2i.LEFT)),true)
	district.trail(Vector2i(SIDE-1,_east(address)),true)
	var river := _wilds and address==Vector2i(-1,0)
	_north_south(district,address+Vector2i.UP,0,river)
	_north_south(district,address,SIDE-1,river)
	# Always give the player an adjacent harvest from the west approach and
	# a second ingredient on the east, without blocking the walkable crossing.
	district.put(district.center+Vector2i(-1,1),Stamp.HARVEST)
	district.put(district.center+Vector2i(1,-1),Stamp.COMPANION)
	return district

func _stamp_site(d: District, key: int) -> void:
	var span := 4+(key>>10)%3
	var turn := (key>>9)%4
	for y: int in range(-span,span+1):
		for x: int in range(-span,span+1):
			var radius := x*x+y*y
			if radius > span*span+1:
				continue
			var local := Vector2i(x,y)
			for i: int in turn:
				local = Vector2i(-local.y,local.x)
			var tile := Stamp.EARTH
			match d.kind:
				0: # A split pool with cast points beside its causeway.
					if radius < span*span-2 and x != 0:
						tile = Stamp.HARVEST if absi(y)==1 and x%3==0 else Stamp.POOL
				1: # Mineral seams split by a work track.
					tile = Stamp.HARVEST if absi(y+floori(0.35*x))==2 and x%2==0 else Stamp.ROCK
				2: # Staggered berry rows.
					if x%3==0 and y%2!=0: tile = Stamp.HARVEST
				3: # Paired stands and a grassy aisle.
					if absi(x)==3 and y%2!=0: tile = Stamp.HARVEST
				4: # A ring of fungi around a stone clearing.
					if radius < 6: tile = Stamp.ROCK
					if radius >= 8 and radius <= 11: tile = Stamp.HARVEST
				5: # Irrigated beds of healing herbs.
					if absi(x)==2 and absi(y)<4: tile = Stamp.POOL
					if absi(x)==3 and y%2==0: tile = Stamp.HARVEST
			d.put(d.center+local,tile)

func surface(p: Vector2i, base: Dictionary, roll: int, field: float) -> Dictionary:
	# No district is allocated for the authored corridor.
	if p.y >= -16 and p.y < 16 and p.x >= -13 and p.x < 243:
		if p.y == 0 and p.x > 234:
			base.merge({"ground":"road","object":"","solid":false,"protected":true},true)
		return base
	var address := Vector2i((p.x-OFFSET.x) >> 5,(p.y-OFFSET.y) >> 5)
	var local := (p-OFFSET) - address*SIDE
	var district: District = _districts.get(address)
	if district == null:
		if _districts.size() >= LIMIT:
			_districts.erase(_districts.keys()[0])
		district = _create(address)
		_districts[address] = district
	var mark := int(district.cells[local.y*SIDE+local.x])
	var ground: String = base.ground
	var prop: String = base.object
	match mark:
		Stamp.TRAIL:
			ground = "road"
			prop = ""
			base.protected = true
		Stamp.POOL:
			ground = "water"
			prop = ""
		Stamp.ROCK, Stamp.EARTH:
			ground = "stone" if mark == Stamp.ROCK else "grass"
			prop = ""
		Stamp.HARVEST:
			prop = YIELD[district.kind]
			ground = "water" if prop == "fish" else ("stone" if prop == "ore" else "grass")
		Stamp.COMPANION:
			ground = "grass"
			prop = ["herb","mushroom","herb","bush","herb","bush"][district.kind]
		Stamp.WILD:
			# Landmark habitats influence nearby slopes without changing gate,
			# climate or enemy tiers. The underlying continuous noise crosses seams.
			if base.region == 6 and ground == "grass":
				if district.kind == 0 and field < -0.17:
					ground = "water"
					prop = "fish" if roll < 88 else ""
				elif district.kind == 1 and field > 0.04:
					ground = "stone"
					prop = "ore" if roll < 182 else ""
				elif prop.is_empty() and roll < 226:
					prop = YIELD[district.kind] if district.kind >= 2 else "herb"
	base.ground = ground
	base.object = prop
	if _wilds and p.x>=-49 and p.x<=-32 and p.y>=-15 and p.y<=14:
		_narrows(p,base,mark)
		ground = base.ground
		prop = base.object
	base.solid = ground in ["water","hazard"] or prop in ["ore","tree"]
	if base.has("ridge"):
		base.solid = true
	if local.distance_squared_to(district.center) <= 2:
		base.landmark = district.title
		base.landmark_id = district.id
	return base

func _narrows(p: Vector2i, cell: Dictionary, mark: int) -> void:
	var along := (p.y-_ford.y)*_flow
	var across := p.x-_ford.x
	if along == 0 and absi(across)<=3:
		cell.landmark = "Moonwash Narrows"
		cell.landmark_id = "wild:moonwash"
		cell.bridge = true
	if mark==Stamp.TRAIL:
		return
	# The deep run stays wide enough for the patrol's whole turning radius.
	# Approach bends, mineral ledges and ivy depend on the same seed as the road.
	var bend := roundi(sin(along*0.56+(_seed&63))*1.43)
	var wide := along>=4 and along<=12
	var mid := 0 if wide else clampi(bend,-1,1)
	var offset := absi(across-mid)
	var width := 3 if wide else (1 if along<0 else 2)
	if p.y in [-15,14]: width=1
	if offset<=width:
		cell.ground = "water"
		cell.depth = 1+mini(width-offset,2)
		cell.object = "fish" if across==3 and along in [6,10] else ""
		cell.protected = cell.depth>=2
	elif across>=4 and across<=5 and along>=1 and along<=12:
		cell.ground = "grass" if across==4 else "road"
		cell.object = ""
		cell.protected = true
		if across==4 and along in [3,9]:
			cell.ivy = true
	elif across<mid-width and along>=1 and along<=13:
		var height := mini(4,mini(along,14-along))
		var radius := 4-absi(across+6)
		if radius>0:
			cell.ridge = mini(height,radius)
			cell.ground = "stone"
			cell.object = ""
			cell.protected = true
		elif across>=-10:
			cell.ground = "stone"
			cell.object = "ore" if along in [4,7,9] else ""
