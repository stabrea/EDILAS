extends RefCounted

# Persistent keys are separate from translated or edited names. XP entries
# describe committed actions, never panels opened, regions rendered or time.
const RANKS := {1:"E", 5:"D", 13:"C", 21:"B", 31:"A", 41:"S"}
const SKILLS := {
	"farming":"Harvest +1 produce at 8 and again at 18. Total bonus capped at 2.",
	"mining":"Ore and stone teach the hands to brace. Gain armor at 8 and 18.",
	"combat":"Each skill level adds 0.5% weapon power.",
	"foraging":"An extra item from gathering at 8, another at 18.",
	"fishing":"Reading a current improves dodging by 1% per level.",
	"cooking":"Each level adds 0.5% meal quality chance, up to 50% overall.",
	"crafting":"Each level adds 0.5% meal quality chance, up to 50% overall.",
	"social":"Each level saves 0.4% on purchases.",
	"exploration":"Each level adds 0.5% travel speed."
}
const STATS := {
	"str":["Strength", "+1% melee power"],
	"agi":["Agility", "+1% ranged power, +1 stamina and +0.4% speed"],
	"vit":["Vitality", "+2 health"],
	"int":["Intelligence", "+1% magic power and +0.5% meal quality chance"],
	"per":["Perception", "+0.4% critical chance and +0.25% loot chance"],
	"res":["Resolve", "+1% exposure resistance and +0.4% faster Imprints"]
}
const AFFINITIES := {
	"striker":["Striker", "Melee combat", "+20% Strength"],
	"warden":["Warden", "Mining and farming", "+20% Vitality"],
	"weaver":["Weaver", "Making and cooking", "+20% Intelligence"],
	"stalker":["Stalker", "Ranged combat, scouting, gathering and fishing", "+20% Agility"],
	"channeler":["Channeler", "Magic combat", "+10% Intelligence and Resolve"],
	"anomaly":["Anomaly", "No strong preference", "+8% to all attributes"]
}
const SCALE := {
	"striker":{"str":0.2}, "warden":{"vit":0.2}, "weaver":{"int":0.2},
	"stalker":{"agi":0.2}, "channeler":{"int":0.1, "res":0.1},
	"anomaly":{"str":0.08, "agi":0.08, "vit":0.08, "int":0.08, "per":0.08, "res":0.08}
}
const CAREERS := {
	"farmer":["Farmer", "farming", "+1 garden harvest"],
	"miner":["Miner", "mining", "+1 gather yield"],
	"warrior":["Warrior", "combat", "+12% power"],
	"scholar":["Scholar", "exploration", "+20% XP"],
	"merchant":["Merchant", "social", "Buy for 10% less, sell for 15% more"],
	"alchemist":["Alchemist", "cooking", "+20% meal quality chance"],
	"architect":["Architect", "crafting", "25% less building material"],
	"shadow":["Shadow Walker", "combat", "+20% dodge window, +10% speed"],
	"beast":["Beast Master", "social", "With a companion, +20% power and +8% guard"]
}
# A practiced vocation has a benefit per rank and a conditional talent at 10.
const GROWTH := {
	"farmer":["quality", "meal quality", "Travel 15% faster in daylight."],
	"miner":["guard", "guard", "Gain 2 armor underground."],
	"warrior":["haste", "stamina recovery", "Gain 15% power below half health."],
	"scholar":["resistance", "exposure resistance", "Imprints recover 10% faster underground."],
	"merchant":["sell", "sale prices", "Save another 5% on purchases."],
	"alchemist":["crit", "critical chance", "Gain 10% power while nourished."],
	"architect":["build", "building discount", "Gather one more item per node."],
	"shadow":["speed", "travel speed", "Gain 25% power at night."],
	"beast":["xp", "XP", "With a companion, gain 15% speed and stamina recovery."]
}
const GATES := {
	"harvest":"vine", "blight":"spore", "stone":"shield", "kraken":"slam",
	"wyrm":"dive", "sovereign":"phase"
}
const IMPRINTS := {
	"vine":["Vine Eruption", "Vines pin foes in place."],
	"spore":["Toxic Spore Cloud", "Leave a cloud of lingering poison."],
	"shield":["Earth Shield", "Stone absorbs incoming hits."],
	"slam":["Tentacle Slam", "A crushing wave knocks foes away."],
	"dive":["Sand Dive", "Strike, then slip underground."],
	"phase":["Phase Shift", "Slip through enemy attacks."]
}
# Seven compact two-stage paths. Nodes consume earned Board points. Refunds use the same
# fixed costs. A future price change would need to migrate invested balances.
const STARS := {
	"hearth":["Haven's Hearth", "Warm bed", "+15 health", "Grandmother's blessing", "Once a day survive a fatal hit at 25% HP outside duels."],
	"renewal":["Rotwood's Renewal", "Deep roots", "+20% exposure resistance", "Living armor", "Restore 3 HP on a combat victory."],
	"forge":["Ashlands' Forge", "Fine tools", "+15% meal quality chance", "Master artisan", "+3 weapon power (flat) and 20% less building material."],
	"current":["Drowned Current", "Breath", "+25 maximum stamina", "Tidal force", "Above half stamina, +20% power."],
	"memory":["Bone Wastes' Memory", "Afterimage", "+15% dodge window", "Last stand", "Below half health, +25% guard."],
	"edge":["Void's Edge", "Quickening", "Imprint cooldown reduced by 15%", "Phase walker", "+15% speed and +10% critical chance."],
	"light":["Light of EDILAS", "Golden Mark", "25% off at the Mark store", "Seed of EDILAS", "+2 garden harvest and +10% power with a companion."]
}
# Pacts keep the HUD, telegraphs, clock and all items safe. Each negative
# effect is coupled to its reward in rules.gd. Max level is explicit.
const PACTS := {
	"frailty":["Frailty", 1, "Half maximum health", "+25% XP"],
	"fury":["Fury", 3, "+30 / 60 / 100% enemy speed", "×1.2 XP per step"],
	"darkness":["Darkness", 1, "At night, −25% guard", "At night, +25% essence chance"],
	"famine":["Famine", 1, "−25% stamina recovery and arena attack speed", "+15% meal quality chance"],
	"void":["Void", 2, "−15% exposure resistance per step", "+12% loot chance per step"],
	"silence":["Silence", 1, "No Imprints or field magic", "+25% XP"],
	"blood":["Blood", 1, "−15% guard, no Renewal healing", "+35% XP and +25% mastery XP"],
	"time":["Time", 1, "−20% dodge window", "+20% XP"],
	"iron":["Iron", 1, "−20% weapon power", "+25% meal quality chance"],
	"architect":["Architect", 1, "−50% guard, foes +30% speed, more elites", "Double XP"]
}
const DAILIES := [
	["foraging","mining","combat"], ["crafting","cooking"], ["social","farming","fishing"]
]
const TASKS := {
	"foraging":["Gather wild resources", 4], "mining":["Mine stone or ore", 3],
	"combat":["Defeat foes", 3], "crafting":["Finish craft orders", 2],
	"cooking":["Prepare a dish", 1], "social":["Talk, trade gifts or serve a meal", 1],
	"farming":["Tend the garden", 2], "fishing":["Catch a fish", 1]
}
const WEAPONS := ["sword", "bow", "hammer", "staff", "spear", "dagger",
	"axe","crossbow","wand","shield","throwing","whip","claws","scythe","gun","fists","totem","dual"]
