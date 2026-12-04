# Card — a mechanic a Thing plays (J190), the native of C4RD5, the composite of
# the cards. A card is a Thing like any other: its JSON, an heir of the native
# `card`, and, when it does something, its `<id>.gd`, a script that extends Card
# and overrides the hooks below. It plugs into the Thing that holds it, named in
# that Thing's `inside` or lent by an effect, and the Thing that holds it, its
# `host`, is the one that plays it (D5Star 0.18).
#
#   { "id": "card.rally", "cost": 1, "dc": 10, "worth": 2 }
#
#   extends Card
#   func score(_target: Thing) -> float:
#       return float(attribute("worth")) * float(host.attribute("crowd", 0))
#   func resolve(_target: Thing) -> void:
#       var match: Match = universe() as Match
#       var out: D5.Outcome = match.against(int(host.attribute("charisma", 0)), int(attribute("dc")))
#       send("event.rallied", { "chief": host, "won": out != null and out.won() })
#
# Whoever chooses never knows a card: a screen lists the cards a Thing holds,
# `Card.of(thing)`, and a bot, or a people that chooses alone, plays the one
# worth the most, `Card.best(holders, budget)`, by the score each card gives
# itself. So a new card, a JSON and a script, enters a game with no change to
# its screens, its bots or its people.
#
# Whoever chooses with more than one number weighs a play by its `features`: what
# playing the card on a target is worth by each of its considerations, each on a
# channel its JSON names, `"channels": { "enemy_near": "rank", "can_pay": "mult" }`,
# `addend` when it says nothing: an addend is a preference, summed times its weight;
# a mult is a requirement, which multiplies and vetoes at 0; a rank is a precedence,
# the highest tier wins whatever the weights. `Card.choose` is the dual-utility
# selector of Kevin Dill, as the author ported it from his InvisibleHand: veto, top
# rank, relative floor, and a draw tempered by tau (see `choose`).
#
# A card costs a purse, `cost`, `{ currency: n }`, a bare number being `{ "": n }`; who
# pays it, and in what, is the game's: the caller of `play` pays, and `best` takes the
# budget it has, a purse, and the price of a play from the one who pays (see `Purse`). A card that an
# effect blocks, as a law forbids it, is never played, and the ranking still
# shows it, marked, for a game in which wanting a forbidden card has a price.
#
# C4RD5 is generic: it builds on D5Star 0.18 alone and knows no game, no rule and
# no currency. A game carries it by registering the native in its `d5star.json`:
# `"natives": { "card": "res://engine/c4rd5/card.gd" }`.
#
# The script of a card overrides the hooks, which `HOOKS` names, and only them:
# the boot names a public method that is none of them, a typo such as `scroe`,
# and a tool it overrides, such as `cost` (D5Star's HookValidator). A helper of
# a card's script starts with `_`.
extends Mechanic
class_name Card

## The hooks of a card, which the script of a card overrides.
const HOOKS: Array[String] = ["can", "resolve", "score", "targets", "features", "current", "is_current", "summary"]

## The channels of a feature.
const ADDEND: String = "addend"
const MULT: String = "mult"
const RANK: String = "rank"

## Below this a play's tier counts as the top one (the author's epsilon).
const RANK_EPSILON: float = 0.0001
## A tau at or below this is argmax.
const TAU_ARGMAX: float = 0.001

## One way to play a card: the card, the Thing it is played on (null for a card
## played on nothing), what that is worth, and whether an effect blocks it. After
## `Card.choose` it also says how the choice saw it: its features, the weight and
## the rank they gave, and why it was dropped ("" when it was not): `blocked` (an
## effect), `veto` (a weight of 0 or less), `rank` (a lower tier), `floor` (too
## weak next to the best), or `cost` (the caller's budget does not pay it).
class Play extends RefCounted:
	var card: Card = null
	var target: Thing = null
	var score: float = 0.0
	var blocked: bool = false
	var features: Dictionary = {}
	var weight: float = 0.0
	var rank: float = 0.0
	var dropped: String = ""

	## Plays the card on its target, when it still may (`Card.play`).
	func play() -> bool:
		return card != null and card.play(target)

# --- Hooks of a card: override these ---

## Whether it may be played on `target` now, by its own rule; `target` is null
## for a card played on nothing. Yes, when it says nothing.
func can(_target: Thing) -> bool:
	return true

