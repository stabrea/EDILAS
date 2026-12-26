extends RefCounted
## Neri takes Cor's undelivered letters from the Tankard end of South Road
## to the farmhouse. Both sides of the door sample this same clock.
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const ID := "neri"
const DEPOT := Vector2i(-4,22)
const PORCH := Vector2i(-14,18)
const DEPART := 368
const ROUND_TRIP := 56
const LAST := DEPART+14*ROUND_TRIP

static func stop(minute:int) -> Vector2i:
	# 14 minutes outward, a sorting stop, then back along the same
	# reserved roads. Close the route at the depot so midnight is safe.
	if minute<DEPART or minute>=LAST:return DEPOT
	var t:=posmod(minute-DEPART,ROUND_TRIP)
	var walked:=clampi(mini(t,40-t),0,14)
	if walked<=3:return DEPOT+Vector2i.LEFT*walked
	if walked<=7:return Vector2i(-7,22-(walked-3))
	return Vector2i(-7-(walked-7),18)

static func greeting(s:State)->String:
	if s.mode!="field" or not s.flags.get("southbank",false) or not s.near(ID):return ""
	if s.social.talk.get(ID,0)!=s.day:
		s.social.talk[ID]=s.day
		s.award("social",5)
	s.sound("talk")
	return "go:social:post"

static func panel(s:State)->Dictionary:
	var line:="“I do the south round for Cor. I know the people by their knocks.”"
	if Water.stage(s)==Water.CARRY:
		line="“Keep both hands on that pail. I’ll tuck the post under the eaves.”"
	elif s.social.inn.get("answers",{}).get("cor",-1)==1:
		line="“That path you marked for Cor? I walked it in fog and never lost the road.”"
	elif s.social.inn.get("answers",{}).get("cor",-1)==0:
		line="“Cor found three families with your help. I got to bring their letters home.”"
	elif s.flags.get("ritual",false):
		line="“Every door I knocked on this morning opened. I forgot what that felt like.”"
	elif s.story.get("gate_memory","")=="spoon":
		line="“Two taps. Your gran’s signal for supper. Half the lane used to turn up.”"
	elif s.story.get("gate_memory","")=="bowl":
		line="“Mind the chip on that bowl. She once made me porridge in it when my hands were blue.”"
	elif not s.story.get("ember",false):
		line="“The farmhouse is yours again? Your gran kept a letter beside the cold hearth.”"
	elif not s.story.get("water",false):
		line="“Your gran’s lamp used to light every doorstep. Draw from the well and look down.”"
	return {"title":"Neri  ·  South Road post","body":line,"rows":[s.row("close","Let Neri finish the round")]}
