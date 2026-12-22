extends RefCounted
## Narrative text has no side effects. State requirement checks and commits belong to Story.
const State = preload("res://core/state.gd")

const CHAPTERS := ["Awakening", "The Rot Spreads", "Forged in Fire", "Depths Below", "Valley of Bones", "Beyond Reality", "The Living Pilgrimage"]
const REGIONS := ["Haven", "Rotwood", "Ashlands", "Drowned Depths", "Bone Wastes", "The Void", "EDILAS"]
const TOWNS := ["Haven", "Verdant Rest", "Ironhold", "Port Duskfall", "Grimwatch", "Sanctuary", "The Golden Terrace"]
const DUNGEONS := ["Old Mines", "Corrupted Grove", "Scorched Wastes", "Sunken Temple", "Desert Tomb", "Shadow Rift", "Final Pilgrimage"]
const NAMES := ["Harvest Horror", "Blight Mother", "Stone Titan", "Kraken", "Sand Wyrm", "Void Sovereign", "The Source"]
const LEADS := ["Mayor Thomas", "The Green Mother", "Forgemaster Grimm", "The Harbor Master", "Commander Steel", "The High Seer", "The Mark"]
const FACES := ["thomas", "green", "grimm", "harbor", "steel", "seer", ""]
const INTRO := "Marcus pulls you through Haven’s gate, a wolf at your heels.\n“Wolves are getting in. The ward is failing. Your grandmother left this key. Start at her hearth.”\nGold burns on your wrist. You remember neither the Mark nor the house."

const ARRIVALS := [
	"“That was your grandmother's house. She called this place Willowbrook. The sign said Haven by then, but try telling her that.”\n\nThomas shows you a black thorn grown through a paving stone. “We send scavengers out for food and timber. Your grandmother went out looking for a way to keep us safe.”\n\n“Last night the wolves came right up to the wall. The ward is failing. Eldric thinks the answer lies five floors down in the Old Mines. Bring the Crystal Dust home and Eldric can mend the ward. Take food.”",
	"A whole town breathes inside a tree. Marcus stops with a hand on the trunk. From behind the bark someone takes his hand.\n\n“Keep your friend close,” says the Green Mother. “Yesterday the rot tried all our doors. Today it came with keys. Someone made this thing and it is learning. Carry the Sprout into the Grove. Free the roots before you take what they hold.”",
	"Grimm takes your hand as though the two of you were already friends. He shows you a little shoe no bigger than his thumb, then punches air holes in the lining of your coat.\n\n“My girl used to stand there at the bellows. If you put a roof out in the ash, leave a gap for the heat.”\n\nHe measures your stride. “A traveller once came through with a scar like that. Asked the quickest route to EDILAS. I said through the depths. ‘Through people,’ they told me.”",
	"The Harbor Master takes off a mask. There is a second one underneath.\n\n“You have one key. The Guard wants it for the ration house. The Seekers want divers in the temple. The Free Port wants every lock thrown in the sea. Decide.”\n\nOn the brass key is the fresh print of a burnt hand. The same five fingers that pulled you out of the Grove.",
	"“Yes, I've seen the Gate,” Steel says. “Stand there long enough and you hear somebody calling you in for supper. I turned back when I realised my mother never sounded so pleased to see me.”\n\nBeyond the fort the Bone Emperor is raising his army. A dead soldier recognises your wrist. “Another one on the leash.”",
	"The High Seer runs her thumb along your wrist.\n\n“The Warden built a test. The Corruption kept testing us for centuries after its maker left. The Gardener built a place to rest, EDILAS. The Shepherd made a guide, your Mark. Three Architects of the Crucible. Did any of them ever ask you what you wanted?”\n\nBelow Sanctuary, the Shadow Rift opens. You see your own back disappearing down the stairs.",
	"Five artifacts turn in your palm. Beneath the white stone, a fault line answers. You've walked to the edge of the map and come out under the well at Haven. Here the Architects planted the world. Here their argument split the seed. The garden was built over the crack.\n\nThe Mark writes slowly. “I was given seventeen instructions for this part. I've forgotten them all. I would like you to come home. Take supplies for the last crossing.”",
]