## What it does, played on `target`. Nothing, when it says nothing.
func resolve(_target: Thing) -> void:
	pass

## What playing it on `target` is worth now to the Thing that holds it: the bots
## and the people play the card worth the most. Its field `score` when it says
## nothing, with the effects over it, and 0 when it has none.
func score(_target: Thing) -> float:
	return float(attribute("score", 0.0))

## The Things it may be played on now, for whoever chooses. When it says
## nothing, one play on nothing: `[null]`.
func targets() -> Array[Thing]:
	var none: Array[Thing] = [null]
	return none

## What it is set on now, for a card that sets something and keeps it, such as
## where a building sends its soldiers: a screen shows it lit among its plays.
## Nothing, when it says nothing.
func current() -> Thing:
	return null

## Whether `target` is what it is set on now. A card that keeps one setting for each group of its
## targets, as a kit keeps a level for each slot, says it for each; by default, its `current()`.
func is_current(target: Thing) -> bool:
	return target != null and target == current()

## What a screen shows over its plays, to read the setting as a whole: `{ text, ... }`, `text` the
## id of a text Thing and the rest the marks that fill it. Empty, when it says nothing.
func summary() -> Dictionary:
	return {}

## What playing it on `target` is worth by each of its considerations, from the
## state of the game: `{ name: number }`. Its `score` when it says nothing, so a
## card that knows no features is weighed by what it is worth.
func features(target: Thing) -> Dictionary:
	return { "score": score(target) }

# --- Tools ---

## The channel a feature is on, from the field `channels` of the card: `addend`
## when it says nothing.
func channel_of(feature: String) -> String:
	var channels: Variant = attribute("channels", {})
	if channels is Dictionary:
		var one: String = String((channels as Dictionary).get(feature, ADDEND))
		return one if one == MULT or one == RANK else ADDEND
	return ADDEND

## What it costs to play, a purse (`Purse`): its field `cost`, with the effects over it, and
## never below 0. A number is `{ "": n }`, n of the currency the payer picks, and a map
## names its currencies, `{ "order": 1, "pistis": 2 }`.
func cost() -> Dictionary:
	return Purse.from(attribute("cost", 0))

## Whether it may be played on `target` now: a Thing holds it, no effect blocks
## it, and its rule lets it.
func playable(target: Thing = null) -> bool:
	return host != null and not is_blocked() and can(target)

## Plays it on `target`: when it may be played there, it resolves, and true;
## else nothing happens, and false. The caller pays its cost.
func play(target: Thing = null) -> bool:
	if not playable(target):
		return false
	resolve(target)
	return true

## The cards a Thing holds, in the order they came, those an effect lends it
## among them.
static func of(holder: Thing) -> Array[Card]:
	var out: Array[Card] = []
	if holder == null:
		return out
	for mechanic: Mechanic in holder.mechanics:
		if mechanic is Card:
			out.append(mechanic as Card)
	return out

## Every way the holders may play their cards now: each card on each of its
## targets that its rule lets it, the most worth first, and, of the same worth,
## in the order of the holders, of their cards and of the targets, so the same
## game ranks the same. A card an effect blocks stays in the ranking, marked.
static func ranked(holders: Array) -> Array[Play]:
	var found: Array = []
	for holder: Variant in holders:
		if not holder is Thing:
			continue
		for card: Card in of(holder as Thing):
			var blocked: bool = card.is_blocked()
			for target: Thing in card.targets():
				if not card.can(target):
					continue
				var one := Play.new()
				one.card = card
				one.target = target
				one.score = card.score(target)
				one.blocked = blocked
				found.append([one, found.size()])
	found.sort_custom(func(a: Array, b: Array) -> bool:
		var first: float = (a[0] as Play).score
		var second: float = (b[0] as Play).score
		return first > second or (first == second and int(a[1]) < int(b[1])))
	var out: Array[Play] = []
	for pair: Array in found:
		out.append(pair[0] as Play)
	return out

