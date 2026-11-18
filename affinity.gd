# Affinity — the learned addend of each choice, the ILikeIt engine of the author's
# InvisibleHand (`Core/Affinity.cs`), ported whole. An Affinity is a weight over the
# CHOICES of one domain, learned online from outcome by ELO-style surprise, with loss
# aversion and a colony-share term. A weight is a readable number, and the only
# thing a learner may touch is an addend (`Card.choose`): requirements and
# precedences never learn.
#
#   var tactics := Affinity.new("tactics", { "k": 0.15, "loss_aversion": 1.5 })
#   tactics.reward("", "seize", 0.4)         # it did better than expected
#   tactics.weight("", "seize")              # 0.06
#
# An OWNER is whoever learns, a String (the C# keys it by pawn): an unlearned
# (owner, choice) is seeded from the colony's baseline plus a deterministic roll of
# `seed_spread`, stable across runs, and a reward moves the owner's weight by the
# whole step and the colony's by `colony_share` of it. The owner "" is the colony
# itself: it learns the whole step, which is how a domain with one learner uses it.
#
# Curiosity is optimistic initialization: a choice nobody tried is weighed above
# what is believed, by `curiosity_bonus`, melting linearly over `curiosity_tries`
# outcomes. `decay` pulls every weight back toward its default (a rival forgets
# between matches). Generic: it knows no game, no choice and no domain.
class_name Affinity
extends RefCounted

## What it says of itself in a record: the fields that tune it.
const FIELDS: Array[String] = ["domain", "default_weight", "min_weight", "max_weight", "k", "loss_aversion",
	"colony_share", "seed_spread", "curiosity_tries", "curiosity_bonus"]

var domain: String = ""
var default_weight: float = 1.0
var min_weight: float = 0.0
var max_weight: float = 2.0
## The learning rate, `k`.
var k: float = 0.15
var loss_aversion: float = 1.5
var colony_share: float = 0.25
var seed_spread: float = 0.05
var curiosity_tries: int = 0
var curiosity_bonus: float = 0.0

var _colony: Dictionary = {}    # choice -> baseline
var _owners: Dictionary = {}    # owner -> { choice -> weight }
var _tries: Dictionary = {}     # owner -> { choice -> how many outcomes it has lived }

## `fields` names any of FIELDS (by the names of the vars) to set; the rest keep
## their defaults.
func _init(of_domain: String = "", fields: Dictionary = {}) -> void:
	domain = of_domain
	configure(fields)

## Sets the fields it is told, by the names of FIELDS.
func configure(fields: Dictionary) -> void:
	for name: String in FIELDS:
		if fields.has(name):
			set(name, fields[name])

## The colony's weight of a choice: its baseline, the default when it has none.
func colony_weight(choice: String) -> float:
	return float(_colony.get(choice, default_weight))

## The weight of a choice for an owner. An unlearned one is seeded from the colony's
## plus a deterministic roll, and stored, so learning diverges from it; `peek` reads
## without storing. The owner "" is the colony.
func weight(owner: String, choice: String) -> float:
	if owner == "":
		return colony_weight(choice)
	var own: Dictionary = _owners.get(owner, {})
	if own.has(choice):
		return float(own[choice])
	var seeded: float = _seed(owner, choice)
	own[choice] = seeded
	_owners[owner] = own
	return seeded

## The same read with no storing.
func peek(owner: String, choice: String) -> float:
	if owner == "":
		return colony_weight(choice)
	var own: Dictionary = _owners.get(owner, {})
	return float(own[choice]) if own.has(choice) else _seed(owner, choice)

## The choices an owner has learned a weight for, with the weights: a copy.
func learned(owner: String) -> Dictionary:
	if owner == "":
		return _colony.duplicate()
	return (_owners.get(owner, {}) as Dictionary).duplicate()

## Sets the weight of a choice for an owner, clamped: how a record comes back in.
func put(owner: String, choice: String, value: float) -> void:
	if owner == "":
		_colony[choice] = _clamp(value)
		return
	var own: Dictionary = _owners.get(owner, {})
	own[choice] = _clamp(value)
	_owners[owner] = own

