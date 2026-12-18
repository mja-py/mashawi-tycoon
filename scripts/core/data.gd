extends Node
## Static game definitions for Mashawi Tycoon (Dubai edition). All text fields are
## translation keys (see assets/i18n/strings.csv); money is in AED.

const START_MONEY := 1500.0
## Nobody refills an empty till. CASH_FLOOR is the cushion the advisor and the bot keep for
## tomorrow's stock; DEBT_DAYS is how many mornings in a row the till may open below zero
## (rent and wages left unpaid) before the stand closes for good.
const CASH_FLOOR := 200.0
const DEBT_DAYS := 3
const START_POPULARITY := 0.22
## How a guest leaves, by the satisfaction of their purchase (Economy.mood): "great" (a green
## face) from MOOD_GREAT, "ok" (amber) from MOOD_OK, else "bad". At an un-upgraded cart with
## base prices and short waits about half the faces are green; a long wait or a high price
## turns them amber, a dish upgrade, hospitality or a seat turns them green.
const MOOD_GREAT := 0.57
const MOOD_OK := 0.40

## Fame: how well the city knows and likes the stand. Stored as Game.popularity (0..1) and
## each plot's own "reputation" (local fame), shown as a named level with a progress bar,
## never as a rating. "from" = the popularity where the level starts (places, stages and
## the blogger ask for one of these thresholds; Economy.fame_level_for names them).
## "guests" = happy guests (great faces) it takes to fill the level's bar: later levels need
## far more (Economy.fame_after). A level once reached is never lost (Game.fame_best and each
## plot's "fame_best" floor the stored value). The top level's bar shows full; the value
## still creeps on towards 1.0 at its "guests" rate.
const FAME_LEVELS := [
	{"id": "new", "name": "fame.new", "desc": "fame.new.desc", "from": 0.0, "guests": 120.0},
	{"id": "known", "name": "fame.known", "desc": "fame.known.desc", "from": 0.30, "guests": 180.0},
	{"id": "favourite", "name": "fame.favourite", "desc": "fame.favourite.desc", "from": 0.45, "guests": 330.0},
	{"id": "talk", "name": "fame.talk", "desc": "fame.talk.desc", "from": 0.60, "guests": 1300.0},
	{"id": "legend", "name": "fame.legend", "desc": "fame.legend.desc", "from": 0.80, "guests": 3000.0},
]
## How hard fame pulls passers-by in (Economy.fame_draw): [popularity, draw] points, linear in
## between; a passer stops with chance 0.05 + 0.20 x draw (times value, promotion, line).
## A new name pulls only its own weight; from Local favourite on the whole city talks about
## the stand, and by Dubai legend it draws the full street.
const FAME_DRAW := [[0.0, 0.0], [0.30, 0.30], [0.45, 0.55], [0.60, 0.85], [0.80, 1.0], [1.0, 1.0]]
## Fame points per guest by how they left (Economy.fame_points): a great face fills the bar by
## one guest's worth, a content one by a quarter of that; an unhappy face, or a guest lost to
## a slow line or a sold-out dish, takes one back. Guests turned away by a full line, a full
## street or a price never got as far as tasting the food: they cost nothing.
const FAME_POINTS := {"great": 1.0, "ok": 0.25, "bad": -1.0, "lost": -1.0}
## The most fame one bad day can take (popularity units), and never below the level reached.
const FAME_DAY_LOSS_MAX := 0.01
## Local fame (each place's own) climbs at this multiple of the city-wide rate.
const LOCAL_FAME_RATE := 1.0
## How far ahead a purchase's fame is counted (Economy.fame_worth): the extra fame points a
## better day earns over this many days, priced by the extra passers that fame brings.
const FAME_HORIZON_DAYS := 30.0
const DAY_START_HOUR := 10
const DAY_END_HOUR := 22
const REAL_SECONDS_PER_GAME_HOUR := 10.0

## Menu prices may range from PRICE_MIN_MULT x base price up to a cap that grows with the
## location's rent (cap = PRICE_CAP_BASE + PRICE_CAP_PER_RENT * rent, or the location's own
## "price_cap") plus the plot stage's "price_cap_bonus". Free Fahidi at the cart: 1.5x.
const PRICE_MIN_MULT := 0.5
const PRICE_CAP_BASE := 1.5
const PRICE_CAP_PER_RENT := 0.001

const INGREDIENTS := {
	"bread": {"name": "ing.bread", "unit": "unit.pcs", "spoil": 0.05, "cold": false, "model": "food/pita-stack",
		"packs": [[20, 10.0], [100, 42.0], [300, 110.0]]},
	"chicken": {"name": "ing.chicken", "unit": "unit.portions", "spoil": 0.35, "cold": true, "model": "food/chicken-tray",
		"packs": [[10, 18.0], [40, 62.0], [120, 165.0]]},
	"mutton": {"name": "ing.mutton", "unit": "unit.portions", "spoil": 0.35, "cold": true, "model": "food/lamb-tray",
		"packs": [[10, 30.0], [40, 105.0], [120, 280.0]]},
	"mince": {"name": "ing.mince", "unit": "unit.portions", "spoil": 0.35, "cold": true, "model": "food/kofta-tray",
		"packs": [[10, 22.0], [40, 76.0], [120, 200.0]]},
	"veg": {"name": "ing.veg", "unit": "unit.portions", "spoil": 0.20, "cold": "veg", "model": "food/salad-bowl",
		"packs": [[20, 10.0], [80, 34.0], [200, 75.0]]},
	"sauce": {"name": "ing.sauce", "unit": "unit.portions", "spoil": 0.02, "cold": false, "model": "food/bottle-ketchup",
		"packs": [[20, 5.0], [100, 18.0], [300, 45.0]]},
	"charcoal": {"name": "ing.charcoal", "unit": "unit.pcs", "spoil": 0.0, "cold": false, "model": "food/charcoal-bag",
		"packs": [[30, 12.0], [120, 40.0], [400, 110.0]]},
	"yogurt": {"name": "ing.yogurt", "unit": "unit.cups", "spoil": 0.15, "cold": false, "model": "food/cup",
		"packs": [[12, 20.0], [48, 68.0], [144, 175.0]]},
	"drink": {"name": "ing.drink", "unit": "unit.cans", "spoil": 0.0, "cold": false, "model": "food/soda-can",
		"packs": [[12, 18.0], [48, 62.0], [144, 165.0]]},
	"karak": {"name": "ing.karak", "unit": "unit.cups", "spoil": 0.0, "cold": false, "model": "food/karak-cup",
		"packs": [[20, 12.0], [80, 40.0], [200, 90.0]]},
	"fries": {"name": "ing.fries", "unit": "unit.portions", "spoil": 0.0, "cold": false, "model": "food/fries",
		"packs": [[20, 32.0], [80, 110.0], [200, 240.0]]},
	"cake": {"name": "ing.cake", "unit": "unit.slices", "spoil": 0.25, "cold": "veg", "model": "food/saffron-cake", "requires_station": "sweets",
		"packs": [[10, 45.0], [40, 160.0], [120, 420.0]]},
	"sago": {"name": "ing.sago", "unit": "unit.portions", "spoil": 0.15, "cold": false, "model": "food/sago-halwa", "requires_station": "sweets",
		"packs": [[10, 28.0], [40, 100.0], [120, 270.0]]},
	"halwa": {"name": "ing.halwa", "unit": "unit.portions", "spoil": 0.05, "cold": false, "model": "food/omani-halwa", "requires_station": "sweets",
		"packs": [[10, 38.0], [40, 135.0], [120, 360.0]]},
}