## The play worth the most that `budget` pays: the first of the ranking that no
## effect blocks and whose price the budget, a purse, covers; null when there is none.
## The price of a play is what whoever pays says it is, `price`, a callable that takes
## the `Play` and returns a purse; by default the card's own `cost()`. A budget of null
## has no limit.
static func best(holders: Array, budget: Variant = null, price: Callable = Callable()) -> Play:
	for one: Play in ranked(holders):
		if one.blocked:
			continue
		if budget == null:
			return one
		var ask: Dictionary = (price.call(one) as Dictionary) if price.is_valid() else one.card.cost()
		if Purse.covers(budget as Dictionary, ask):
			return one
	return null

## The weight of a feature of a card: `weights["<card name>.<feature>"]`, else
## `weights["<feature>"]`, else 1; so a card of a mod is weighed with no gene for it.
static func weight_of(card_name: String, feature: String, weights: Dictionary) -> float:
	var key: String = card_name + "." + feature
	if weights.has(key):
		return float(weights[key])
	if weights.has(feature):
		return float(weights[feature])
	return 1.0

## Weighs one play by its features, as the dual-utility selector does: the weight
## is the sum of the addends, each times its weight, times the product of the
## mults, and the rank is the highest tier any feature claims. Sets them, and the
## features, on the play.
static func weigh(one: Play, weights: Dictionary) -> void:
	var sum: float = 0.0
	var product: float = 1.0
	var rank: float = 0.0
	one.features = one.card.features(one.target)
	var name: String = one.card.thing_id
	for feature: Variant in one.features:
		var value: float = float(one.features[feature])
		match one.card.channel_of(String(feature)):
			MULT:
				product *= value
			RANK:
				rank = maxf(rank, value)
			_:
				sum += value * weight_of(name, String(feature), weights)
		if product == 0.0:
			break
	one.weight = sum * product
	one.rank = rank

## The dual-utility selector (Kevin Dill's reasoner, as the author ported it from
## his InvisibleHand, `UtilitySelector.cs`): one play out of `plays`, or null when
## none is selectable. Four steps, in this order, which is the whole safety of it:
## 1. drop what an effect blocks and every play of weight 0 or less: the veto;
## 2. keep the top rank: a precedence beats every weight;
## 3. drop the weaker than `params.min` (an absolute floor, 0 when it says none: a
##    chooser that may rather play nothing) and than `params.floor` times the best weight;
## 4. draw among the rest with P proportional to (weight / best)^(1 / tau), on
##    `rng`, the chooser's own: tau 0 (`params.tau`) is argmax, ties to the earlier
##    play, and no number is drawn when one play is left.
## Each play records on itself its features, weight, rank and why it fell.
static func choose(plays: Array[Play], weights: Dictionary, params: Dictionary, rng: RandomNumberGenerator) -> Play:
	var kept: Array[Play] = []
	for one: Play in plays:
		one.dropped = ""
		if one.card == null:
			continue
		weigh(one, weights)
		if one.blocked:
			one.dropped = "blocked"
		elif one.weight <= 0.0:
			one.dropped = "veto"
		else:
			kept.append(one)
	if kept.is_empty():
		return null
	var top: float = -INF
	for one: Play in kept:
		top = maxf(top, one.rank)
	var tier: Array[Play] = []
	for one: Play in kept:
		if one.rank >= top - RANK_EPSILON:
			tier.append(one)
		else:
			one.dropped = "rank"
	var best: float = 0.0
	for one: Play in tier:
		best = maxf(best, one.weight)
	var floor_share: float = float(params.get("floor", 0.0))
	var least: float = float(params.get("min", 0.0))
	var left: Array[Play] = []
	for one: Play in tier:
		if one.weight >= least and (floor_share <= 0.0 or one.weight >= best * floor_share):
			left.append(one)
		else:
			one.dropped = "floor"
	if left.is_empty():
		return null
	if left.size() == 1:
		return left[0]
	var tau: float = float(params.get("tau", 1.0))
	if tau <= TAU_ARGMAX:
		var pick: Play = left[0]
		for one: Play in left:
			if one.weight > pick.weight:
				pick = one
		return pick
	var exponent: float = 1.0 / tau
	var shares: Array[float] = []
	var total: float = 0.0
	for one: Play in left:
		var share: float = pow(one.weight / best, exponent)
		shares.append(share)
		total += share
	if total <= 0.0:
		return left[0]
	var roll: float = rng.randf() * total
	for i: int in left.size():
		roll -= shares[i]
		if roll <= 0.0:
			return left[i]
	return left[left.size() - 1]