const DISCOVERIES := [
	"Under the Slime King's crown is a miner's lamp. An inscription on the heel reads, “For the night shift, if it ever ends.”\n\nCrystal Dust settles in the creases of your palm. A page from your grandmother is wrapped around the wick.",
	"Something wearing Marcus's voice calls you into the nettles. A stranger cuts you free. A scar shows briefly under a worn green sleeve.\n\n“The Rot King practises with the voices of the living. Next time ask it a question.”\n\nThe Wanderer slips away. You find the first artifact, a green spindle, turning in the clean earth.",
	"The Ember Tyrant lifts its face out of the lava. “Another little toy sent down by the Warden. Shall I tell you who sold me the length of your stride?”\n\nBeside the second artifact, a brass hinge, the ash takes an impression of a child's shoe. Far above you, someone starts the bellows.",
	"In the mural a queen trades her own breath for the lives of her people. The water rises anyway. The Drowned Queen gives it her lungs and her people learn to breathe inside her.\n\nYou pry the third artifact from her stone mouth. Behind it, three figures building a world. In a letter come by diving bell, Eldric has written one word over and over. Architects.",
	"“How long have you been here?” Your shadow jumps back six paces. “How long have you been here?” The second time you turn, the Wanderer has taken off their hood. A seven is seared into an old Mark.\n\n“I stood where you stand. I failed. I've warned every one I could reach since. You think the Mark is a gift? Try walking the other way.”\n\nThe fourth artifact is an hour hand. It points at home.",
	"In the Shadow World the dead are walking in sunlight. Your reflection, alive a moment ago, is lying at the bottom of a pond. In its hand, the fifth artifact. An empty needle.\n\nGold threads across your ribs. A voice catches on its first word.\n\n“It's me, the voice in your Mark. The Shepherd's voice. I've told so many of you how far to walk. I never once asked if you were tired.”\n\nOn the other side of the glass the Sovereign puts down its sword.",
	"Six roads cross the floor in front of you. You can smell wet earth, ash, the last of the sea. The five artifacts have woven themselves into a single key.\n\nAt the Gate a hand with too many joints is patiently knocking from your side.",
]

const GATES := [
	"The earth at the border rises. For a moment every stalk bends in your direction.\n\nA word in gold, much smaller than the others.\n\n“Remember what you planted.”",
	"The Blight Mother cups a handful of spores against her chest. The Green Mother once called her sister.\n\n“Get her out of the roots,” Marcus says. “I'll keep the path clear.”",
	"A mountain puts both hands on the ledge above you. Fire traces the Ember Tyrant's signature through the stone.",
	"A bell sounds under the harbor. A long black arm lifts the bell tower, careful as a hand taking a cork out of a bottle.",
	"The sand shows you where the Sand Wyrm will surface. Behind you, the same furrow learns your footsteps.",
	"“People call me the Weaver of Endings. Even the Architects will have one. Promise me you'll break the Gate and release the garden when you reach it. I'll let you through. Take your time. I have all of it.”",
	"The Source opens its mouth and Marcus tells you to take a breath. Martha asks you to eat. Your grandmother says the soup is cold.\n\nUnderneath them all, the Warden's voice. “I have seen every technique. Show me something new.”",
]

const AFTER := [
	"The last vine loosens its fist. A pale shoot lies in your hand.\n\nEldric has been waiting with a lantern. “A Purification Sprout. Take it to Verdant Rest. Five artifacts once locked the road to EDILAS. The first lies in Rotwood. They say the dark can never touch you beyond that Gate.”\n\nHe holds the light up to your wrist. “Your grandmother wore that Mark in secret. You're the nineteenth Chosen. Please, for once, let one of you come home.”",
	"The dying root lashes back. Marcus shoves you clear. When you reach him he is trying to fit the two halves of his walking stick together.\n\n“Go on, kid. I'll spare you the part where they set the leg.”\n\nThe Green Mother puts a heat charm in your palm. “The Monarchs know you now. They'll aim for what you love.” Marcus will stay in Haven.",
	"The Titans of the old songs wandered without masters. This sentinel bears the Ember Tyrant's brand. Inside the hollow stone chest is a city cast in glass, every window full of sea water. A little breathing charm hangs above it.",
	"The Kraken sinks past the windows of the old palace. Much farther down, something vast rolls over in its sleep. Even the Drowned Queen grows quiet.\n\nOn the beach a pair of boots fills with sand. A note in Steel's handwriting waits inside the left one. “Don't follow your own tracks.”",
	"For a moment all the clocks agree. The Wanderer catches the second before it passes and ties it to your wrist.\n\n“Your anchor. You may need one very ordinary moment where you're going.”\n\nThe road to Sanctuary holds still long enough to step onto it.",
	"“There's a stitch I missed,” the Sovereign says. “Somewhere in the pattern you made a choice nobody taught you.”\n\nThe thread gives. You can see daylight at the far side of the world.",
	"The Warden loosens its grip. “You pass. Now comes the test.”\n\nA garden of white stone and green pear trees rises above a bleeding fault. A bird sings. Then again, down to the last note.\n\nThe Gardener speaks in the leaves. “I kept your place. You may rest now. Forever.”",
]

