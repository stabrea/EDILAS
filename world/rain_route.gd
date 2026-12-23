extends RefCounted
## Route 07. The lit stop gives the night passengers a safe place to board.
const State = preload("res://core/state.gd")

static func valid(flags:Dictionary) -> bool:
	for key:String in ["market_lights","market_spool","market_call","market_fare"]:
		if flags.get(key,false) is not bool:return false
	if flags.get("market_fare",false) and not flags.get("market_lights",false):return false
	if flags.get("market_spool",false) and flags.get("market_lights",false):return false
	var day:Variant=flags.get("market_shift",0)
	return day is int and day>=0 and (day==0 or flags.get("market_fare",false))

static func objective(s:State) -> Array:
	if s.flags.get("market_fare",false):return ["exit","Return to Haven"]
	if s.flags.get("market_lights",false):return ["market_bus","Signal Toma at the bus shelter"]
	if s.flags.get("market_spool",false):return ["market_radio","Take the coil to Suri"]
	if s.flags.get("market_call",false):return ["market_radio","Restore the stop lights with Suri"]
	return ["market_bus","Meet Toma at the unlit stop"]

static func offer(s:State,page:String,rows:Array[Dictionary],prefix:String) -> String:
	var lit:bool=s.flags.get("market_lights",false)
	var coil:bool=s.flags.get("market_spool",false)
	match page:
		"market_bus":
			if not lit:
				if not s.flags.get("market_call",false):
					rows.append(s.row(prefix+"call","Find the fault","Suri keeps the radio shop to the right.","lightning"))
				return "“My daughter takes the last bus home from the hospital. The driver can’t see anyone waiting in the dark.”" if not s.flags.get("market_call",false) else "“Suri can mend the beacon. Mina keeps spare wire by her oven.”"
			if not s.flags.get("market_fare",false):
				rows.append(s.row(prefix+"fare","Call the driver","Finish the repair · 14 gold","gold"))
				return "“There’s her red umbrella! Let me tell the driver to stop.”"
			if s.flags.get("market_shift",0)!=s.day:
				rows.append(s.row(prefix+"shift","Cover the platform","One hour · 12 gold","gold"))
				return "“I promised her breakfast. Could you cover the stop till I get back?”"
			return "Toma’s cap hangs beside the timetable. His daughter drew a tiny sun next to tomorrow’s shift."
		"market_bakery":
			if not lit and not coil:
				rows.append(s.row(prefix+"coil","Trade an apple for a coil","Fit the spare at the radio shop.","apple"))
			rows.append(s.row(prefix+"meal","Buy a hearth skewer","6 gold · For the road","skewer"))
			if lit:return "“I can see the queue again. I’ll keep the oven hot for the last shift.”"
			return "“A little wire from my old oven should do it. Have you got an apple for my filling?”" if not coil else "“Give the coil to Suri. Mind the sharp end.”"
		"market_radio":
			if lit:return "Suri turns the dial. A driver whistles three notes through the static. “That’s our all-clear.”"
			if coil:
				rows.append(s.row(prefix+"fit","Wind Mina’s coil","Reconnect the beacon","lightning"))
			else:
				rows.append(s.row(prefix+"crystal","Fit a mine crystal","Use one crystal from your pack","crystal"))
				rows.append(s.row(prefix+"crank","Turn the dynamo","20 stamina · No materials needed","lightning"))
			return "“The beacon lost its charge. We can wind a coil from Mina’s bakery, use a crystal or power it by hand.”"
	return ""

static func act(s:State,verb:String) -> String:
	# Crossings rechecks station, distance, day and current offers on selection.
	var message:=""
	match verb:
		"call":
			s.flags.market_call=true
			message="Find Suri at the radio shop."
		"coil":
			if not s.trade({"apple":1},{}):
				s.notify("Mina needs one apple. Suri also has a dynamo.")
				return ""
			s.flags.market_spool=true
			message="Oven coil · Deliver to Suri"
		"meal":
			if not s.trade({},{"skewer":1},-6):
				s.notify("Bring 6 gold and make pack space.")
				return ""
			message="Hearth skewer · −6 gold"
		"fit","crystal","crank":
			if verb=="crystal" and not s.trade({"crystal":1},{}):
				s.notify("Bring one crystal or turn the dynamo.")
				return ""
			if verb=="crank":
				if s.stamina<20:
					s.notify("Rest until you have 20 stamina.")
					return ""
				s.stamina-=20
			s.flags.erase("market_spool")
			s.flags.market_lights=true
			message="Route 07 is lit · Return to Toma"
		"fare":
			if not s.trade({}, {},14):return ""
			s.flags.market_fare=true
			message="Last bus home · +14 gold"
		"shift":
			if not s.trade({}, {},12):return ""
			s.flags.market_shift=s.day
			return "do:shift"
		_:return ""
	s.sound("loot" if verb in ["fare","meal","coil"] else "pick")
	s.notify(message)
	return "close"
