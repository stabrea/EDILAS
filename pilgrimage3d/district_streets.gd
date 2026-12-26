extends RefCounted
## Streets outside the original concourse. One unit is a walking cell.
## Keep the return gate, campaign services and their old approach cells intact.
const ARCADE := 15
const PARADE := 20
const QUAY := 14
const BANK := 18
const PIER := 8

static func cells(port:bool)->Array[Vector2i]:
	var paths:Array[Vector2i]=[]
	if port:
		# South footbridge and both fishing jetties.
		for z in range(5,BANK-1):
			paths.append(Vector2i(0,z))
		for x in range(-QUAY,QUAY+1):
			for z in [BANK-1,BANK]:
				paths.append(Vector2i(x,z))
		for x:int in [-PIER,PIER]:
			for z in range(11,BANK-1):
				paths.append(Vector2i(x,z))
		# Follow the lock across to the tree-lined quay and back to the bank.
		for x in range(7,QUAY):
			paths.append(Vector2i(x,1))
		for z in range(-4,BANK-1):
			paths.append(Vector2i(QUAY,z))
	else:
		# Two covered arcades join a transverse boulevard. The central
		# pedestrian bridge gives a short route back to the station.
		for x in range(-ARCADE-1,ARCADE+2):
			for z in range(PARADE-1,PARADE+2):
				paths.append(Vector2i(x,z))
		for z in range(5,PARADE-1):
			for x in range(-1,2):
				paths.append(Vector2i(x,z))
		for side in [-1,1]:
			for x in range(7,ARCADE+2):
				for z in range(3):
					paths.append(Vector2i(side*x,z))
			for z in range(3,PARADE-1):
				for x in range(ARCADE-1,ARCADE+2):
					paths.append(Vector2i(side*x,z))
	return paths
