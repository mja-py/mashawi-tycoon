class_name Advisor
## The built-in advisor: reads the player's own history, forecast and stand and says, in
## plain numbers, what to do next. Pure and offline: it never buys, edits or rolls dice.
##
## An insight is {id, mood, text, gain, panel, detail, dish}:
##   mood   a face for `Icons.mood_icon` (great / ok / bad / pricey / slow / sold_out / full / rival)
##   text   the translated sentence, numbers filled in
##   gain   the estimated AED per day it is worth (0 when it cannot be priced)
##   sort   where it stands among insights of its priority (the gain, unless a line is held back)
##   panel / detail / dish   where the "Show me" button goes in the prep menus

const REPORT_TOP := 3
const SHEET_TOP := 6
## A loss reason must cost at least this many guests before it is worth a line.
const MIN_LOST := 2
## Order of the list: a reward waiting, then yesterday's losses, then what to buy, then the
## weather, then observations. Within a group the larger estimated gain comes first.
const PRIORITY := {"debt": -2, "lesson": -1, "goal_ready": 0, "short": 1,
	"sold_out": 1, "line": 1, "pricey": 1, "no_item": 1, "spoil": 1, "rival": 1, "raise": 1,
	"buy": 2, "save": 2, "move": 2, "promo": 2, "stage_at": 2,
	"buy_2": 2, "save_2": 2, "move_2": 2, "promo_2": 2, "stage_at_2": 2,
	"hot": 3, "sandstorm": 3, "breeze": 3}
## Insights whose `gain` is a one-off or only a sorting weight, or whose sentence already
## names the daily figure (purchases, a better place): no second "about +AED n a day" line.
const NO_DAILY := ["buy", "buy_2", "move", "move_2", "save", "save_2", "stage_at", "stage_at_2", "goal_ready", "debt", "goal_near", "trend_down", "trend_up", "quiet", "opening", "dead_dish", "hot", "sandstorm", "breeze", "clean", "start", "lesson", "short", "best_place"]

## The mentor's milestone lessons once the first-day lessons are over: each one leads the
## planning strip on the day its moment comes (Game.tutorial["lessons"] = {id: that day}),
## then steps aside for the usual advice. In the order they are checked.
const LESSONS := ["fame", "grow", "places", "wages", "fixed", "tables", "restaurant"]

static func _t(key: String) -> String:
	return TranslationServer.translate(key)

static func _money(v: float) -> String:
	return Loc.money(roundf(v))

static func _insight(id: String, mood: String, text: String, gain: float = 0.0, panel: String = "", detail: String = "", dish: String = "") -> Dictionary:
	return {"id": id, "mood": mood, "text": text, "gain": gain, "sort": gain, "panel": panel, "detail": detail, "dish": dish,
		"prio": int(PRIORITY.get(id, 4)), "daily": not NO_DAILY.has(id)}

## What one more served guest earned on the day `r` (falls back to a modest figure).
static func _margin(r: Dictionary) -> float:
	var served := int(r.get("served", 0))
	if served <= 0:
		return 5.0
	return maxf(1.0, (float(r.get("revenue", 0.0)) - float(r.get("cogs", 0.0))) / served)

## A cold box advised as a purchase already says why: drop the spoilage line that points at it.
static func _one_coldbox_line(list: Array[Dictionary]) -> Array[Dictionary]:
	if not list.any(func(it: Dictionary) -> bool: return int(it["prio"]) == 2 and String(it["detail"]) == "coldbox"):
		return list
	return list.filter(func(it: Dictionary) -> bool: return not (it["id"] == "spoil" and String(it["detail"]) == "coldbox"))

## The three things most worth doing after the day `r` (a history row).
static func for_report(r: Dictionary) -> Array[Dictionary]:
	var out := _day_insights(r)
	out.append_array(_buy_insights(r))
	out = _one_coldbox_line(out)
	if out.is_empty():
		out.append(_insight("clean", "great", _t("adv.clean")))
	return _top(out, REPORT_TOP)

## Everything the advice depends on. The ranking behind it runs dozens of estimates, so the
## strip, the sheet and the report share one answer until this changes.
static var _memo := {}

static func _state_key() -> int:
	return [Game.day, Game.history.size(), Game.location, Game.forecast, Game.goal_index, roundi(Game.money),
		Game.rig, Game.plots, Game.menu, Game.marketing, Game.tutorial.get("lessons", {}), Game.tutorial.get("active", false), TranslationServer.get_locale()].hash()

