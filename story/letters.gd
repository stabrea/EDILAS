extends RefCounted
## Original in-world writing. Indices are persistent journal and memory IDs.

const TITLES := [
	"Spring I   •   Second place", "Summer I   •   The night bed",
	"Autumn I   •   Earth", "Winter I   •   Thirteen",
	"Spring II   •   Water", "Summer II   •   A drawing to scale",
	"Autumn II   •   Circles", "Winter II   •   Spirit",
	"Spring III   •   A generation", "Summer III   •   The empty sleeve",
	"Autumn III   •   Harold's terms", "Her final spring   •   Dear heart",
]

const JOURNALS := [
	"First spring in Willowbrook. They call it Haven on the new signs. A fine name, though you can't hear the water in it.\n\nI carry one shirt, a Mark that keeps me awake, and two blue bowls for a woman who eats alone. The first night here, I slept.",
	"Lily gave me the corner of the field where nothing grows. We went out after supper with a lamp. She laughed at me for leaving it behind. Then she saw the roots shining through the earth.\n\nUnder the town, a net of light. Every crossing tied by somebody's hands.",
	"Five levels down, a scale of stone floated up into my palm. Earth. I carried it inside my coat all the way to Eldric. He thinks there are three seals.\n\nWhen I lent him this one, it fell so hard it drove a hole in the boards. Only the Mark can lift it.",
	"The watchman rang twelve at midnight. The thing outside answered thirteen. I took the bell down and made a new sound with the tongs. The same sound came back, one stroke longer.\n\nEldric has a name for the author of these tests. The Warden.",
	"I reached into the well and caught the moon. Water, the second seal, slipped through my fingers until Garrett made it a little iron coat. He didn't ask me a thing.\n\nOn the walk home the black grass drew back to let me through.",
	"Garrett has copied each cut in the seals onto tin. Rosalind tried seven alphabets. I turned the sheet sideways and held it up against the window. The long slash fell on the hill, the short one on the ford.\n\nHere are the plans for a world. Someone built it.",
	"Silas lost a hook in something down there. He won't tell me how big. This morning the trout moved in circles. I moved the seals a handspan apart. The circles did the same.\n\nFor the first time I am frightened of what I can do.",
	"Spirit burned a memory into my hand. Three figures at a table. One tending a tiny garden. One pressing a needle into it to see if it could feel. One leading a child by the wrist.\n\nThey argued until the table split. I could see gold through the crack.",
	"All three are in place. The walls lit up one stone at a time and a wolf on the road opened its mouth and coughed up a thorn. It went off limping, quite ordinary again.\n\nEldric gives us a generation. I'll spend it making sure there is someone to take my place. I hate myself for writing that.",
	"Nothing under my sleeve now. Martha says I can finally wear short sleeves in summer. I cried in her shop. She kept measuring out tea.\n\nThe Mark wanted someone who could change. When I told it no more, it listened.",
	"I told Harold all of it over supper. He wants to make a song, provided he can omit the part about me weeping into the tea. I told him the tea stays. If he makes me brave all the way through, how is the next poor fool supposed to sing along?",
	"Dear heart,\n\nIf you found all these scraps, you have been walking where I walked. I wish we could have done it together.\n\nI saw EDILAS once, through a sliver of fire. I've missed it every day since. I still want you to see it. Whatever you find there, weigh it against the sound of somebody coming up your steps with both hands full, kicking at the door for you to open it.\n\nI kept a place for you long before I knew your name. That's what the other bowl was for.\n\nAll my love,\nGrandmother",
]

const HINTS := [
	"Read by the hearth at Home.", "Speak with Lily.", "Clear the Old Mines.",
	"Speak with Eldric.", "Visit the community in Haven.", "Inspect Haven's furnace.",
	"Visit the ancient well.", "Find the spirit in the Old Mines on floor 5 after the ritual.",
	"Return to the altar after renewing the ward.", "Visit the market inside the shop.",
	"Lean on the tavern bar.", "Bring the other eleven leaves home to the hearth.",
]