## Dubai cafeteria mashawi: priced per skewer, bread and salad on the side. "station_kind" is
## the kitchen station that cooks the item (see STATIONS "kinds"); items without one are
## handed over at the counter. "requires_station" = that station must be at level 1 or more.
const MENU_ITEMS := {
	"chicken_tikka": {"name": "item.chicken_tikka", "desc": "item.chicken_tikka.desc", "start": true, "unlock_cost": 0.0, "base_price": 10.0,
		"appeal": 1.0, "kind": "food", "station_kind": "grill", "model": "food/chicken-skewer", "recipe": true, "meat_ingredient": "chicken",
		"ingredients": {"bread": 1, "chicken": "@meat", "veg": "@veg", "sauce": "@sauce", "charcoal": 1},
		"enhance": [{"name": "item.chicken_tikka.e1", "cost": 350.0, "quality": 0.08}, {"name": "item.chicken_tikka.e2", "cost": 600.0, "quality": 0.08},
			{"name": "item.chicken_tikka.e3", "cost": 1000.0, "quality": 0.10}]},
	"mutton_tikka": {"name": "item.mutton_tikka", "desc": "item.mutton_tikka.desc", "start": false, "unlock_cost": 450.0, "base_price": 14.0,
		"appeal": 1.05, "kind": "food", "station_kind": "grill", "model": "food/mutton-skewer", "recipe": true, "meat_ingredient": "mutton",
		"ingredients": {"bread": 1, "mutton": "@meat", "veg": "@veg", "sauce": "@sauce", "charcoal": 1},
		"enhance": [{"name": "item.mutton_tikka.e1", "cost": 450.0, "quality": 0.08}, {"name": "item.mutton_tikka.e2", "cost": 800.0, "quality": 0.08},
			{"name": "item.mutton_tikka.e3", "cost": 1400.0, "quality": 0.10}]},
	"kebab": {"name": "item.kebab", "desc": "item.kebab.desc", "start": false, "unlock_cost": 350.0, "base_price": 10.0,
		"appeal": 0.9, "kind": "food", "station_kind": "grill", "model": "food/kebab-skewer", "recipe": true, "meat_ingredient": "mince",
		"ingredients": {"bread": 1, "mince": "@meat", "veg": "@veg", "sauce": "@sauce", "charcoal": 1},
		"enhance": [{"name": "item.kebab.e1", "cost": 300.0, "quality": 0.08}, {"name": "item.kebab.e2", "cost": 550.0, "quality": 0.08},
			{"name": "item.kebab.e3", "cost": 1000.0, "quality": 0.10}]},
	"sandwich": {"name": "item.sandwich", "desc": "item.sandwich.desc", "start": true, "unlock_cost": 0.0, "base_price": 7.0,
		"appeal": 0.85, "kind": "food", "station_kind": "grill", "model": "food/tikka-sandwich", "recipe": false, "meat_ingredient": "chicken",
		"ingredients": {"bread": 1, "chicken": 1, "veg": 1, "sauce": 1, "charcoal": 1},
		"enhance": [{"name": "item.sandwich.e1", "cost": 250.0, "quality": 0.08}, {"name": "item.sandwich.e2", "cost": 500.0, "quality": 0.1}]},
	"shawarma": {"name": "item.shawarma", "desc": "item.shawarma.desc", "start": false, "unlock_cost": 300.0, "base_price": 12.0,
		"appeal": 1.1, "kind": "food", "station_kind": "doner", "model": "food/doner-wrap", "recipe": true, "meat_ingredient": "chicken",
		"requires_station": "doner",
		"ingredients": {"bread": 1, "chicken": "@meat", "veg": "@veg", "sauce": "@sauce"},
		"enhance": [{"name": "item.shawarma.e1", "cost": 400.0, "quality": 0.08}, {"name": "item.shawarma.e2", "cost": 700.0, "quality": 0.08},
			{"name": "item.shawarma.e3", "cost": 1200.0, "quality": 0.10}]},
	"mixed": {"name": "item.mixed", "desc": "item.mixed.desc", "start": false, "unlock_cost": 1200.0, "base_price": 45.0,
		"appeal": 0.5, "kind": "food", "station_kind": "grill", "model": "food/mashawi-platter", "recipe": true, "meat_ingredient": "mutton",
		"ingredients": {"bread": 2, "mutton": "@meat", "chicken": "@meat", "mince": "@meat", "veg": "@veg", "sauce": "@sauce", "charcoal": 3},
		"enhance": [{"name": "item.mixed.e1", "cost": 600.0, "quality": 0.08}, {"name": "item.mixed.e2", "cost": 1000.0, "quality": 0.08},
			{"name": "item.mixed.e3", "cost": 1800.0, "quality": 0.10}]},
	"salad": {"name": "item.salad", "desc": "item.salad.desc", "start": true, "unlock_cost": 0.0, "base_price": 5.0,
		"appeal": 0.4, "kind": "side", "station_kind": "", "model": "food/salad-bowl", "recipe": false,
		"ingredients": {"veg": 2},
		"enhance": [{"name": "item.salad.e1", "cost": 150.0, "quality": 0.1}]},
	"fries": {"name": "item.fries", "desc": "item.fries.desc", "start": false, "unlock_cost": 300.0, "base_price": 7.0,
		"appeal": 0.6, "kind": "side", "station_kind": "fry", "model": "food/fries", "recipe": false, "requires_station": "fryer",
		"ingredients": {"fries": 1},
		"enhance": [{"name": "item.fries.e1", "cost": 250.0, "quality": 0.1}, {"name": "item.fries.e2", "cost": 700.0, "quality": 0.12}]},
	"laban": {"name": "item.laban", "desc": "item.laban.desc", "start": true, "unlock_cost": 0.0, "base_price": 4.0,
		"appeal": 0.5, "kind": "drink", "station_kind": "drink", "model": "food/cup", "recipe": false,
		"ingredients": {"yogurt": 1},
		"enhance": [{"name": "item.laban.e1", "cost": 250.0, "quality": 0.12}]},
	"soda": {"name": "item.soda", "desc": "item.soda.desc", "start": true, "unlock_cost": 0.0, "base_price": 4.0,
		"appeal": 0.5, "kind": "drink", "station_kind": "drink", "model": "food/soda-can", "recipe": false,
		"ingredients": {"drink": 1},
		"enhance": [{"name": "item.soda.e1", "cost": 200.0, "quality": 0.1}]},
	"karak": {"name": "item.karak", "desc": "item.karak.desc", "start": false, "unlock_cost": 150.0, "base_price": 2.0,
		"appeal": 0.55, "kind": "drink", "station_kind": "drink", "model": "food/karak-cup", "recipe": false,
		"ingredients": {"karak": 1},
		"enhance": [{"name": "item.karak.e1", "cost": 250.0, "quality": 0.12}]},
	"saffron_cake": {"name": "item.saffron_cake", "desc": "item.saffron_cake.desc", "start": false, "unlock_cost": 400.0, "base_price": 12.0,
		"appeal": 0.8, "kind": "sweet", "station_kind": "sweet", "model": "food/saffron-cake", "recipe": false, "requires_station": "sweets",
		"ingredients": {"cake": 1},
		"enhance": [{"name": "item.saffron_cake.e1", "cost": 350.0, "quality": 0.1}, {"name": "item.saffron_cake.e2", "cost": 700.0, "quality": 0.12}]},
	"sago_halwa": {"name": "item.sago_halwa", "desc": "item.sago_halwa.desc", "start": false, "unlock_cost": 300.0, "base_price": 8.0,
		"appeal": 0.65, "kind": "sweet", "station_kind": "sweet", "model": "food/sago-halwa", "recipe": false, "requires_station": "sweets",
		"ingredients": {"sago": 1},
		"enhance": [{"name": "item.sago_halwa.e1", "cost": 300.0, "quality": 0.1}, {"name": "item.sago_halwa.e2", "cost": 600.0, "quality": 0.12}]},
	"omani_halwa": {"name": "item.omani_halwa", "desc": "item.omani_halwa.desc", "start": false, "unlock_cost": 500.0, "base_price": 10.0,
		"appeal": 0.75, "kind": "sweet", "station_kind": "sweet", "model": "food/omani-halwa", "recipe": false, "requires_station": "sweets",
		"ingredients": {"halwa": 1},
		"enhance": [{"name": "item.omani_halwa.e1", "cost": 400.0, "quality": 0.1}, {"name": "item.omani_halwa.e2", "cost": 800.0, "quality": 0.12}]},
}

