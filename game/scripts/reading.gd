class_name Reading
## How many seconds the card screens stay up, worked out from how many words there are to read.
## Meant for someone who has never seen the cards. Everyone else can press Ready.

const WORD := 0.3        ## Seconds a word. About 200 words a minute.


static func words(card: int) -> int:
	var c: Dictionary = Cards.LIST[card]
	var n := _count(c.name) + _count(c.text)
	if c.kind != "rule":
		for l in StatSheet.card(card):
			n += _count(l[1]) + 1
	return n


## For choosing one card out of a hand: reading all of them, then thinking about it.
static func hand(offer: Array) -> float:
	var n := 0
	for c in offer:
		n += words(c)
	return clampf(20.0 + n * WORD, 30.0, 45.0)


## The words of a card for somebody who won't get it: what it is called and what it does. Its numbers are on it too, and on Tab for the
## rest of the match.
static func glance(card: int) -> int:
	return _count(Cards.LIST[card].name) + _count(Cards.LIST[card].text)


## For looking at what the others picked, and at the fusions they made. Everyone has read their own already, so the shortest card is free.
## Four slow readers would spend a sixth of a match here, so it is never more than TABLE_MOST: whoever wants to read it all asks for
## more time, see slowly(), or holds Tab in the next rounds.
const TABLE_MOST := 9.0

static func table(picked: Array, fused: Array = []) -> float:
	var time := 1.0 + _others(picked, glance) * WORD
	for f in fused:
		time += news(f)
	return clampf(time, 5.0, TABLE_MOST)


## The same for somebody who asked for more time, to read all there is.
static func slowly(picked: Array) -> float:
	return clampf(12.0 + _others(picked, words) * WORD, 20.0, 45.0)


static func _others(picked: Array, count: Callable) -> int:
	var all := []
	for c in picked:
		if not all.has(c):  # teammates can agree on a rule
			all.append(c)
	var n := 0
	var least := 999
	for c in all:
		var one: int = count.call(c)
		n += one
		least = mini(least, one)
	return n - (least if all.size() > 1 else 0)


## For one fusion announcement, which starts with about a second of cards flying in.
static func fusion(f: int) -> float:
	return clampf(2.0 + (_count(Cards.FUSIONS[f].name) + _count(Cards.FUSIONS[f].text)) * WORD, 3.5, 8.0)


## The same for a tank that turned into a class, by its card.
static func class_shown(card: int) -> float:
	return clampf(2.0 + (_count(Cards.LIST[card].name) + _count(Cards.LIST[card].text)) * WORD, 3.5, 6.0)


## Somebody else's fusion or class is on their card on the table, in as many words.
static func news(f: int) -> float:
	return (_count(Cards.FUSIONS[f].name) + _count(Cards.FUSIONS[f].text)) * WORD


static func _count(text: String) -> int:
	return text.split(" ", false).size()