# Verse, and the encounter which licenses Harold to sing it. Stored by index.
const BALLAD := [
	"A wolf kept watch on a coat in the reeds,\nA man kept watch on the wolf.\nHe picked up the coat with a soul in the sleeve,\nAnd carried them both through the gulf.",
	"A stone in a hand and a hand in a mine,\nA pulse in the ribs of the hill.\nThe stones of the square took up the time,\nThe bells in the tower fell still.",
	"Earth for the step and water for bread,\nSpirit to carry the spark.\nThe stones of the square wore a crown on their heads,\nAnd the roots woke up in the dark.",
	"The harrow went over the harvester's hands,\nThe grain pressed out of the thorn.\nA seed in the palm of a child of the land,\nA door where a field had been torn.",
	"A hood on the road and a blade in the air,\nA root with a woman inside.\nA tree keeping house for a hundred in there,\nA door in its ribs open wide.",
	"He counts with his fingers the miles you have gone,\nHe counts with his crutch on the floor.\nHe gave you a push and he sent you along,\nHe'll hear you come home at the door.",
	"The smith made a hinge for a gate in the rain,\nThe smith made a shoe for a mare.\nThe smith heard a child at his window again,\nAnd sold us for one lock of hair.",
	"Down in the harbor they quarrel for air,\nUp in the town for a key.\nThe queen in the chapel is combing her hair,\nHer hair is the weed of the sea.",
	"The captain remembers a gate in the east,\nHis dead know a gate in the west.\nThe hour goes twice at the emperor's feast,\nThe dead have forgotten to rest.",
	"Seven came back with the gold all in scars,\nFour never came home at all.\nEighteen drank tea with a tear in the jar,\nAnd lit every stone in the wall.",
	"A palm full of darkness, a sleeve full of sky,\nA voice with a quaver of gold.\nIt practised a thousand instructions to try,\nAnd asked for a hand it could hold.",
	"Five little keys in the lock of the world,\nA mouth with a hundred to spare.\nThe bird at the gate sang the same little word,\nThe bird gave no answer to prayer.",
	"Leave by the road and come home by the sound,\nThe rain on the roof of the inn.\nA place at the table wherever you're bound,\nA chair for the ones coming in.",
]

const RESEARCH := [
	"Rosalind fits the first page to a tide chart. The ley lines change course with the weight of the living. A ward, she thinks, must be inhabited.",
	"Earth and Water leave a third mark where their impressions overlap. Spirit. Rosalind sends a tracing to the school. By sundown every child can draw it from memory.",
	"She reads the engravings with a mirror. All the lines that looked like roads out of Haven fold back underneath it. The stone at the far end of the world may be under your feet.",
	"The third figure in the margin has a bitten nail. 'I've been looking at statues,' says Rosalind. 'Somebody sat close enough to see a hand shake.'",
	"Rosalind opens the Luminara at its last page. Empty until you lay your hand there. Now there is a sketch of the two of you bending over a book.\n\nShe carefully adds a chair beside you. A moment later, a third chair scrapes across the floor.",
]

const RUINS := [
	"An old lens. Through it, the road is crowded with people carrying dishes. A bell calls them to supper.",
	"A green glass tongue. You hear saws cutting a window in a living tree, then a baby's answering squeal.",
	"A wheel of copper pinned to a door. It still turns at the exact speed of a child pedalling a bicycle.",
	"A silver drum. Under the waves, a tram conductor calls out the names of streets that have become reefs.",
	"A white ribbon punched with tiny holes. A soldier holds his helmet out for a stranger to fill with apples.",
	"A weight that falls towards your palm. A woman in a dark room reaches forward to turn on a light.",
	"A broken crank. It fits an empty socket on the far side of the gate, facing home.",
]

const RECORDING := "The seven pieces turn. A square in the Old World fills with light. No music or speeches. A municipal camera has been left running. A man carries a pot too hot for his hands. A woman grabs the other handle. They run together, laughing, until they drop it.\n\nThe Architect who saved this recording let it run to the end. Six minutes of people kneeling to pick beans off the cobbles."

const SPIRIT := [
	"I was the fourth. I made it as far as the Ashlands. The dark kept me here to show the next one what happens. Your grandmother used to bring a stool. We worked out the ritual together.\n\nWould you leave the stool? She may be late.",
	"Two artifacts. Hold them apart. See the spark between? That is where the Architects began. The Gardener put a garden over it so we wouldn't see it bleed. From down here I can hear it drip.",
	"Seven still walks. I used to hear the scrape of those boots and think help had come at last. Seventeen names in the register. Your grandmother went uncounted, the eighteenth. Look at you. Nineteen, and you came down here just to talk.",
	"They took a thing that could grow and asked what it was for. They fought over it until it broke. Up there you'll have a chance to answer them. You owe them no answer at all.",
]
