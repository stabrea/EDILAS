extends RefCounted
## Each recovered object has a single physical destination. It stays in the
## expedition log until returned. The player can leave and reopen that choice.

const SITES := {
	"dungeon7": {
		"name":"Skull Cavern", "region":0, "floors":5, "who":"garrett", "object":"the bronze tally",
		"lead":"Garrett has a list of everyone still down there. It stops halfway through a surname. The foreman carried a second copy punched in bronze.",
		"find":"Every skull in the pit is turned to the light. Beneath the last one a disc of bronze is stamped with twenty names and a thumbprint. Some of the miners couldn’t write.",
		"return":"Garrett reads right down to the thumbprint. He holds his own against it. They match. “We were twins,” he tells you. “I didn’t know which of us was supposed to go that morning.”",
		"project":"Cast a bell for the shift change", "effect":"+1 gather yield", "bonus":{"yield":1.0},
		"supplies":{"iron":2, "crystal":1}, "strain":{"enemy_armor":0.2}, "rule":"Calcified shells give enemies 20% more health."
	},
	"dungeon8": {
		"name":"Blighted Marsh", "region":1, "floors":3, "who":"lily", "object":"a packet of sleeping seeds",
		"lead":"Lily folds a wet handkerchief around your thumb. “The old rice sleeps through a flood. If any of it made it, keep it wet until it gets here.”",
		"find":"The roof of the granary is a green island. Below its rafters, grain still sealed in wax thaws at the touch of your hand. A white root catches on the handkerchief.",
		"return":"Lily scatters the rice where the millpond fingers the land. “Funny,” she says. “I’ve spent ten years trying to keep the water out.”",
		"project":"Plant the wet banks", "effect":"+1 to garden yield", "bonus":{"garden":1.0},
		"supplies":{"herb":4, "seed":3}, "strain":{"resistance":-0.24}, "rule":"Marsh vapour costs 24 points of exposure resistance. Bring tonic."
	},
	"dungeon9": {
		"name":"Frozen Depths", "region":2, "floors":3, "who":"elena", "object":"a blue ice lens",
		"lead":"Dr. Elena is using a piece of a window to read a wound. “Deep ice never clouds over. You could see every last thread of rot through it.”",
		"find":"A little round window in the glacier shows a surgeon sewing up a hand. The hand is yours. The lens comes away warm.",
		"return":"By lamplight you watch Elena tease one black filament from a groom’s hand. The boy begs to look. “Now you know what hurts,” she says, and lends him the lens.",
		"project":"Fit the lens in the clinic", "effect":"+15% exposure resistance", "bonus":{"resistance":0.15},
		"supplies":{"tonic":2, "crystal":2}, "strain":{"stamina":-3.0}, "rule":"Numb hands recover 3 less stamina each second. Pack trail mix."
	},
	"dungeon10": {
		"name":"Crystal Caverns", "region":3, "floors":4, "who":"silas", "object":"a current stone",
		"lead":"“One of those stones will tell you the way out even in a sack,” says Silas. “Lost another boat this week. Bell rang all night without a hand to ring it.”",
		"find":"The crystal sings a low note. Your foot lifts, turns towards the surface. A thread of tarred hemp still binds it to the wrist of a dead sailor.",
		"return":"Silas puts the stone in a buoy and shoulders it to the quay. For the first time a boat comes round the point in fog and the whole pier is silent.",
		"project":"Sound the current at Haven", "effect":"+8% travel speed", "bonus":{"speed":0.08},
		"supplies":{"fish":3, "crystal":3}, "strain":{"fury":0.2}, "rule":"The singing draws enemies on 20% faster."
	},
	"dungeon11": {
		"name":"Haunted Ruins", "region":4, "floors":4, "who":"harold", "object":"a drum skin of names",
		"lead":"Harold talks over the barrel as he works. “I know the marching song backwards. The names were on the drum, though. I didn’t take it when we ran.”",
		"find":"Muffled strokes call the roll. You answer to the last name. The drumhead slackens and the soldiers start down the hill towards home.",
		"return":"Harold reads the names over supper. When he gets to his own he hands you the drum and takes the longest, noisiest breath you’ve ever heard.",
		"project":"Teach the cooks the marching song", "effect":"+12 points of quality chance", "bonus":{"quality":0.12},
		"supplies":{"ale":2, "meat":4}, "strain":{"guard":-0.15}, "rule":"The roll call weakens guard by 15 points. Evade the heavier blows."
	},
	"dungeon12": {
		"name":"Windswept Spire", "region":5, "floors":5, "who":"rosalind", "object":"a wind chart",
		"lead":"Rosalind flies a paper kite between the houses. “The wind that gets in under your door blows out somewhere. They drew the other end on the ceiling of the Spire.”",
		"find":"You hold up a blank sheet. Wind moving through the holes in the sky punches a map into the paper. There’s even a little arrow for the draught under your door.",
		"return":"Rosalind strings a line across the roof. A single page goes north in the gale. A different one blows back half an hour later. “We’ll need a post office,” she says.",
		"project":"Open the sky post", "effect":"+10% earnings from XP", "bonus":{"xp":0.1},
		"supplies":{"essence":3, "feast":1}, "strain":{"dodge":-0.18}, "rule":"Crosswinds narrow your dodge window by 18 points. Block or keep your distance."
	},
	"shadow": {
		"name":"Shadow World", "region":5, "floors":4, "who":"eldric", "object":"a spool of black silver",
		"lead":"Something taps from inside your shadow. Eldric’s warning comes back to you. “Leave a silver thread tied to the sun. When you find the loose end, take both home.”",
		"find":"An empty copy of Haven hangs upside down in the dark. The light in the farmhouse is burning. A hand at the window winds your silver thread into a spool. You take it. In the reflection your hand stays open.",
		"return":"Eldric stitches the silver into every shadow in the square. For a moment you feel each footfall as your own. Somewhere, a lamp goes out. Somebody is finally in bed.",
		"project":"Stitch the shadows together", "effect":"+15% dodge window", "bonus":{"dodge":0.15},
		"supplies":{"essence":5, "ember_cordial":1}, "strain":{}, "rule":"In the mirror, stand beside a tear in the ground to heal. Away from it, shadow burn builds. More foes carry essence. Near each shrine, open the Chronicle for an optional echo of Haven."
	}
}

const TITLES := {
	"house":"An extra place", "guest":"One for the road",
	"road":"Seven directions", "guide":"No one missing",
	"rift":"Leave a light on", "clock":"The last train",
	"shade":"The hand that stayed", "gate":"A way of living",
	"answer":"Someone writes back", "dream":"Until morning"
}
const FEATS := {
	"house":"Build a bed, a source of light and a stove.",
	"guest":"Reach 10 reputation at the Rusty Tankard.",
	"road":"Visit the seven main towns on foot.",
	"guide":"Settle all seven errands with their owners.",
	"rift":"Cross your first tier of the Moving Rift.",
	"clock":"Finish a timed tier while its bell is still ringing.",
	"shade":"Follow the silver thread through the Shadow World.",
	"gate":"Decide the fate of EDILAS.",
	"answer":"Find the far side of the staircase.",
	"dream":"Carry a dream into the morning."
}
