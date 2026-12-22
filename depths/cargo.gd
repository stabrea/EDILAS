extends RefCounted

## The hoist returns one crate per five-floor journey. This tiny, finite
## investigation follows Nell restoring the wages her crew never received.
## All entries use stable floor numbers, not a procedural name or display order.
const RESTORE := {
	1:["The seed house","martha","garden",1.0,"+1 carrot per tended harvest","In Martha’s new greenhouse, six orange shoots push up through a layer of coal dust."],
	2:["The common forge","garrett","build",0.20,"20% off building materials, rounded up","Garrett lifts the smithy latch off its hinges. “Can't have the little ones thinking a forge is private property.”"],
	3:["The long kitchen","harold","quality",0.10,"+10% chance of better kitchen work","Harold has a second stove. The miners come at dawn and put their boots in front of both."],
	4:["Lamps for the missing","thomas","sell",0.10,"+10% to sales and caravan rates, before caps","Every wick carries the name of a missing worker. The evening caravans follow their light through the pass."],
	5:["Nell’s beacons","rosalind","resistance",0.10,"+10% exposure resistance, before caps","Reflections skip from one hill to the next. Where they touch the shadow along the road, it curls up like singed paper."]
}

const KITS := {
	"lantern":["Borrow Nell’s storm lamp","In the depths   ·   +20% exposure resistance","lantern",{"resistance":0.20}],
	"pick":["Take the weighted pick","In the depths   ·   +1 yield, 6% slower travel","prospector_pick",{"yield":1.0,"speed":-0.06}],
	"bell":["Wear the rescue bell","In the depths   ·   +3 armor, enemies strike 10% faster","iron",{"armor":3.0,"fury":0.10}],
}

const CASES := {
	10:["A docked hour","A tin cup is tied to the hoist with a blue ribbon. Inside it Nell has scratched two numbers. Eight hours down. Seven paid.","The roof braces",{"wood":8,"stone":4}],
	15:["Widow’s share","Twenty lunch parcels. Nineteen signatures. A child’s thumbprint where someone rubbed the last name out.","The allotment tins",{"seed":5,"carrot":4}],
	20:["Green thread","A sprig of mint is pressed between two copies of a wage slip. The dates match. The amounts differ.","The herbarium",{"herb":6,"berry":5}],
	25:["The night door","A wheel turns in the rock. The day shift used the brass handle. The night shift crawled through on its knees.","The wheel rims",{"iron":2,"wood":4}],

	30:["The laundress","In the hem of the forge apron there are charcoal letters. Whoever washed it took pains to work around the stain.","The work coats",{"hide":4,"herb":3}],
	35:["Coins in the grate","One wooden wage token has a blister on its face. When you press it, the blister peels away to reveal an older, larger number.","The assay bags",{"ore":7,"stone":4}],
	40:["After the blaze","The main beam is charred but the box around the payroll is clean. Someone cleared it before the fire started.","The iron braces",{"iron":3}],
	45:["The catch","A child could work this lever. Nell has written an arrow above it and a second word on the floor. Run.","The winch chain",{"iron":2,"ore":4}],
	50:["Three taps","You hear a hammer in the shaft above. You answer three taps and a pause. A minute later a glove comes down on a string.","The tempering salts",{"crystal":2,"herb":4}],

	55:["Bread and salt","A little jar wrapped in flour sacks survives the flood. The pickled roots inside still taste faintly of smoke.","The winter larder",{"carrot":6,"egg":3}],
	60:["High water","Someone measured the water with a yardstick made of old pay envelopes. An entire month is missing.","The drying racks",{"fish":5,"wood":4}],
	65:["A generous owner","The boss paid for baths on the coldest day of the year. The charge appears on the next slip. Twice.","The copper pipes",{"ore":4,"iron":2}],
	70:["The cook’s book","The cook kept a second census in bowls of soup. Her totals are always larger than the foreman’s.","The soup pots",{"iron":2,"carrot":3,"herb":2}],
	75:["A second lock","A loop of wire opens the drawer. The names on the inside are written in the same hand as the ones on the ration tins.","The cooks’ reserve",{"fish":4,"berry":5,"egg":3}],

	80:["The little marks","You rub chalk in the grooves of a polished slab. Small lines appear beside the workers’ names. A child for each.","The lamp oil",{"essence":2,"herb":4}],
	85:["Burial fee","A paper receipt crumbles into a handful of white grit. You can still see where a single coffin was charged to four families.","The joinery kit",{"wood":9,"iron":2}],
	90:["The watchman","A set of eyes glimmers between the ribs. You reach for your weapon. Two crystal buttons roll out of a folded coat.","The lenses",{"crystal":3}],
	95:["Oath stone","A promise to pay the injured is cut into the stone beneath a second promise to keep quiet about the first.","The masons’ supply",{"stone":12,"crystal":2}],
	100:["Nell’s tally","There are marks for every shift except the one that brought the tablet here. On the edge you add one of your own.","The bell frame",{"iron":4,"wood":5}],

	105:["The cold office","A clerk in the glass moves their pen. The hand stops. You wait. It begins again, at precisely the same place.","The silvering powder",{"essence":3,"crystal":2}],
	110:["The other copy","In this mirror the cup at the bottom of the shaft is still new. You can read the name of the worker who paid for it.","The mirror shards",{"crystal":4,"iron":1}],
	115:["Trial run","Your reflection raises the cage and looks straight at you. For a few seconds you hear the first names of the dead being called for work.","The signal drums",{"essence":4,"hide":4}],
	120:["Pay day","The last mirror faces out. When you raise it to the light, the square in Haven fills with the dry rustle of pay slips being unfolded.","The last reflector",{"essence":5,"crystal":4}],
}

const VERDICTS := {
	"table":["Pay the living","Nell lays the coins out in little piles beside the bowls. There is too much for some and nowhere near enough for others. Two sisters spend their share on a piglet before anyone can tell them how to grieve.","+8% local shop discount before caps","discount",0.08],
	"watch":["Leave an emergency fund","The council signs away the old office. A rope hangs through the window, low enough for a child to pull it. A person will come running. Nobody asks to see a purse.","+2 armor everywhere","armor",2.0],
	"charter":["Return the shafts to the crews","Under five lamps Nell reads the names aloud. Garrett takes a hammer to the locks on the office. The next pay packet says what everyone earned, right down to the boy who swept the stairs.","+1 gathering yield everywhere","yield",1.0],
}