static func _ranked() -> Dictionary:
	var key := _state_key()
	if int(_memo.get("rank_key", 0)) != key or not _memo.has("rank"):
		_memo["rank_key"] = key
		_memo["rank"] = Autoplayer.rank([], null, true)
	return _memo["rank"]

## The planning sheet: yesterday's lessons, tomorrow's weather, goals and the best buy.
static func for_prep() -> Array[Dictionary]:
	var key := _state_key()
	if int(_memo.get("prep_key", 0)) == key and _memo.has("prep"):
		return _memo["prep"]
	var prep := _for_prep()
	_memo["prep_key"] = key
	_memo["prep"] = prep
	return prep

static func _for_prep() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var last: Dictionary = Game.history.back() if not Game.history.is_empty() else {}
	if not last.is_empty():
		out.append_array(_day_insights(last))
	out.append_array(_buy_insights(last))
	out = _one_coldbox_line(out)
	out.append_array(_lesson_insights())
	out.append_array(_debt_insights())
	out.append_array(_short_cash_insights())
	out.append_array(_forecast_insights())
	out.append_array(_goal_insights())
	out.append_array(_opening_insights())
	if out.is_empty():
		out.append(_insight("start", "great", _t("adv.start")))
	return _top(out, SHEET_TOP)

## One line for the strip above the planning screen.
static func headline() -> Dictionary:
	var all := for_prep()
	return all[0] if not all.is_empty() else {}

static func _top(list: Array[Dictionary], n: int) -> Array[Dictionary]:
	var seen := {}
	var unique: Array[Dictionary] = []
	for it in list:
		if not seen.has(it["id"]):
			seen[it["id"]] = true
			unique.append(it)
	unique.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["prio"]) != int(b["prio"]):
			return int(a["prio"]) < int(b["prio"])
		return float(a.get("sort", a["gain"])) > float(b.get("sort", b["gain"])))
	# Purchases and losses share the list: up to two things to buy (of different kinds), and
	# the costliest loss always has a place when there is one.
	var buys := unique.filter(func(it: Dictionary) -> bool: return int(it["prio"]) == 2)
	var rest := unique.filter(func(it: Dictionary) -> bool: return int(it["prio"]) != 2)
	var buy_slots := mini(buys.size(), 2 if n >= 3 else 1)
	if rest.is_empty():
		buy_slots = mini(buys.size(), n)
	var out: Array[Dictionary] = []
	out.append_array(rest.slice(0, maxi(0, n - buy_slots)))
	out.append_array(buys.slice(0, n - out.size()))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["prio"]) != int(b["prio"]):
			return int(a["prio"]) < int(b["prio"])
		return float(a.get("sort", a["gain"])) > float(b.get("sort", b["gain"])))
	return out

# ------------------------------------------------------------------ the day's losses