const BETRAYAL := "Through the dark mouth of the forge, the Herald gives Grimm a little lock of hair. You know the voice that named your stride.\n\n“He said he could bring her back,” Grimm says. “I gave him your road. How many miles would you sell to hear your own girl call for you?”\n\nThe watch is on the stairs. Once you answer, the whole mountain will know."
const HERALD := "The Herald knocks once more. “They say the truth will set you free. I've watched it break better people than either of us. Take the road back to your village. Put another log on the fire. I'll tell them you never came.”"
const HERALD_AFTER := "The Herald curls up beside the road. “I kept hoping one of you would take me up on it.”\n\nA sliver of light escapes under the Gate. The voice in the Mark draws a breath in time with yours. “I'll stay with you in the dark.”"

const RESPONSE := {
	"forgive": "Grimm sets the lock of hair in a locket and works until morning. A second layer under every seam, hammered flat so you can still bend. When you leave he has begun a list of everyone else he sold. He'll be writing for a long time.",
	"banish": "He packs the shoe. He leaves the hammer. On the way out he whispers your stride into his fist and squeezes until it bleeds. By dawn his tracks join the Herald's.",
	"trial": "The watch carries the bellows out as evidence. Nobody has the heart to put out the fire. The magistrate sends ninety gold and a request for one more name.",
	"guard": "Kael locks the grain house. Each diver gets a coat and a number. A woman at the back of the line asks how to spell a number on a birth certificate.",
	"seekers": "Mirena sends the first team under. The twentieth lamp goes dark. She counts twice, puts on a mask and dives after them herself.",
	"free": "Voss opens the locks. By nightfall the rich have bought three times their share and the poorest have started a kitchen on the pier.",
	"deceit": "Three signatures. Three purses. One key. A child counts the boats waiting in the rain and wonders aloud which will sail first.",
	"unity": "You put the key in the middle of the table and serve supper. Halfway through his second bowl Kael passes the bread to Mirena. Voss draws a timetable on the tablecloth. By midnight there are three names on every boat.",
	"deal": "The Sovereign steps aside. A fine black stitch closes over your pulse. “An ending, then. When you stand before the garden, remember what you promised.”",
}

const WAR := {
	"guard": "Kael's ration boats reach the wounded first. The families outside the wall are still waiting.",
	"seekers": "Mirena's divers pull an infirmary out of the sand. The guard burns her charts as contraband.",
	"free": "Voss's soup boats fly no flag. Every battery shoots at them. The survivors serve everyone.",
	"deceit": "Three captains arrive to claim the same pier. There is no room for the wounded. Your name is painted on the wrecks.",
	"unity": "Three flags over one relief convoy. The bell that used to announce the siege now calls for more hands at the unloading.",
}

const RECKONING := {
	"forgive": "Grimm arrives in chains of his own making. The wounded leave with new splints. The chains stay behind.",
	"banish": "Grimm comes with the dead to claim you. At the last moment he takes the spear meant for you. You bury him with the shoe.",
	"trial": "The prisoners arrive to dig trenches. You recognise a small hammering gesture. Grimm can't meet your eyes.",
}

# Cycles add a second account at each road station, without replacing the local chapter.
const ECHOES := [
	["I used to sign the register with a seven. Then I saw the first six lines crossed out.", "I wore green to hide from the trees. They saw the empty sleeve before I did.", "I sold my sword here for a ticket down. Grimm made me keep the scabbard.", "I touched the mural with both hands and heard someone on the other side counting.", "I drew the hour hand out. For twelve years I kept turning it back.", "There was a world where I saved my brother. I left him there. He was happy.", "I got this far, once. I tried to take the garden home in my coat. The roots died outside the Gate. I never went in."],
	["The Gardener set a chair out for someone who had never been cold.", "The Warden put a thorn on a stem. The plant used it to climb.", "The Shepherd drew a road. The first village grew where the road bent.", "All three bent down to hear what a new world sounded like.", "One heard a clock. One heard a cry. One heard a request.", "Each sent an answer. The answers touched. The world cracked.", "When they speak of the argument, they leave out the fourth voice. It belonged to us."],
	["Under the square a child is chalking seven doors.", "Behind the second door, a forest is inventing rain.", "A bellows breathes on an ember and another sun appears.", "An ocean fills the boy's cupped hands.", "In every world, somewhere, someone is putting off a goodbye.", "The hand holding the chalk is smaller than yours.", "The Architects were children here once. In the worlds beyond the chalk, someone is still waiting to teach them better."],
]

static func arrival(s: State, index: int) -> String:
	var text: String = ARRIVALS[index]
	if index == 4:
		text += "\n\n" + str(WAR.get(s.flags.get("faction", ""), ""))
		text += "\n\n" + str(RECKONING.get(s.flags.get("betrayal", ""), ""))
	if s.cycle > 0:
		var cycle: int = mini(s.cycle, 3) - 1
		var voice: String = ["The Wanderer's memories", "The Architects' echo", "The true world"][cycle]
		text += "\n\n%s\n%s" % [voice, ECHOES[cycle][index]]
	return text