const STANCES := {
	"sword":["Riposte", "+15% dodge window", "Commit", "+10% power"],
	"bow":["Windrunner", "+12% speed", "Hunter", "+10% critical chance"],
	"hammer":["Anvil", "+12% guard", "Bellows", "+25% stamina recovery"],
	"staff":["Conduit", "Imprint cooldown reduced by 15%", "Beacon", "+20% exposure resistance"],
	"spear":["Hold", "+15% guard above half stamina", "Pursuit", "+10% speed"],
	"dagger":["Slip", "+20% dodge window", "Cut deep", "+15% power below half HP"],
	"axe":["Last swing", "+25% power below half stamina", "Woodcutter", "Restore 12 stamina with each victory"],
	"crossbow":["Set sights", "+20% critical chance with at least 75% stamina", "Ratchet", "+40% recovery below half stamina"],
	"wand":["Afterglow", "Each victory cuts 4 seconds off your current Imprint cooldown", "Sparks", "+3 damage while an Imprint recharges"],
	"shield":["Bulwark", "+4 armor but −8% movement speed", "Polished rim", "+4 damage with at least 75% health"],
	"throwing":["Skirmish", "+18% speed but −7% guard", "Scavenger", "+20% essence drop chance"],
	"whip":["Keep away", "+20% dodge window with at least half stamina", "Coil", "+12% guard and critical chance below half stamina"],
	"claws":["Exposed fang", "+16% critical chance but −2 armor", "Cornered", "+25% movement speed below half health"],
	"scythe":["Glean", "Heal 5 on victory unless bound by Blood", "Night harvest", "+24% power between 20:00 and 06:00"],
	"gun":["Double charge", "+18% power but −12% stamina recovery", "Smoke cover", "+20% guard below 60% stamina"],
	"fists":["Clean hands", "+16% critical chance at 90% health or more", "Breathe", "+6 stamina recovered per second while resting"],
	"totem":["Kinship", "+18% power with a companion", "Hermit", "Reduce Imprint cooldown by 20% when traveling alone"],
	"dual":["Waltz", "+25% dodge window but −5% power", "Twin dawn", "+18% power with at least 65% stamina"]
}