static func _day_insights(r: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var served := int(r.get("served", 0))
	var margin := _margin(r)
	var sold_out := int(r.get("sold_out", 0))
	if sold_out >= MIN_LOST:
		out.append(_insight("sold_out", "sold_out", _t("adv.sold_out") % sold_out, sold_out * margin, "supplies"))
	var line := int(r.get("left_wait", 0)) + int(r.get("queue_full", 0))
	var bottleneck := String(r.get("bottleneck", ""))
	if line >= MIN_LOST or (bottleneck != "" and bottleneck != "arrivals"):
		# Yesterday's bottleneck may be a station this stand does not have (after a move).
		var station := bottleneck if Data.STATIONS.has(bottleneck) and (Game.stage_def()["stations"] as Array).has(bottleneck) else "counter"
		var station_name := _t(Data.STATIONS[station]["name"])
		var text := _t("adv.busy") % station_name
		if line == 1:
			text = _t("adv.line_1") % station_name
		elif line > 1:
			text = _t("adv.line") % [line, station_name]
		out.append(_insight("line", "slow", text, maxf(line, 2) * margin, "build", station))
	var crowd := int(r.get("crowd", 0))
	# A full stand is normal on a good day. It is worth a line only when the stand turned
	# away more people than it served, and then as an observation after the purchases:
	# testers read "get a bigger stand" every single day as the game's only idea.
	if crowd >= 8 and crowd >= served:
		var bigger := Game.next_stage_def()
		if bigger.is_empty() or bigger.get("later", false):
			out.append(_insight("crowd", "full", _t("adv.crowd_counter") % crowd, crowd * margin * 0.3, "build", "counter"))
		else:
			out.append(_insight("crowd", "full", _t("adv.crowd") % crowd, crowd * margin * 0.3, "build", "stage"))
	var pricey := int(r.get("too_pricey", 0))
	if pricey >= MIN_LOST:
		var dish := _priciest_dish()
		if dish != "":
			out.append(_insight("pricey", "pricey", _t("adv.pricey") % [pricey, _t(Data.MENU_ITEMS[dish]["name"])], pricey * margin * 0.7, "menu", "", dish))
	var extras := _missing_extras(r)
	if not extras.is_empty():
		out.append(extras)
	var spoiled := float(r.get("spoil_cost", 0.0))
	if spoiled >= 8.0 and spoiled >= 0.12 * float(r.get("cogs", 0.0)):
		var has_box := Game.station_level("coldbox") > 0
		out.append(_insight("spoil", "bad", _t("adv.spoil_box" if has_box else "adv.spoil") % _money(spoiled), spoiled * 0.6,
			"supplies" if has_box else "build", "" if has_box else "coldbox"))
	var rivals := int(r.get("lost_rival", 0))
	if rivals >= 3:
		out.append(_insight("rival", "rival", _t("adv.rival") % rivals, rivals * margin * 0.5, "promote"))
	# Demand is the limit: nobody was turned away, the stand was simply quiet.
	var passers := int(r.get("passers", 0))
	if bottleneck == "arrivals" and line + crowd + sold_out == 0 and passers > 0:
		out.append(_insight("quiet", "ok", _t("adv.quiet") % [served, passers], 0.5))
	# Room to charge more: guests were delighted, nobody complained about price.
	if served >= 6 and float(r.get("satisfaction", 0.0)) >= 0.75 and pricey == 0:
		var raise := _raise_candidate()
		if not raise.is_empty():
			out.append(_insight("raise", "great", _t("adv.raise") % [roundi(float(r["satisfaction"]) * 100.0), _t(Data.MENU_ITEMS[raise["dish"]]["name"]), _money(raise["price"])],
				float(raise["gain"]), "menu", "", raise["dish"]))
	out.append_array(_trend_insights(r))
	return out

## The dish on sale whose price is furthest above its base (the likeliest "too pricey").
## When several share the top ratio (one multiplier on the whole menu), the food dish that
## sells most is the one the complaints are about.
static func _priciest_dish() -> String:
	var last: Dictionary = Game.history.back() if not Game.history.is_empty() else {}
	var sold: Dictionary = last.get("sold", {})
	var best := ""
	var best_key := [1.001, 0, 0]
	for id in Data.MENU_ITEMS:
		if not Game.is_on_sale(id):
			continue
		var ratio := snappedf(float(Game.menu[id]["price"]) / float(Data.MENU_ITEMS[id]["base_price"]), 0.01)
		var key := [ratio, 1 if Data.MENU_ITEMS[id]["kind"] == "food" else 0, int(sold.get(id, 0))]
		if key > best_key:
			best_key = key
			best = id
	return best

## Extras guests asked for with their order (a side, a drink, a sweet) that the stand had none
## of on sale, from the day's own count by kind. One wish is one lost add-on, valued at that
## kind's usual margin; "Show me" goes to the dish to switch on, or the station that unlocks it.
static func _missing_extras(r: Dictionary) -> Dictionary:
	var kinds: Dictionary = r.get("no_item_kinds", {})
	var kind := ""
	for k in kinds:
		if int(kinds[k]) >= 3 and (kind == "" or int(kinds[k]) > int(kinds[kind])):
			kind = String(k)
	if kind == "":
		return {}
	var n := int(kinds[kind])
	var label := kind
	for group in Data.MENU_GROUPS:
		if String(group[0]) == kind:
			label = _t(group[1])
	var price := 0.0
	var count := 0
	var dish := ""
	var station := ""
	for id in Data.MENU_ITEMS:
		var def: Dictionary = Data.MENU_ITEMS[id]
		if String(def["kind"]) != kind:
			continue
		price += float(def["base_price"])
		count += 1
		if Game.is_on_sale(id):
			return {} # the menu has changed since: one is on sale now
		if dish == "" and Game.item_available(id):
			dish = id
		var need := Game.required_station(def)
		if station == "" and need != "" and (Game.stage_def()["stations"] as Array).has(need) and Game.station_level(need) == 0:
			station = need
	var worth := n * (price / maxi(count, 1)) * 0.55
	if dish != "":
		return _insight("no_item", "bad", _t("adv.no_item") % [n, label], worth, "menu", "", dish)
	if station != "":
		return _insight("no_item", "bad", _t("adv.no_item_station") % [n, label, _t(Data.STATIONS[station]["name"])], worth, "build", station)
	return {}

## The best-selling dish that can still go up one dirham, if the estimate agrees that this
## one dish at +1, the rest of the menu untouched, earns more than today's prices.
static func _raise_candidate() -> Dictionary:
	var last: Dictionary = Game.history.back() if not Game.history.is_empty() else {}
	var sold: Dictionary = last.get("sold", {})
	var dish := ""
	var most := 0
	for id in sold:
		if Data.MENU_ITEMS.has(id) and Game.is_on_sale(id) and int(sold[id]) > most:
			var top := float(Game.price_range(id)[1])
			if float(Game.menu[id]["price"]) + 0.99 <= top:
				most = int(sold[id])
				dish = id
	if dish == "":
		return {}
	var price := float(Game.menu[dish]["price"]) + 1.0
	var now := float(Economy.throughput_estimate(Game.sim_context())["profit"])
	var up := float(Economy.throughput_estimate(Game.what_if({"prices": {dish: price}}))["profit"])
	if up <= now + 1.0:
		return {}
	return {"dish": dish, "price": price, "gain": up - now}

# ------------------------------------------------------------------ trends

static func _trend_insights(r: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h: Array = Game.history
	if h.size() < 4:
		return out
	# Profit, last three days against the three before.
	if h.size() >= 6:
		var recent := 0.0
		var before := 0.0
		for i in range(3):
			recent += _trading(h[h.size() - 1 - i])
			before += _trading(h[h.size() - 4 - i])
		if absf(before) > 30.0:
			var change := (recent - before) / absf(before)
			if change <= -0.25:
				out.append(_insight("trend_down", "bad", _t("adv.trend_down") % roundi(-change * 100.0), absf(recent - before) / 3.0 * 0.3))
			elif change >= 0.25:
				out.append(_insight("trend_up", "great", _t("adv.trend_up") % roundi(change * 100.0), 0.2))
	# A dish on the menu that nobody has ordered for five days.
	var window := mini(5, h.size())
	var counts := {}
	for i in range(window):
		var sold: Dictionary = h[h.size() - 1 - i].get("sold", {})
		for id in sold:
			counts[id] = int(counts.get(id, 0)) + int(sold[id])
	if window >= 5:
		for id in Data.MENU_ITEMS:
			# on sale on each of those days (rows record the prices charged), not just today
			var offered := true
			for i in range(window):
				if not (h[h.size() - 1 - i].get("prices", {}) as Dictionary).has(id):
					offered = false
			if offered and Game.is_on_sale(id) and int(counts.get(id, 0)) == 0:
				out.append(_insight("dead_dish", "ok", _t("adv.dead_dish") % _t(Data.MENU_ITEMS[id]["name"]), 2.0, "menu", "", id))
				break
	# The best place so far (needs two days in at least two places). Only days at today's stand
	# after the opening buzz count: a cart's buzz days against a later stall are no comparison.
	var by_place := {}
	for row in h:
		if int(row.get("stage", -1)) != Game.stage_tier() or int(row.get("day", 0)) <= int(Data.OPENING["days"]):
			continue
		var loc := String(row.get("location", ""))
		if not by_place.has(loc):
			by_place[loc] = [0.0, 0]
		by_place[loc][0] += _trading(row)
		by_place[loc][1] += 1
	var here := String(r.get("location", Game.location))
	var best_loc := ""
	var best_avg := -INF
	for loc in by_place:
		if int(by_place[loc][1]) >= 2:
			var avg: float = by_place[loc][0] / by_place[loc][1]
			if avg > best_avg:
				best_avg = avg
				best_loc = loc
	if best_loc != "" and best_loc != here and by_place.has(here) and int(by_place[here][1]) >= 2:
		var here_avg: float = by_place[here][0] / by_place[here][1]
		if best_avg > here_avg * 1.2 + 10.0 and Data.LOCATIONS.has(best_loc):
			out.append(_insight("best_place", "ok", _t("adv.best_place") % [_t(Data.LOCATIONS[best_loc]["name"]), _money(best_avg), _money(here_avg)],
				best_avg - here_avg, "place"))
	return out

## Seven-day figures for the sheet's Trends block: {days, served[], profit[], happy[], best_dish, best_count, share}.
static func trends(days: int = 14) -> Dictionary:
	var h: Array = Game.history
	var from := maxi(0, h.size() - days)
	var served: Array[float] = []
	var profit: Array[float] = []
	var happy: Array[float] = []
	var counts := {}
	var plates := 0
	for i in range(from, h.size()):
		var row: Dictionary = h[i]
		served.append(float(row.get("served", 0)))
		profit.append(float(row.get("profit", 0.0)))
		happy.append(float(row.get("satisfaction", 0.0)))
		var sold: Dictionary = row.get("sold", {})
		for id in sold:
			counts[id] = int(counts.get(id, 0)) + int(sold[id])
			plates += int(sold[id])
	var best := ""
	for id in counts:
		if best == "" or int(counts[id]) > int(counts[best]):
			best = id
	return {"days": h.size() - from, "served": served, "profit": profit, "happy": happy, "best_dish": best,
		"best_count": int(counts.get(best, 0)), "share": (float(counts.get(best, 0)) / plates) if plates > 0 else 0.0}

# ------------------------------------------------------------------ what to buy, weather, goals

## What an upgrade is for. The bot's ranking names a category on each candidate; this is the
## same table for a ranking that does not.
const CATEGORY := {"counter": "capacity", "grill": "capacity", "doner": "capacity", "fryer": "capacity", "karak": "capacity",
	"juice": "capacity", "sweets": "capacity", "seating": "capacity", "valet": "capacity", "staffroom": "capacity",
	"music": "quality", "shade": "quality", "majlis": "quality", "washroom": "quality", "lights": "reach",
	"coldbox": "freshness", "signage": "reach"}

static func category(c: Dictionary) -> String:
	if c.has("category"):
		return String(c["category"])
	match String(c["kind"]):
		"stage": return "capacity"
		"item", "enhance": return "quality"
		"move", "promo": return "reach"
	return String(CATEGORY.get(String(c["id"]), "capacity"))

## What to buy, priced by the same scoring the balance bot uses (`Autoplayer.rank` is
## side-effect free). Two lines at most, and never two of the same kind: the best buy overall,
## then the best of ANOTHER kind of upgrade (capacity, quality, freshness, reach), turning
## through the kinds day by day, so the advice is not "a bigger stand" every morning.
## A purchase out of reach is offered as something to save for.
static func _buy_insights(_r: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ranked := _ranked()
	var previews := {} # campaign id -> its full preview, read once
	var best := {} # category -> its best candidate (affordable ones win over ones to save for)
	for c in ranked["cands"]:
		if not bool(c["ok"]) or float(c["gain"]) <= 0.5 or float(c["net"]) <= 0.0:
			continue
		var kind := category(c)
		var have: Dictionary = best.get(kind, {})
		var better := have.is_empty() or (bool(c["affordable"]) and not bool(have["affordable"])) \
			or (bool(c["affordable"]) == bool(have["affordable"]) and float(c["score"]) > float(have["score"]))
		if better and _usable(c, previews):
			best[kind] = c
	if best.is_empty():
		return out
	var kinds: Array = best.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool:
		var ca: Dictionary = best[a]
		var cb: Dictionary = best[b]
		if bool(ca["affordable"]) != bool(cb["affordable"]):
			return bool(ca["affordable"])
		return float(ca["score"]) > float(cb["score"]))
	var first: Dictionary = best[kinds[0]]
	var lead := _purchase(first, bool(first["affordable"]), float(ranked["buffer"]), previews.get(String(first["id"]), {}) if String(first["kind"]) == "promo" else {})
	lead["category"] = String(kinds[0])
	out.append(lead)
	if kinds.size() > 1:
		var others := kinds.slice(1)
		var second: Dictionary = best[others[Game.day % others.size()]]
		var line := _purchase(second, bool(second["affordable"]), float(ranked["buffer"]), previews.get(String(second["id"]), {}) if String(second["kind"]) == "promo" else {})
		line["id"] = String(line["id"]) + "_2"
		line["category"] = category(second)
		line["prio"] = 2
		line["sort"] = float(line["sort"]) * 0.5 # after the best buy; the figure shown stays whole
		line["daily"] = not NO_DAILY.has(String(line["id"]))
		out.append(line)
	return out

## Whether a candidate can be offered as it stands. A campaign or a trip is something to do
## today or not at all: one the player cannot afford without touching the money kept for stock
## and rent is left out (they are not worth saving for). A campaign must still pay over its
## whole run, at more than one extra buyer a day, at a stand with room for them (the ranking
## used a one-day preview). A goal step out of reach that earns nothing by itself is not worth
## saving for either: the Goals tab already names the goal.
static func _usable(c: Dictionary, previews: Dictionary) -> bool:
	var kind := String(c["kind"])
	var affordable := bool(c["affordable"])
	if kind == "move" or kind == "promo":
		if not affordable:
			return false
	if kind == "promo":
		var id := String(c["id"])
		if not previews.has(id):
			previews[id] = Game.promo_preview(id)
		var p: Dictionary = previews[id]
		return not p.is_empty() and float(p["net"]) > 0.0 and roundi(float(p["extra_buyers_per_day"])) >= 1 and not bool(p.get("capped", false))
	var reward := float(c.get("reward", 0.0))
	if not affordable and reward > 0.0 and float(c["gain"]) - reward / 30.0 < 1.0:
		return false
	return true

static func _purchase(c: Dictionary, now: bool, buffer: float, preview: Dictionary = {}) -> Dictionary:
	var kind := String(c["kind"])
	var id := String(c["id"])
	var gain := float(c["gain"])
	# A goal's reward is in `gain` as a month's share: what the purchase itself earns a day is
	# the rest. Only that is ever called "a day".
	var reward := float(c.get("reward", 0.0))
	var daily := gain - reward / 30.0
	var name := id
	var panel := "build"
	var detail := ""
	var dish := ""
	match kind:
		"station":
			name = "%s %d" % [_t(Data.STATIONS[id]["name"]) if Data.STATIONS.has(id) else _t("station.seating"), Game.station_level(id) + 1]
			detail = id
		"stage":
			name = _t(Data.stage_def(Data.stage_tier_of(id))["name"])
			detail = "stage"
			var where := String(c.get("where", ""))
			if where != "" and where != Game.location and Data.LOCATIONS.has(where):
				# the plot would pay best somewhere else: say where, and send the player there
				return _insight("stage_at", "ok", _t("adv.stage_at") % [name, _t(Data.LOCATIONS[where]["name"]), _money(gain)], gain * 0.5, "place")
			# a stage with a terrace is priced and scored with a few tables: name them, so the
			# price and the "save up" days match the sum (the card alone costs less)
			if float(c["cost"]) > float(Game.next_stage_def().get("cost", c["cost"])) + 0.5:
				name = _t("adv.with_tables") % name
		"item":
			name = _t(Data.MENU_ITEMS[id]["name"])
			panel = "menu"
			dish = id
		"enhance":
			name = _t(Data.MENU_ITEMS[id]["enhance"][int(Game.menu[id]["level"])]["name"])
			panel = "menu"
			dish = id
		"move":
			# A trip that completes a goal carries the reward in its score (one day's event,
			# `trip`); the line names the reward and the place's own difference separately and
			# never calls a place better than here when the estimate does not.
			var trip := float(c.get("trip", 0.0))
			var more := gain - trip
			var place := _t(Data.LOCATIONS[id]["name"])
			var moved: Dictionary
			if trip > 0.0:
				var text := (_t("adv.move_goal_more") % [place, _money(trip), _money(more)]) if more >= 1.0 else (_t("adv.move_goal") % [place, _money(trip)])
				moved = _insight("move", "ok", text, maxf(more, 0.0), "place")
			else:
				moved = _insight("move", "ok", _t("adv.move") % [place, _money(more)], more, "place")
			moved["sort"] = gain
			return moved
		"promo":
			var p := preview if not preview.is_empty() else Game.promo_preview(id)
			var buyers := roundi(float(p["extra_buyers_per_day"]))
			var promo := _t(Data.MARKETING[id]["name"])
			var text := (_t("adv.promo_1") % [promo, _money(float(p["net"]))]) if buyers <= 1 else (_t("adv.promo") % [promo, buyers, _money(float(p["net"]))])
			return _insight("promo", "great", text, float(p["net"]) / maxf(1.0, float(p["days"])), "promote", id)
	if now and reward > 0.0:
		# A goal pays part of the price back: say so, instead of a payback no sum explains.
		# Checked before the quality and freshness wording, which would call the reward's share
		# daily earnings. A step that does not finish the goal is only called a step.
		var it: Dictionary
		if bool(c.get("goal_done", true)):
			it = _insight("buy", "great", (_t("adv.buy_goal") % [name, _money(reward), _money(daily)]) if daily >= 1.0 else (_t("adv.buy_goal_only") % [name, _money(reward)]),
				maxf(daily, 0.0), panel, detail, dish)
		else:
			it = _insight("buy", "great", (_t("adv.buy_step") % [name, _money(daily)]) if daily >= 1.0 else (_t("adv.buy_step_only") % name),
				maxf(daily, 0.0), panel, detail, dish)
		it["sort"] = gain
		return it
	var why := category(c)
	if now and why == "quality":
		# what it does for the guests' faces, from the estimate (three extra estimates, for this one line)
		var change := {}
		match kind:
			"enhance": change = {"enhance": id}
			"item": change = {"unlock": id}
			"station": change = {"stations": {id: Game.station_level(id) + 1}}
		var happy := roundi(float(Game.quality_gain(change)["happy"])) if not change.is_empty() else 0
		# better food for a dish; a comfort station (shade, hospitality, majlis, washroom)
		# makes the guests happier, not the food tastier
		var key := "adv.buy_quality" if kind == "enhance" or kind == "item" else "adv.buy_comfort"
		if happy == 1:
			return _insight("buy", "great", _t(key + "_1") % [name, _money(gain)], gain, panel, detail, dish)
		if happy > 1:
			return _insight("buy", "great", _t(key + "_n") % [name, happy, _money(gain)], gain, panel, detail, dish)
		return _insight("buy", "great", _t(key) % [name, _money(gain)], gain, panel, detail, dish)
	if now and why == "freshness":
		return _insight("buy", "great", _t("adv.buy_fresh") % [name, _money(gain)], gain, panel, detail, dish)
	if now:
		var days := maxi(1, ceili(float(c["payback"])))
		return _insight("buy", "great", _t("adv.buy" if days > 1 else "adv.buy_1") % ([name, _money(gain), days] if days > 1 else [name, _money(gain)]), gain, panel, detail, dish)
	# The days are counted from the same sum the ranking judged affordable (a stage's includes
	# its tables, and its name says so). "AED n more to go" counted the cash kept back for stock
	# and rent and read as wrong sums ("I have 400, it costs 300"): name the price and the days
	# of trading instead. What it earns a day leaves out a goal's reward.
	var price := float(c["cost"])
	var worth := daily if reward > 0.0 else gain
	var short := maxf(1.0, price + buffer - Game.money)
	var earning := float(_ranked().get("earning", 0.0))
	if earning >= 1.0:
		var days := maxi(1, ceili(short / earning))
		return _insight("save", "ok", _t("adv.save_days" if days > 1 else "adv.save_day") % ([name, _money(price), days, _money(worth)] if days > 1 else [name, _money(price), _money(worth)]), gain * 0.5, panel, detail, dish)
	return _insight("save", "ok", _t("adv.save_later") % [name, _money(price), _money(worth)], gain * 0.5, panel, detail, dish)

## The station the guide points a new player at: the best-paying affordable level, or the
## one that held the day back.
static func best_station(fallback: String) -> String:
	var best := ""
	var score := 0.0
	for c in _ranked()["cands"]:
		if String(c["kind"]) == "station" and bool(c["affordable"]) and float(c["gain"]) > 0.0 and float(c["score"]) > score \
				and (Game.stage_def()["stations"] as Array).has(String(c["id"])):
			score = float(c["score"])
			best = String(c["id"])
	return best if best != "" else fallback

static func _forecast_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match Game.forecast:
		"hot":
			var drinks := false
			for id in Data.MENU_ITEMS:
				if Data.MENU_ITEMS[id]["kind"] == "drink" and Game.is_on_sale(id):
					drinks = true
			out.append(_insight("hot", "ok", _t("adv.hot" if drinks else "adv.hot_none"), 6.0, "supplies" if drinks else "menu"))
		"sandstorm":
			out.append(_insight("sandstorm", "bad", _t("adv.sandstorm"), 5.0, "supplies"))
		"breeze":
			out.append(_insight("breeze", "great", _t("adv.breeze"), 4.0, "supplies"))
	return out

static func _goal_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var goal := Game.current_goal()
	if goal.is_empty():
		return out
	var reward := float(goal.get("reward", {}).get("money", 0.0))
	if Game.goal_ready():
		out.append(_insight("goal_ready", "great", _t("adv.goal_ready") % _money(reward), reward, "goals"))
	elif Game.goal_progress() >= 0.7:
		# not ready yet: never "100% done"
		out.append(_insight("goal_near", "ok", _t("adv.goal_near") % [mini(99, floori(Game.goal_progress() * 100.0)), _money(reward)], reward * 0.1, "goals"))
	return out

## The opening crowd is temporary: say so before it fades.
static func _opening_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var left := int(Data.OPENING["days"]) - Game.day + 1
	if Game.opening_boost() > 1.05 and left <= 5 and left >= 1:
		out.append(_insight("opening", "ok", _t("adv.opening") % left, 3.0))
	return out

## The milestone lesson for today, if one is due: one a day, only after the first-day lessons
## are over (or paused), shown on the day it first came up.
static func _lesson_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if bool(Game.tutorial.get("active", false)):
		return out
	var seen: Dictionary = Game.tutorial.get("lessons", {})
	for id in LESSONS:
		if seen.has(id):
			if int(seen[id]) == Game.day:
				var shown := _lesson(id)
				if not shown.is_empty():
					out.append(shown)
				return out
			continue
	for id in LESSONS:
		if seen.has(id):
			continue
		var it := _lesson(id)
		if not it.is_empty():
			out.append(it)
			return out
	return out

## One lesson when its moment has come ({} otherwise).
static func _lesson(id: String) -> Dictionary:
	var tier := Game.stage_tier()
	var it := {}
	match id:
		"fame":
			if Game.fame_level() >= 1:
				it = _insight("lesson", "great", _t("adv.lesson.fame") % Game.fame_name(Game.fame_level()))
		"grow":
			var nxt := Game.next_stage_def()
			if tier == 0 and not nxt.is_empty() and Game.stage_lock_reason() == "" and Game.money >= float(nxt["cost"]) + float(_ranked()["buffer"]):
				it = _insight("lesson", "great", _t("adv.lesson.grow") % [_t(nxt["name"]), _money(float(nxt["cost"]))], 0.0, "build", "stage")
		"places":
			if tier >= 1:
				for loc in Data.LOCATIONS:
					if float(Data.LOCATIONS[loc]["rent"]) > 0.0 and loc != Game.location and Game.location_unlocked(loc) and Game.location_stage_ok(loc):
						it = _insight("lesson", "ok", _t("adv.lesson.places") % _t(Data.LOCATIONS[loc]["name"]), 0.0, "place")
						break
		"wages":
			if Game.daily_wages() > 0.0:
				it = _insight("lesson", "ok", _t("adv.lesson.wages") % _money(Game.daily_wages()), 0.0, "supplies")
		"fixed":
			var nxt := Game.next_stage_def()
			if not nxt.is_empty() and String(nxt["scope"]) == "plot" and tier < Game.FIXED_FROM_TIER:
				it = _insight("lesson", "ok", _t("adv.lesson.fixed") % [_t(nxt["name"]), _money(float(nxt["cost"]))], 0.0, "build", "stage")
		"tables":
			if Game.is_fixed() and (Game.stage_def()["stations"] as Array).has("seating"):
				it = _insight("lesson", "great", _t("adv.lesson.tables"), 0.0, "build", "seating")
		"restaurant":
			if tier >= Game.FIXED_FROM_TIER + 1 and Game.is_fixed():
				it = _insight("lesson", "great", _t("adv.lesson.restaurant"), 0.0, "build", "staffroom")
	if not it.is_empty():
		it["lesson"] = id
		it["text"] = _t(Data.MENTOR) + ": " + String(it["text"])
	return it

## The till is below zero: nobody lends any more, so this leads everything else.
static func _debt_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if Game.money < 0.0 and Game.over == "":
		out.append(_insight("debt", "bad", debt_text(), 0.0, "supplies"))
	return out

## "Bring the till back above zero in n days" in Maryam's words (also the morning's toast).
static func debt_text() -> String:
	# a goal reward waiting that would clear the debt: claiming it is the way out
	var reward := Game.ready_reward()
	if reward > 0.0 and Game.money + reward >= 0.0:
		return _t("debt.claim") % [_money(-Game.money), _money(reward)]
	var left := Game.debt_days_left()
	if left <= 0:
		return _t("debt.last") % _money(-Game.money)
	if left == 1:
		return _t("debt.warn_1") % _money(-Game.money)
	return _t("debt.warn") % [_money(-Game.money), left]

## Cash too short for the forecast's stock: say so first, before any purchase advice.
static func _short_cash_insights() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var plan := Game.daily_stock_plan()
	if bool(plan.get("partial", false)):
		out.append(_insight("short", "bad", _t("adv.short_cash"), 0.0, "supplies"))
	return out

## A day's trading result: its profit with any campaign it paid for added back, since a
## campaign's whole price falls on the day it was bought while its buyers come over many days.
static func _trading(row: Dictionary) -> float:
	return float(row.get("profit", 0.0)) + float(row.get("promo_cost", 0.0))