const MENU_GROUPS := [["food", "menu.group.grill"], ["side", "menu.group.side"], ["drink", "menu.group.drink"], ["sweet", "menu.group.sweet"]]

## What you sell from, in order. Index = tier. Stages 0-2 are the mobile "rig" that travels
## with you; from the kiosk up the stage belongs to the location ("plot"). "stations" lists
## every station slot available at that stage (cumulative). "later" = data only for now.
const PLOT_STAGES := [
	{"id": "cart", "name": "plot.cart", "desc": "plot.cart.desc", "cost": 0.0, "scope": "rig", "max_staff": 0,
		"appeal": 1.0, "price_cap_bonus": 0.0, "queue_bonus": 0, "dine_in": 0.0, "level_cap_bonus": 0, "icon": "icons/stand-big",
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music"]},
	{"id": "stall", "name": "plot.stall", "desc": "plot.stall.desc", "cost": 1400.0, "scope": "rig", "max_staff": 1,
		"appeal": 1.05, "price_cap_bonus": 0.10, "queue_bonus": 1, "dine_in": 0.0, "level_cap_bonus": 0, "icon": "icons/shade-sail",
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music", "doner", "fryer", "lights"]},
	{"id": "truck", "name": "plot.truck", "desc": "plot.truck.desc", "cost": 5000.0, "scope": "rig", "max_staff": 2,
		"appeal": 1.10, "price_cap_bonus": 0.20, "queue_bonus": 2, "dine_in": 0.0, "level_cap_bonus": 0, "icon": "icons/truck-big", "model": "cars/truck",
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music", "doner", "fryer", "lights", "sweets"]},
	{"id": "kiosk", "name": "plot.kiosk", "desc": "plot.kiosk.desc", "cost": 7000.0, "scope": "plot", "max_staff": 4,
		"appeal": 1.20, "price_cap_bonus": 0.35, "queue_bonus": 3, "dine_in": 0.35, "level_cap_bonus": 0, "icon": "icons/kiosk",
		"requires_rig": 2, "requires_local_rep": 0.30,
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music", "doner", "fryer", "lights", "sweets", "seating", "valet", "juice"]},
	{"id": "restaurant", "name": "plot.restaurant", "desc": "plot.restaurant.desc", "cost": 18000.0, "scope": "plot", "max_staff": 7,
		"appeal": 1.35, "price_cap_bonus": 0.60, "queue_bonus": 4, "dine_in": 0.70, "level_cap_bonus": 0, "icon": "icons/restaurant",
		"requires_rig": 2, "requires_local_rep": 0.45, "branchable": true,
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music", "doner", "fryer", "lights", "sweets", "seating", "valet", "juice",
			"majlis", "washroom", "staffroom", "office"]},
	{"id": "flagship", "name": "plot.flagship", "desc": "plot.flagship.desc", "cost": 50000.0, "scope": "plot", "max_staff": 10,
		"appeal": 1.50, "price_cap_bonus": 0.90, "queue_bonus": 5, "dine_in": 0.80, "level_cap_bonus": 5, "icon": "icons/flagship",
		"requires_rig": 2, "requires_local_rep": 0.60, "branchable": true, "unlocks_city": "sharjah",
		"stations": ["counter", "grill", "karak", "coldbox", "signage", "shade", "music", "doner", "fryer", "lights", "sweets", "seating", "valet", "juice",
			"majlis", "washroom", "staffroom", "office"]},
]

## The service clock of the day a player watches, in sim-seconds (one game hour is
## REAL_SECONDS_PER_GAME_HOUR of them, so a 10:00-22:00 day lasts 120). DaySim plays these
## beats; Throughput, FastSim and Economy.throughput_estimate read the same numbers.
##   order_s / handoff_s: a one-portion order at a level-0 counter; each further portion in
##     the party adds *_per_portion_s. The counter's "per_level" speeds both up.
##   cook_s: seconds one portion takes at a level-0 station; "per_level" in STATIONS adds speed.
##   patience_s: standing in line (or at the pickup spot) before it is a full wait, scaled by
##     the location's "patience". dine_s: eating once the meal is on the table.
##   dine_max_party: bigger parties (office and family orders) always take away.
##   walk: what the visible walking costs, measured from DaySim per stage group (cart/stall,
##     truck, fixed plots) and street kind (promenade / road), for FastSim and the estimate:
##     in = spawn to decision, line = decision to the counter, step = moving up one place,
##     pickup = counter to the pickup spot, out = handoff beat end to gone, turn = turning
##     back after a refusal, pass = walking on past the stand, seat = counter to chair,
##     seat_out = chair to gone, deliver = server dispatch to meal on the table (with its
##     beats), back = server home after a delivery, clean = a whole table-clearing job.
const SERVICE := {
	"order_s": 0.48, "order_per_portion_s": 0.14,
	"handoff_s": 0.72, "handoff_per_portion_s": 0.10,
	"cook_s": {"grill": 6.0, "doner": 4.5, "fryer": 2.0, "karak": 1.4, "sweets": 2.0, "juice": 1.6},
	## a bigger kitchen puts more hands on every station: cook speed x this, by plot stage
	"kitchen_crew": [1.0, 1.0, 1.25, 1.6, 2.1, 2.6],
	"patience_s": 14.0,
	"dine_s": 5.0,
	"dine_max_party": 6,
	## measured from undrawn played days with mid station levels at creek, jbr and fahidi;
	## re-measure when queue, pickup or terrace geometry moves (tests/sim_parity.gd shows drift)
	"walk": {
		"cart": {"promenade": {"line": 1.85, "step": 0.90, "pickup": 0.75, "out": 6.70},
			"road": {"line": 1.38, "step": 0.65, "pickup": 0.68, "out": 7.10}},
		"truck": {"promenade": {"line": 1.66, "step": 0.77, "pickup": 0.33, "out": 6.88},
			"road": {"line": 1.27, "step": 0.45, "pickup": 0.34, "out": 7.10}},
		"fixed": {"promenade": {"line": 1.85, "step": 0.80, "pickup": 0.52, "out": 8.20, "seat_out": 6.00},
			"road": {"line": 1.55, "step": 0.62, "pickup": 0.45, "out": 7.00, "seat_out": 8.00}},
		## extra seconds on the deeper restaurant and flagship terraces: [kiosk, restaurant, flagship]
		"terrace": {"seat": [0.0, 0.35, 0.75], "deliver": [0.0, 0.25, 0.70], "back": [0.0, 0.45, 0.95], "clean": [0.0, 0.80, 1.80]},
	},
}

## Party size of one visible buyer (one queue entry, one chair when eating in): [portions,
## weight] by plot stage. Mostly singles and pairs at the cart; families and office orders
## from the kiosk up, catering trays at the restaurant and flagship (the 12-guest street cap
## means bigger takings must come from bigger orders). A location's "groups" multiplies the
## weight of parties of 3 or more.
const PARTY_SIZES := [
	[[1, 0.88], [2, 0.12]],
	[[1, 0.62], [2, 0.28], [3, 0.10]],
	[[1, 0.42], [2, 0.33], [3, 0.15], [4, 0.10]],
	[[1, 0.20], [2, 0.25], [3, 0.15], [4, 0.15], [6, 0.12], [8, 0.08], [12, 0.05]],
	[[1, 0.08], [2, 0.12], [3, 0.10], [4, 0.14], [6, 0.14], [8, 0.12], [12, 0.13], [16, 0.09], [24, 0.08]],
	[[1, 0.05], [2, 0.08], [3, 0.07], [4, 0.10], [6, 0.10], [8, 0.10], [12, 0.12], [16, 0.12], [24, 0.12], [36, 0.08], [48, 0.06]],
]

## Daily wages in AED (Economy.daily_wages, paid with the rent at closing). You run the cart
## and the stall alone; the truck takes one helper. From the kiosk up every role the stand
## has is paid: the cashier at the counter, a cook or barista for each kitchen station that is
## running (times the stage's SERVICE.kitchen_crew, the hands it puts on every station) and
## each dining worker (Economy.dining_workers) beyond "counter_covers_tables" (a kiosk's few
## tables are cleared by its counter crew, so its terrace costs no extra wage). "grade" is the
## pay per head by plot stage: a restaurant hires trained cooks and waiters, a flagship a
## senior brigade.
const WAGES := {
	"helper": 60.0,
	"helper_from": 2,
	"roles": {"cashier": 40.0, "cook": 45.0, "barista": 35.0, "server": 40.0},
	"counter_covers_tables": [0, 0, 0, 1, 0, 0],
	"grade": [0.0, 0.0, 0.0, 1.1, 1.8, 2.6],
}

## Rigged people on the street at once (iPhone frame time). Buyers are the only ones who can
## stop and buy; ambient walkers are scenery on their own budget so they never take a
## buyer's place. Counter tiers (levels 4/7/10) add "per_counter_tier" buyers (rounded down).
const GUEST_BUDGET := {
	"buyers": [4, 6, 7, 8, 9, 10],
	## counter tiers never take a stage past this many buyers
	"buyers_max": [5, 8, 9, 10, 11, 11],
	"per_counter_tier": 0.5,
	"ambient": [2, 2, 2, 1, 1, 1],
	"total_max": 12,
	## a would-be rival or price refusal only gets a body while this many buyer places are free
	"spare_for_reactions": 3,
}

const STATION_GROUPS := [["front", "build.group.front"], ["kitchen", "build.group.kitchen"], ["dining", "build.group.dining"], ["extras", "build.group.extras"]]
## Visual tiers: a station looks different from level 1, 4, 7 and 10 (station_tier()).
const STATION_TIERS := [1, 4, 7, 10]

## Stations with levels: cost(level -> level+1) = base * growth^level. Level 0 is the basic
## equipment that comes with the stage ("owned_from": 1 means the station does nothing until
## its first level is bought). "scope": rig stations travel with you, plot stations stay.
const STATIONS := {
	"counter": {"name": "station.counter", "desc": "station.counter.desc", "effect": "station.counter.effect", "group": "front",
		"base": 250.0, "growth": 1.22, "max": 20, "min_stage": 0, "scope": "any", "icon": "icons/stand-big",
		"per_level": 0.10, "queue_per_level": 1, "roles": ["cashier"]},
	"grill": {"name": "station.grill", "desc": "station.grill.desc", "effect": "station.grill.effect", "group": "kitchen",
		"base": 300.0, "growth": 1.22, "max": 25, "min_stage": 0, "scope": "any", "icon": "icons/grill-double",
		"per_level": 0.30, "kinds": ["grill"], "roles": ["cook"]},
	"doner": {"name": "station.doner", "desc": "station.doner.desc", "effect": "station.doner.effect", "group": "kitchen",
		"base": 900.0, "growth": 1.22, "max": 20, "min_stage": 1, "scope": "any", "icon": "food/doner-spit", "owned_from": 1,
		"per_level": 0.30, "kinds": ["doner"], "roles": ["cook"], "unlocks_items": ["shawarma"]},
	"fryer": {"name": "station.fryer", "desc": "station.fryer.desc", "effect": "station.fryer.effect", "group": "kitchen",
		"base": 400.0, "growth": 1.22, "max": 15, "min_stage": 1, "scope": "any", "icon": "icons/fryer", "owned_from": 1,
		"per_level": 0.30, "kinds": ["fry"], "roles": ["cook"], "unlocks_items": ["fries"]},
	"karak": {"name": "station.karak", "desc": "station.karak.desc", "effect": "station.karak.effect", "group": "kitchen",
		"base": 200.0, "growth": 1.22, "max": 15, "min_stage": 0, "scope": "any", "icon": "icons/karak-station",
		"per_level": 0.30, "kinds": ["drink"], "roles": ["barista"]},
	"sweets": {"name": "station.sweets", "desc": "station.sweets.desc", "effect": "station.sweets.effect", "group": "kitchen",
		"base": 2500.0, "growth": 1.25, "max": 10, "min_stage": 2, "scope": "any", "icon": "food/sweets-counter", "owned_from": 1,
		"per_level": 0.30, "kinds": ["sweet"], "roles": ["cook"], "unlocks_items": ["saffron_cake", "sago_halwa", "omani_halwa"]},
	"juice": {"name": "station.juice", "desc": "station.juice.desc", "effect": "station.juice.effect", "group": "kitchen",
		"base": 1800.0, "growth": 1.20, "max": 10, "min_stage": 3, "scope": "plot", "icon": "icons/juice-bar", "owned_from": 1, "later": true,
		"per_level": 0.30, "kinds": ["juice"], "roles": ["barista"]},
	"coldbox": {"name": "station.coldbox", "desc": "station.coldbox.desc", "effect": "station.coldbox.effect", "group": "kitchen",
		"base": 800.0, "growth": 1.5, "max": 3, "min_stage": 0, "scope": "any", "icon": "icons/fridge",
		"spoil_meat": [0.35, 0.10, 0.10, 0.0], "spoil_veg": [0.20, 0.20, 0.0, 0.0]},
	"signage": {"name": "station.signage", "desc": "station.signage.desc", "effect": "station.signage.effect", "group": "extras",
		"base": 500.0, "growth": 1.25, "max": 15, "min_stage": 0, "scope": "any", "icon": "icons/neon-sign",
		"attract_per_level": 0.04},
	"lights": {"name": "station.lights", "desc": "station.lights.desc", "effect": "station.lights.effect", "group": "extras",
		"base": 600.0, "growth": 1.25, "max": 10, "min_stage": 1, "scope": "any", "icon": "icons/string-lights",
		"evening_traffic_per_level": 0.08, "evening_from": 18.0},
	"music": {"name": "station.music", "desc": "station.music.desc", "effect": "station.music.effect", "group": "extras",
		"base": 650.0, "growth": 1.3, "max": 5, "min_stage": 0, "scope": "any", "icon": "icons/dallah",
		"satisfaction_per_level": 0.02, "attract_per_level": 0.03},
	"shade": {"name": "station.shade", "desc": "station.shade.desc", "effect": "station.shade.effect", "group": "extras",
		"base": 550.0, "growth": 1.25, "max": 8, "min_stage": 0, "scope": "any", "icon": "icons/shade-sail",
		"hot_traffic_per_level": 0.04, "hot_satisfaction_per_level": 0.02, "storm_cut": 0.5},
	"seating": {"name": "station.seating", "desc": "station.seating.desc", "effect": "station.seating.effect", "group": "dining",
		"base": 800.0, "growth": 1.22, "max": 25, "min_stage": 3, "scope": "plot", "icon": "icons/table-set", "owned_from": 1,
		"seats_per_level": 2, "roles": ["server", "cleaner"]},
	"majlis": {"name": "station.majlis", "desc": "station.majlis.desc", "effect": "station.majlis.effect", "group": "dining",
		"base": 6000.0, "growth": 1.25, "max": 10, "min_stage": 4, "scope": "plot", "icon": "icons/majlis", "owned_from": 1,
		"seats_per_level": 4, "satisfaction_per_level": 0.04, "spend_per_level": 0.03},
	"valet": {"name": "station.valet", "desc": "station.valet.desc", "effect": "station.valet.effect", "group": "front",
		"base": 3000.0, "growth": 1.20, "max": 15, "min_stage": 3, "scope": "plot", "icon": "icons/valet", "owned_from": 1, "later": true,
		"cars_per_hour_per_level": 4.0, "roles": ["host"]},
	"washroom": {"name": "station.washroom", "desc": "station.washroom.desc", "effect": "station.washroom.effect", "group": "dining",
		"base": 4000.0, "growth": 1.30, "max": 5, "min_stage": 4, "scope": "plot", "icon": "icons/mop-bucket", "owned_from": 1, "later": true,
		"satisfaction_per_level": 0.03, "seats_supported_per_level": 12, "roles": ["cleaner"]},
	"staffroom": {"name": "station.staffroom", "desc": "station.staffroom.desc", "effect": "station.staffroom.effect", "group": "extras",
		"base": 5000.0, "growth": 1.30, "max": 5, "min_stage": 4, "scope": "plot", "icon": "icons/helper", "owned_from": 1, "later": true,
		"staff_per_level": 1, "xp_mult_per_level": 0.2},
	"office": {"name": "station.office", "desc": "station.office.desc", "effect": "station.office.effect", "group": "extras",
		"base": 0.0, "growth": 1.0, "max": 1, "min_stage": 4, "scope": "plot", "icon": "icons/helper", "later": true,
		"roles": ["manager"], "virtual": true},
}

## What each station is for (the advisor groups its advice by it; Autoplayer.rank tags every
## candidate): "capacity" serves more people, "quality" makes them happier (fame), "freshness"
## keeps stock (buy ahead, less spoilage), "reach" brings more people past or in.
## Stages are capacity, dishes quality, campaigns and moves reach.
const STATION_CATEGORY := {
	"counter": "capacity", "grill": "capacity", "doner": "capacity", "fryer": "capacity", "karak": "capacity",
	"sweets": "capacity", "juice": "capacity", "seating": "capacity", "valet": "capacity", "staffroom": "capacity",
	"office": "capacity",
	"music": "quality", "shade": "quality", "majlis": "quality", "washroom": "quality",
	"coldbox": "freshness",
	# the lights bring evening passers; they make nobody happier
	"signage": "reach", "lights": "reach",
}

## Older saves bought these one-off upgrades and vehicles; load_game() turns them into
## station levels, stages or refunds (see Game._migrate_legacy).
const LEGACY_VEHICLES := {"cart": 0.0, "truck": 2500.0, "truck2": 7000.0}
const LEGACY_UPGRADES := {
	"cart2": {"name": "up.cart2", "cost": 750.0}, "grill2": {"name": "up.grill2", "cost": 1100.0},
	"fridge": {"name": "up.fridge", "cost": 800.0}, "fridge2": {"name": "up.fridge2", "cost": 2100.0},
	"awning": {"name": "up.awning", "cost": 550.0}, "speaker": {"name": "up.speaker", "cost": 650.0},
	"neon": {"name": "up.neon", "cost": 1000.0}, "seating": {"name": "up.seating", "cost": 800.0},
	"helper": {"name": "up.helper", "cost": 300.0}, "sweets": {"name": "up.sweets", "cost": 2500.0},
}

const RECIPE_SLIDERS := {
	"meat": {"name": "recipe.meat", "min": 1, "max": 3, "default": 2},
	"veg": {"name": "recipe.veg", "min": 0, "max": 3, "default": 2},
	"sauce": {"name": "recipe.sauce", "min": 0, "max": 3, "default": 1},
}

const WEATHER := {
	"sunny": {"name": "weather.sunny", "traffic": 1.0, "drink": 1.0, "food": 1.0, "sky": Color(0.58, 0.8, 0.98), "light": 1.05},
	"hot": {"name": "weather.hot", "traffic": 0.85, "drink": 1.9, "food": 0.85, "sky": Color(0.86, 0.82, 0.7), "light": 1.2},
	"cloudy": {"name": "weather.cloudy", "traffic": 0.95, "drink": 0.85, "food": 1.0, "sky": Color(0.76, 0.79, 0.82), "light": 0.8},
	"sandstorm": {"name": "weather.sandstorm", "traffic": 0.4, "drink": 0.7, "food": 0.9, "sky": Color(0.8, 0.66, 0.44), "light": 0.55},
	"breeze": {"name": "weather.breeze", "traffic": 1.2, "drink": 0.8, "food": 1.15, "sky": Color(0.55, 0.78, 0.98), "light": 1.0},
}
const WEATHER_ODDS := {"sunny": 0.40, "hot": 0.25, "cloudy": 0.15, "sandstorm": 0.08, "breeze": 0.12}
const FORECAST_ACCURACY := 0.72
const BAD_WEATHER := "sandstorm"

## "min_stage" = the plot stage tier needed to set up there; "competition" = share of customers
## rival stalls take unless you promote; "promo_power" = how much louder promotions are in that
## crowd; "car_access" = how well a valet/parking station works here (customers by car);
## "groups" = how often a buyer orders for a family or an office (see PARTY_SIZES).
const LOCATIONS := {
	"fahidi": {"name": "loc.fahidi", "desc": "loc.fahidi.desc", "groups": 0.8, "rent": 0.0, "traffic": 0.2, "price_tol": 0.95, "quality_care": 0.8,
		"patience": 1.0, "exposure": 1.0, "peaks": [13.0, 19.0], "layout": "fahidi", "unlock_pop": 0.0, "min_stage": 0, "car_access": 0.3},
	"creek": {"name": "loc.creek", "desc": "loc.creek.desc", "groups": 1.15, "rent": 70.0, "traffic": 0.55, "price_tol": 1.0, "quality_care": 0.9,
		"patience": 1.2, "exposure": 1.6, "hot_bonus": 0.2, "peaks": [13.0, 17.0], "layout": "creek", "unlock_pop": 0.0, "min_stage": 0, "car_access": 0.6},
	"metro": {"name": "loc.metro", "desc": "loc.metro.desc", "groups": 1.3, "rent": 175.0, "traffic": 0.7, "price_tol": 1.1, "quality_care": 0.85,
		"patience": 0.6, "exposure": 0.7, "peaks": [9.0, 18.0], "layout": "metro", "unlock_pop": 0.0, "min_stage": 1, "car_access": 0.4},
	"jbr": {"name": "loc.jbr", "desc": "loc.jbr.desc", "groups": 1.3, "rent": 250.0, "traffic": 0.65, "price_tol": 1.15, "quality_care": 0.9,
		"patience": 1.1, "exposure": 1.8, "hot_bonus": 0.8, "peaks": [14.0, 18.0], "layout": "jbr", "unlock_pop": 0.30, "min_stage": 1, "car_access": 0.8},
	"downtown": {"name": "loc.downtown", "desc": "loc.downtown.desc", "groups": 1.5, "rent": 700.0, "traffic": 0.95, "price_tol": 1.3, "quality_care": 1.3,
		"patience": 0.9, "exposure": 0.9, "peaks": [12.5, 19.5], "layout": "downtown", "unlock_pop": 0.45, "min_stage": 2, "car_access": 1.0},
	"mall": {"name": "loc.mall", "desc": "loc.mall.desc", "groups": 1.5, "rent": 850.0, "traffic": 1.15, "price_tol": 1.25, "quality_care": 1.2,
		"patience": 1.0, "exposure": 0.0, "peaks": [13.0, 20.0], "layout": "mall", "unlock_pop": 0.45, "min_stage": 2, "car_access": 1.2,
		"competition": 0.55, "promo_power": 1.8},
	"gv": {"name": "loc.gv", "desc": "loc.gv.desc", "groups": 1.6, "rent": 550.0, "traffic": 1.6, "price_tol": 1.35, "quality_care": 1.1,
		"patience": 1.0, "exposure": 0.8, "peaks": [20.0, 23.0], "layout": "gv", "unlock_pop": 0.60, "min_stage": 2, "hours": [16, 24], "car_access": 1.0,
		"competition": 0.7, "promo_power": 2.0},
}

const STAGES := {
	"dubai": {"name": "stage.dubai", "locations": ["fahidi", "creek", "metro", "jbr", "downtown", "mall", "gv"]},
}

## The opening buzz: a new stand is the talk of the street. Passers-by are multiplied by
## "traffic" on day 1, fading in a straight line to x1.0 after "days" days (Game.opening_boost,
## Economy.opening_boost). Every place gets it; the steady-state traffic above is unchanged.
## x3.5 on day 1 is what lets a 4-place cart serve 14-18 buyers in its first week: the
## street is busier than the cart (crowd turn-aways teach that levels pay), and the stall
## is in reach by day 9-14 instead of ~25.
const OPENING := {"days": 14, "traffic": 3.5}

## Promotions (Promote tab). "boost" = extra stop chance while the campaign runs, times the
## place's promo_power (Economy.stop_probability); it also drowns out rivals at the Mall and
## Global Village (Economy.competition_loss). "cost" is the cart's price: a bigger stand's
## campaign reaches more people and costs PROMO_SCALE[stage tier] times as much
## (Economy.campaign_cost), so each campaign pays about the same share at every stage when
## the stand has room for more guests. "days" counts the day it starts.
## chat: the boost grows with the guests served so far (Game.total_served), full at
##   "regulars_full".
## blogger: needs "min_popularity" (a fame level's "from", Data.FAME_LEVELS); the boost follows the recent guests'
##   satisfaction (Game.recent_satisfaction) from none at "sat_floor" to full at "sat_full";
##   when it ends, the review moves popularity by "review" (up when the campaign days averaged
##   "review_good" or better, down below "review_bad").
const PROMO_SCALE := [1.0, 3.0, 4.5, 8.0, 25.0, 35.0]
## Game.promo_preview flags a campaign "capped" when the stand already turns away this many
## would-be buyers (crowd) for every one it serves: most of the extra guests would walk on.
const PROMO_FULL := 0.75
const MARKETING := {
	"samples": {"name": "mk.samples", "desc": "mk.samples.desc", "cost": 20.0, "days": 1, "boost": 0.5, "icon": "icons/promo-samples"},
	"social": {"name": "mk.social", "desc": "mk.social.desc", "cost": 40.0, "days": 3, "boost": 0.3, "icon": "icons/promo-video"},
	"chat": {"name": "mk.chat", "desc": "mk.chat.desc", "cost": 60.0, "days": 5, "boost": 0.35, "regulars_full": 3000, "icon": "icons/promo-chat"},
	"maps": {"name": "mk.maps", "desc": "mk.maps.desc", "cost": 70.0, "days": 14, "boost": 0.12, "icon": "icons/promo-maps"},
	"blogger": {"name": "mk.blogger", "desc": "mk.blogger.desc", "cost": 60.0, "days": 3, "boost": 0.6, "icon": "icons/promo-blogger",
		"min_popularity": 0.45, "sat_floor": 0.3, "sat_full": 0.8, "review": 0.02, "review_good": 0.7, "review_bad": 0.5},
}
## The campaign the play guide shows first (a day-1 option).
const STARTER_PROMO := "samples"
## Campaigns of saves before version 5 (Game.load_game refunds the days left of those that
## are gone, at these prices; "social" carries on, clamped to its new length).
const LEGACY_MARKETING := {
	"fliers": {"cost": 150.0, "days": 1},
	"posters": {"cost": 450.0, "days": 3},
	"social": {"cost": 750.0, "days": 7},
	"radio": {"cost": 1300.0, "days": 5},
}

## The goal ladder: one goal at a time, claimed from the Goals tab. "req" types are evaluated
## by Economy.goal_progress() against Game.goal_snapshot(). "say" = the mentor's line on claim.
## Thresholds follow the played day: a cart serves 10-25 buyers, a restaurant 25-45 buyers
## carrying 200-420 portions ("plates"), a kiosk terrace seats 5-12 diners a day.
## "fame" n = a level index of FAME_LEVELS (the ids stars15/25/45 are kept: saves hold them).
## Maryam is the cook and the voice of the game: she teaches, thanks, warns and tells her
## own story in the first person. Uncle Saeed (the cart's first owner) lives in her story.
const MENTOR := "mentor.maryam"
## Maryam's story, one page at a time as the stand grows (strings story.<id>.title / .text).
## A page is told on the first morning its `when` holds, in this order, one a morning:
## start | days n (days traded) | fame n (fame level) | stage n (best stand built) |
## rented (traded a day where rent is charged) | wages (a crew is paid).
const STORY := [
	{"id": "cart", "when": {"type": "start"}},
	{"id": "first_guests", "when": {"type": "days", "n": 1}},
	{"id": "known", "when": {"type": "fame", "n": 1}},
	{"id": "stall", "when": {"type": "stage", "n": 1}},
	{"id": "first_rent", "when": {"type": "rented"}},
	{"id": "favourite", "when": {"type": "fame", "n": 2}},
	{"id": "truck", "when": {"type": "stage", "n": 2}},
	{"id": "crew", "when": {"type": "wages"}},
	{"id": "talk", "when": {"type": "fame", "n": 3}},
	{"id": "kiosk", "when": {"type": "stage", "n": 3}},
	{"id": "restaurant", "when": {"type": "stage", "n": 4}},
	{"id": "legend", "when": {"type": "fame", "n": 4}},
	{"id": "flagship", "when": {"type": "stage", "n": 5}},
]
const GOALS := [
	{"id": "first_30", "req": {"type": "day_served", "n": 8}, "reward": {"money": 250.0}, "say": "goal.first_30.say"},
	{"id": "counter1", "req": {"type": "station_level", "station": "counter", "n": 1}, "reward": {"money": 300.0}, "say": "goal.counter1.say"},
	{"id": "stars15", "req": {"type": "fame", "n": 1}, "reward": {"money": 300.0, "popularity": 0.02}, "say": "goal.stars15.say"},
	{"id": "dish1", "req": {"type": "dish_level", "n": 1}, "reward": {"money": 300.0}, "say": "goal.dish1.say"},
	{"id": "served200", "req": {"type": "total_served", "n": 150}, "reward": {"money": 400.0}, "say": "goal.served200.say"},
	{"id": "creek", "req": {"type": "location", "id": "creek"}, "reward": {"money": 300.0}, "say": "goal.creek.say"},
	{"id": "grill3", "req": {"type": "station_level", "station": "grill", "n": 2}, "reward": {"money": 300.0}, "say": "goal.grill3.say"},
	{"id": "stall", "req": {"type": "stage", "n": 1}, "reward": {"money": 600.0}, "say": "goal.stall.say"},
	{"id": "shawarma", "req": {"type": "item_unlocked", "id": "shawarma"}, "reward": {"money": 500.0}, "say": "goal.shawarma.say"},
	{"id": "profit400", "req": {"type": "day_profit", "n": 300.0}, "reward": {"money": 600.0}, "say": "goal.profit400.say"},
	{"id": "coldbox1", "req": {"type": "station_level", "station": "coldbox", "n": 1}, "reward": {"money": 600.0}, "say": "goal.coldbox1.say"},
	{"id": "stars25", "req": {"type": "fame", "n": 3}, "reward": {"money": 800.0}, "say": "goal.stars25.say"},
	{"id": "truck", "req": {"type": "stage", "n": 2}, "reward": {"money": 1500.0}, "say": "goal.truck.say"},
	{"id": "downtown", "req": {"type": "location_any", "ids": ["downtown", "mall", "gv"]}, "reward": {"money": 1500.0}, "say": "goal.downtown.say"},
	{"id": "levels20", "req": {"type": "levels_owned", "n": 20}, "reward": {"money": 2000.0}, "say": "goal.levels20.say"},
	{"id": "kiosk", "req": {"type": "stage", "n": 3}, "reward": {"money": 4000.0}, "say": "goal.kiosk.say"},
	{"id": "diners50", "req": {"type": "day_dine_in", "n": 8}, "reward": {"money": 3000.0}, "say": "goal.diners50.say"},
	{"id": "served300", "req": {"type": "day_portions", "n": 300}, "reward": {"money": 6000.0}, "say": "goal.served300.say"},
	{"id": "levels60", "req": {"type": "levels_owned", "n": 60}, "reward": {"money": 10000.0}, "say": "goal.levels60.say"},
	{"id": "stars45", "req": {"type": "fame", "n": 4}, "reward": {"money": 12000.0}, "say": "goal.stars45.say"},
]

## One level of FAME_LEVELS (clamped).
static func fame_def(level: int) -> Dictionary:
	return FAME_LEVELS[clampi(level, 0, FAME_LEVELS.size() - 1)]

## Thought-bubble keys per mood; the number of lines per mood is in BUBBLE_COUNT.
const BUBBLE_COUNT := {"great": 5, "ok": 4, "bad_quality": 4, "too_pricey": 3, "too_slow": 3, "queue_full": 2,
	"sold_out": 3, "hot": 2, "sandstorm": 2, "breeze": 2, "rival": 3, "sweet": 2, "dine_in": 2}

## 0 = not owned, then 1..4 as the level crosses STATION_TIERS (visual tiers).
static func station_tier(level: int) -> int:
	var t := 0
	for threshold in STATION_TIERS:
		if level >= int(threshold):
			t += 1
	return t

static func stage_def(tier: int) -> Dictionary:
	return PLOT_STAGES[clampi(tier, 0, PLOT_STAGES.size() - 1)]

static func stage_tier_of(id: String) -> int:
	for i in range(PLOT_STAGES.size()):
		if PLOT_STAGES[i]["id"] == id:
			return i
	return 0

## Reference unit price = the cheapest bulk price (used for unit cost estimates).
static func reference_unit_price(ingredient: String) -> float:
	var packs: Array = INGREDIENTS[ingredient]["packs"]
	var best := INF
	for p in packs:
		best = minf(best, float(p[1]) / float(p[0]))
	return best

## What one unit costs from the smallest pack: the honest price of an ingredient never
## bought yet (a new stand tops up with small packs), so a dish's cost is not shown at the
## bulk rate only the biggest packs earn (Game.ingredient_cost).
static func starter_unit_price(ingredient: String) -> float:
	var packs: Array = INGREDIENTS[ingredient]["packs"]
	var small: Array = packs[0]
	for p in packs:
		if int(p[0]) < int(small[0]):
			small = p
	return float(small[1]) / float(small[0])

## Highest price multiple of the base price allowed at a location (see PRICE_CAP_BASE).
static func price_cap_mult(loc: Dictionary, stage: Dictionary = {}) -> float:
	var cap := PRICE_CAP_BASE + PRICE_CAP_PER_RENT * float(loc.get("rent", 0.0))
	if loc.has("price_cap"):
		cap = float(loc["price_cap"])
	return cap + float(stage.get("price_cap_bonus", 0.0))

static func location_hours(location_id: String) -> Array:
	var loc: Dictionary = LOCATIONS[location_id]
	if loc.has("hours"):
		return loc["hours"]
	return [DAY_START_HOUR, DAY_END_HOUR]

static func pick_bubble(key: String, rng: RandomNumberGenerator) -> String:
	var n := int(BUBBLE_COUNT.get(key, 1))
	return TranslationServer.translate("bubble.%s.%d" % [key, rng.randi_range(1, n)])
