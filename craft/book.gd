extends RefCounted

# Recipes use explicit ingredient rows. Fuel is an input paid with the batch.
# Order is stable for display. IDs do not depend on translated labels.
const RECIPES := {
	"cloth": {"station":"loom", "cost":[["herb", 3]], "count":2},
	"leather": {"station":"loom", "cost":[["hide", 1], ["herb", 1]]},
	"sword_oil": {"station":"anvil", "cost":[["herb", 1], ["ore", 1], ["cloth", 1]]},
	"rune": {"station":"arcane", "cost":[["crystal", 2], ["essence", 1], ["cloth", 1]]},
	"coil": {"station":"anvil", "cost":[["iron", 1], ["crystal", 1]], "chapter":2},
	"star_metal": {"station":"furnace", "cost":[["iron", 2], ["essence", 1], ["crystal", 1], ["wood", 1]], "time":14, "chapter":4},
	"trail_mix": {"station":"hand", "cost":[["berry", 2]]},
	"poultice": {"station":"hand", "cost":[["herb", 2]]},
	"dagger": {"station":"hand", "cost":[["stone", 2], ["wood", 1]]},
	"reed_fins": {"station":"hand", "cost":[["wood", 2], ["herb", 1]]},
	"camp_fish": {"station":"campfire", "cost":[["fish", 1]]},
	"skewer": {"station":"campfire", "cost":[["meat", 1], ["herb", 1]]},
	"stew": {"station":"stove", "cost":[["carrot", 1], ["herb", 1]]},
	"fish_pie": {"station":"stove", "cost":[["fish", 1], ["carrot", 1], ["herb", 1]]},
	"omelet": {"station":"stove", "cost":[["egg", 1], ["herb", 1]]},
	"feast": {"station":"stove", "cost":[["meat", 1], ["egg", 1], ["carrot", 1], ["berry", 1]], "chapter":2},
	"ale": {"station":"brew", "cost":[["berry", 2]], "time":15},
	"tonic": {"station":"brew", "cost":[["herb", 2], ["berry", 1]], "time":12},
	"ember_cordial": {"station":"brew", "cost":[["ale", 1], ["essence", 1], ["crystal", 1]], "time":24, "chapter":3},
	"iron": {"station":"furnace", "cost":[["ore", 2], ["wood", 1]], "time":10, "count":2},
	"bow": {"station":"workbench", "cost":[["wood", 3], ["hide", 1]]},
	"spear": {"station":"workbench", "cost":[["wood", 3], ["stone", 2]]},
	"hammer": {"station":"workbench", "cost":[["wood", 2], ["iron", 2]]},
	"staff": {"station":"workbench", "cost":[["wood", 2], ["crystal", 2]]},
	"sword": {"station":"workbench", "cost":[["wood", 1], ["iron", 1]]},
	"axe": {"station":"workbench", "cost":[["wood", 2], ["stone", 3], ["hide", 1]]},
	"crossbow": {"station":"workbench", "cost":[["wood", 3], ["coil", 1], ["leather", 1]], "chapter":2},
	"wand": {"station":"workbench", "cost":[["wood", 1], ["herb", 2], ["crystal", 1]]},
	"shield": {"station":"workbench", "cost":[["wood", 4], ["iron", 1], ["hide", 1]]},
	"throwing": {"station":"anvil", "cost":[["iron", 2], ["cloth", 1]]},
	"whip": {"station":"loom", "cost":[["leather", 2], ["wood", 1]]},
	"claws": {"station":"anvil", "cost":[["leather", 1], ["iron", 2], ["essence", 1]], "chapter":2},
	"scythe": {"station":"anvil", "cost":[["star_metal", 1], ["wood", 4], ["sword_oil", 1]], "chapter":4},
	"gun": {"station":"anvil", "cost":[["coil", 1], ["sword_oil", 1], ["iron", 2], ["wood", 2]], "chapter":3},
	"fists": {"station":"loom", "cost":[["cloth", 2], ["leather", 1]]},
	"totem": {"station":"arcane", "cost":[["rune", 1], ["wood", 3], ["essence", 2]], "chapter":3},
	"dual": {"station":"arcane", "cost":[["star_metal", 2], ["rune", 1], ["leather", 1]], "chapter":5},
	"hide_coat": {"station":"workbench", "cost":[["hide", 2], ["herb", 1]]},
	"chain_mail": {"station":"workbench", "cost":[["hide", 2], ["iron", 4]]},
	"veil_cloak": {"station":"workbench", "cost":[["hide", 3], ["crystal", 3], ["essence", 3]], "chapter":4},
	"garden_fork": {"station":"workbench", "cost":[["wood", 2], ["iron", 1]]},
	"prospector_pick": {"station":"workbench", "cost":[["wood", 2], ["iron", 3], ["crystal", 1]]},
	"waystone": {"station":"workbench", "cost":[["iron", 2], ["crystal", 2], ["essence", 1]], "chapter":2}
}
const MEALS := {
	# name, buff role, instant HP, instant stamina, duration in active game seconds, bonus
	"root_glaze": ["Root glaze", "Heart", 28, 10, 180, {"armor":1.0}],
	"fern_roll": ["Fern roll", "Vigor", 12, 28, 210, {"stamina":3.0}],
	"fire_ribs": ["Fire ribs", "Heart", 39, 10, 220, {"damage":2.0}],
	"tide_chowder": ["Tide chowder", "Spirit", 18, 25, 240, {"resistance":0.24}],
	"dune_cake": ["Dune cake", "Vigor", 22, 35, 240, {"stamina":4.0}],
	"dusk_fillet": ["Dusk fillet", "Spirit", 30, 30, 260, {"resistance":0.30}],
	"sunrise_roast": ["Sunrise roast", "Heart", 52, 26, 300, {"damage":2.0, "armor":2.0}],
	"trail_mix": ["Rosehip trail mix", "Vigor", 6, 28, 120, {"stamina":3.0}],
	"camp_fish": ["River trout in coals", "Heart", 22, 6, 180, {"armor":1.0}],
	"skewer": ["Juniper skewer", "Heart", 25, 12, 150, {"damage":2.0}],
	"stew": ["Haven root stew", "Heart", 38, 15, 240, {"armor":2.0}],
	"fish_pie": ["Lily's river pie", "Heart", 55, 25, 300, {"armor":3.0, "damage":2.0}],
	"omelet": ["Henhouse omelet", "Vigor", 30, 40, 240, {"stamina":6.0}],
	"feast": ["First frost supper", "Heart", 75, 50, 360, {"armor":4.0, "damage":4.0}],
	"ale": ["Blackberry ale", "Spirit", 10, 18, 180, {"damage":3.0}],
	"tonic": ["Green Mother's tonic", "Spirit", 18, 12, 240, {"resistance":0.35}],
	"ember_cordial": ["Ember cordial", "Spirit", 24, 24, 360, {"resistance":0.45, "damage":3.0}]
}
const KIT := {
	"chain_mail":{"armor":4.0, "speed":-0.04},
	"hide_coat":{"armor":2.0},
	"veil_cloak":{"armor":3.0, "resistance":0.18, "speed":0.05}
}
const TOOLS := {
	"reed_fins":"Bind two wooden blades with herb fibre. Wear in Pack › Gear for faster swimming.",
	"coil":"A coiled spring that holds a charge. Fit it to a crossbow or a gun.",
	"star_metal":"An alloy that keeps a memory of the Void. Forge a scythe or paired blades.",
	"cloth":"Woven herb fiber. Bind a rune or make sword oil.",
	"leather":"Grip strips for tempering your weapon style at the anvil.",
	"rune":"Bind at the arcane bench or carve a Resolve glyph at level 21.",
	"sword_oil":"Apply to your kit for +3 damage for 180s.",
	"garden_fork":"In your pack, harvest one extra item from each plot.",
	"prospector_pick":"In your pack, gather one extra resource per node.",
	"waystone":"In your pack, resist 10% of Corruption exposure.",
	"poultice":"Use to recover 30 HP. Leaves food bonuses intact."
}
const STATIONS := {
	"hand":"By hand",
	"campfire":"Campfire",
	"stove":"Stove",
	"brew":"Brewing stand",
	"furnace":"Furnace",
	"workbench":"Workbench",
	"loom":"Loom",
	"anvil":"Anvil",
	"arcane":"Arcane bench"
}
const BLOCKS := {
	# Layer, cost, whether solid, interaction summary.
	"campfire":[1, {"wood":2, "stone":1}, true, "Cook fish or meat on the trail. Gives warmth."],
	"garden":[0, {"wood":2}, false, "Grow carrots, rosehips and herbs. Seeds come back."],
	"lantern":[1, {"wood":1, "stone":1}, false, "Light a path or warm the hearth."],
	"floor":[0, {"wood":1}, false, "Walkable boards beneath walls, furniture or a stove."],
	"wall":[1, {"wood":2}, true, "Blocks passage and supports a roof."],
	"door":[1, {"wood":3}, false, "A walk-through doorway that also carries a roof."],
	"roof":[3, {"wood":2}, false, "Shelter. Span 3 tiles from a post or 7 from an iron beam."],
	"bed":[1, {"wood":4, "hide":1}, true, "Sleep to dawn. Neighboring comforts prolong Sanctuary."],
	"stove":[1, {"stone":4, "wood":2}, true, "Cook a meal to eat, give away or serve."],
	"workbench":[1, {"wood":4}, true, "Make weapons, armor and tools."],
	"furnace":[1, {"stone":6}, true, "Smelt ore into iron with wood fuel."],
	"brew":[1, {"wood":4, "iron":1}, true, "Ferment fruit into ale and brew tonics."],
	"loom":[1, {"wood":4,"herb":2}, true, "Weave herb fiber into cloth, cure hides for leather grips."],
	"anvil":[1, {"stone":4,"iron":2}, true, "Temper weapon patterns and press sword oil."],
	"arcane":[1, {"iron":2,"crystal":3,"essence":1}, true, "Bind a rune to each weapon style."],
	"table":[1, {"wood":3}, true, "Share a dish with a companion or improve tavern ambience nearby."],
	"chest":[1, {"wood":4}, true, "Store up to 27 stacks. Connect to a hopper."],
	"bridge":[0, {"wood":3}, false, "Span water from the bank. Keep each plank connected."],
	"coop":[1, {"wood":5, "iron":1}, true, "Feed a hen carrots for eggs the next morning."],
	"iron_beam":[2, {"iron":2}, true, "Reinforce a wall or doorway for a 7-tile roof span."],
	"hopper":[1, {"wood":2, "iron":1}, true, "Feed ore and fuel from a chest into a furnace or send ingots to a chest."],
	"flag":[1, {"wood":6, "stone":3}, false, "Found a permanent settlement in the wild. Reserves 16 tiles around the flag."]
}
