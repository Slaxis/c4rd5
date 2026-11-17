# Card — a mechanic a Thing plays (J190), the native of C4RD5, the composite of
# the cards. A card is a Thing like any other: its JSON, an heir of the native
# `card`, and, when it does something, its `<id>.gd`, a script that extends Card
# and overrides the hooks below. It plugs into the Thing that holds it, named in
# that Thing's `mechanics` or lent by an effect, and the Thing that holds it is
# the one that plays it, `big_thing`.
#
#   { "id": "card.rally", "cost": 1, "dc": 10, "worth": 2 }
#
#   extends Card
#   func score(_target: Thing) -> float:
#       return float(attribute("worth")) * float(big_thing.attribute("crowd", 0))
#   func resolve(_target: Thing) -> void:
#       var out: D5.Outcome = against(int(big_thing.attribute("charisma", 0)), int(attribute("dc")))
#       manifest("event.rallied", { "chief": big_thing, "won": out != null and out.won() })
#
# Whoever chooses never knows a card: a screen lists the cards a Thing holds,
# `Card.of(thing)`, and a bot, or a people that chooses alone, plays the one
# worth the most, `Card.best(holders, budget)`, by the score each card gives
# itself. So a new card, a JSON and a script, enters a game with no change to
# its screens, its bots or its people.
#
# A card costs a number, `cost`; who pays it, and in what, is the game's: the
# caller of `play` pays, and `best` takes the budget it has. A card that an
# effect blocks, as a law forbids it, is never played, and the ranking still
# shows it, marked, for a game in which wanting a forbidden card has a price.
#
# C4RD5 is generic: it builds on D5Star alone and knows no game, no rule and no
# currency. A game carries it by registering the native in its `d5star.json`:
# `"natives": { "card": "res://engine/c4rd5/card.gd" }`.
#
# The script of a card overrides the hooks, which `HOOKS` names, and only them:
# the boot names a public method that is none of them, a typo such as `scroe`,
# and a tool it overrides, such as `cost` (D5Star's HookValidator). A helper of
# a card's script starts with `_`.
extends Mechanic
class_name Card

## The hooks of a card, which the script of a card overrides.
const HOOKS: Array[String] = ["can", "resolve", "score", "targets"]

## One way to play a card: the card, the Thing it is played on (null for a card
## played on nothing), what that is worth, and whether an effect blocks it.
class Play extends RefCounted:
	var card: Card = null
	var target: Thing = null
	var score: float = 0.0
	var blocked: bool = false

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

# --- Tools ---

## What it costs to play: its field `cost`, with the effects over it, and
## never below 0.
func cost() -> int:
	return maxi(0, int(attribute("cost", 0)))

## Whether it may be played on `target` now: a Thing holds it, no effect blocks
## it, and its rule lets it.
func playable(target: Thing = null) -> bool:
	return big_thing != null and not is_blocked() and can(target)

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
## effect blocks and whose cost fits; null when there is none. A budget below 0
## has no limit.
static func best(holders: Array, budget: int = -1) -> Play:
	for one: Play in ranked(holders):
		if not one.blocked and (budget < 0 or one.card.cost() <= budget):
			return one
	return null
