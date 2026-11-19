# Purse — what a card costs and what a tribe holds to pay it (J229): a map from a
# currency to a whole number, `{ "order": 3 }`. C4RD5 knows no currency: a key is
# whatever name the game gives its coin, and the empty key, `""`, is a coin of no
# name, "n of whichever the payer picks", which is what a plain number in a card's
# JSON means, `"cost": 2` being `{ "": 2 }`.
#
# The key `""` in a price is paid by any currency left over after the named ones; in
# a purse it is a wild coin, which pays any currency. A game that names the one
# currency a number of `cost` is in turns the `""` into it with `named()`.
#
# Everything here is static, takes purses and returns new ones: it never changes
# what it is given.
class_name Purse
extends RefCounted

## The wild coin: a number with no currency.
const ANY: String = ""

## A purse of one currency.
static func of(currency: String, amount: int) -> Dictionary:
	return { currency: amount }

## What a value says as a purse: a number is `{ "": n }`, a map keeps its currencies,
## each made a whole number and never below 0, and anything else is empty.
static func from(value: Variant) -> Dictionary:
	if value is Dictionary:
		var out: Dictionary = {}
		for key: Variant in value:
			out[String(key)] = maxi(0, int(value[key]))
		return out
	if value is int or value is float:
		return { ANY: maxi(0, int(value)) }
	return {}

## The same purse with the wild coin turned into `currency`: what a game charges once it
## knows the currency a bare number is in.
static func named(purse: Dictionary, currency: String) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in purse:
		var into: String = currency if String(key) == ANY else String(key)
		out[into] = int(out.get(into, 0)) + int(purse[key])
	return out

## The sum of two purses, currency by currency.
static func add(purse: Dictionary, more: Dictionary) -> Dictionary:
	var out: Dictionary = purse.duplicate()
	for key: Variant in more:
		out[key] = int(out.get(key, 0)) + int(more[key])
	return out

## Everything in the purse, as one number: the points of a game that keeps one currency.
static func total(purse: Dictionary) -> int:
	var sum: int = 0
	for key: Variant in purse:
		sum += int(purse[key])
	return sum

## Whether the purse pays the price: each named currency of the price is paid by its own
## coins, what is short by the wild ones, and the wild coin of the price by whatever is left.
static func covers(purse: Dictionary, price: Dictionary) -> bool:
	var wild: int = int(purse.get(ANY, 0))
	var spare: int = 0
	for key: Variant in price:
		if String(key) == ANY:
			continue
		var have: int = int(purse.get(key, 0))
		var ask: int = int(price[key])
		if ask > have:
			wild -= ask - have
		else:
			spare += have - ask
	for key: Variant in purse:
		if String(key) != ANY and not price.has(key):
			spare += int(purse[key])
	return wild >= 0 and int(price.get(ANY, 0)) <= wild + spare

## What is left of the purse after it pays the price (the caller checked `covers`): each
## currency pays with its own coins, then the wild ones; the wild coin of the price takes
## the wild ones first, then the named currencies in the order of their names.
static func take(purse: Dictionary, price: Dictionary) -> Dictionary:
	var out: Dictionary = purse.duplicate()
	var rest: int = 0
	for key: Variant in price:
		if String(key) == ANY:
			continue
		var ask: int = int(price[key])
		var have: int = int(out.get(key, 0))
		var own: int = mini(ask, have)
		out[key] = have - own
		_pay_wild(out, ask - own)
	rest = int(price.get(ANY, 0))
	rest = _pay_wild(out, rest)
	var names: Array = out.keys()
	names.sort()
	for key: Variant in names:
		if rest <= 0:
			break
		var pay: int = mini(rest, int(out[key]))
		out[key] = int(out[key]) - pay
		rest -= pay
	return out

# Takes `amount` from the wild coins of the purse; what the wild coins could not pay.
static func _pay_wild(purse: Dictionary, amount: int) -> int:
	if amount <= 0:
		return 0
	var pay: int = mini(amount, int(purse.get(ANY, 0)))
	if pay > 0:
		purse[ANY] = int(purse[ANY]) - pay
	return amount - pay