## Sets how many outcomes an owner has lived from a choice, as a record gives it.
func put_tries(owner: String, choice: String, count: int) -> void:
	var lived: Dictionary = _tries.get(owner, {})
	lived[choice] = maxi(0, count)
	_tries[owner] = lived

## The ELO update: the choice's weight moves by `k` times the surprise (positive when
## it did better than expected), times `loss_aversion` when the surprise is
## negative, and stays in [min_weight, max_weight]. The colony learns a share of it.
func reward(owner: String, choice: String, surprise: float) -> void:
	if choice == "":
		return
	var step: float = k * (loss_aversion if surprise < 0.0 else 1.0) * surprise
	if owner == "":
		_colony[choice] = _clamp(colony_weight(choice) + step)
	else:
		_colony[choice] = _clamp(colony_weight(choice) + step * colony_share)
		var own: Dictionary = _owners.get(owner, {})
		own[choice] = _clamp(weight(owner, choice) + step)
		_owners[owner] = own
	var lived: Dictionary = _tries.get(owner, {})
	lived[choice] = int(lived.get(choice, 0)) + 1
	_tries[owner] = lived

## How many outcomes an owner has seen from a choice: experience, not preference.
func tries(owner: String, choice: String) -> int:
	return int((_tries.get(owner, {}) as Dictionary).get(choice, 0))

## A multiplier above 1 for a choice never tried, melting to 1 after
## `curiosity_tries` outcomes; 1 when curiosity is off.
func curiosity(owner: String, choice: String) -> float:
	var n: int = tries(owner, choice)
	if curiosity_tries <= 0 or n >= curiosity_tries:
		return 1.0
	return 1.0 + curiosity_bonus * (1.0 - float(n) / float(curiosity_tries))

## The choice of the candidates maximising value times weight times curiosity: each
## candidate is `{ "choice": String, "value": float }`; ties keep the first; "" when
## there are none.
func best(owner: String, candidates: Array) -> String:
	var pick: String = ""
	var top: float = -INF
	for one: Variant in candidates:
		var choice: String = String((one as Dictionary).get("choice", ""))
		var score: float = float((one as Dictionary).get("value", 0.0)) * weight(owner, choice) * curiosity(owner, choice)
		if score > top:
			top = score
			pick = choice
	return pick

## Pulls every weight toward its default by `rate` (0 keeps, 1 forgets).
func decay(rate: float) -> void:
	var keep: float = 1.0 - clampf(rate, 0.0, 1.0)
	for choice: String in _colony.keys():
		_colony[choice] = default_weight + (float(_colony[choice]) - default_weight) * keep
	for owner: String in _owners:
		var own: Dictionary = _owners[owner]
		for choice: String in own.keys():
			own[choice] = default_weight + (float(own[choice]) - default_weight) * keep

## Its fields and everything it learned, as a record: plain numbers and strings.
func to_dict() -> Dictionary:
	var out: Dictionary = {}
	for name: String in FIELDS:
		out[name] = get(name)
	out["colony"] = _colony.duplicate()
	out["owners"] = _owners.duplicate(true)
	out["tries"] = _tries.duplicate(true)
	return out

## An Affinity from a record of `to_dict`; a missing field keeps its default.
static func from_dict(record: Dictionary) -> Affinity:
	var made := Affinity.new(String(record.get("domain", "")), record)
	made._colony = (record.get("colony", {}) as Dictionary).duplicate()
	made._owners = (record.get("owners", {}) as Dictionary).duplicate(true)
	made._tries = (record.get("tries", {}) as Dictionary).duplicate(true)
	return made

func _clamp(value: float) -> float:
	return clampf(value, min_weight, max_weight)

# The deterministic seed of an unlearned (owner, choice): the colony's weight plus a
# roll in [-seed_spread, seed_spread] of a generator seeded by the pair, never by
# the global one.
func _seed(owner: String, choice: String) -> float:
	if seed_spread <= 0.0:
		return _clamp(colony_weight(choice))
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%s|%s|%s" % [domain, owner, choice])
	return _clamp(colony_weight(choice) + dice.randf_range(-seed_spread, seed_spread))
