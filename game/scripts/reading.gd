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


## For looking at what the others picked. Everyone has read their own already, so the shortest card is free.
static func table(picked: Array) -> float:
	var all := []
	for c in picked:
		if not all.has(c):  # teammates can agree on a rule
			all.append(c)
	var n := 0
	var least := 999
	for c in all:
		n += words(c)
		least = mini(least, words(c))
	return clampf(2.0 + (n - (least if all.size() > 1 else 0)) * WORD, 5.0, 24.0)


## For one fusion announcement, which starts with about a second of cards flying in.
static func fusion(f: int) -> float:
	return clampf(2.0 + (_count(Cards.FUSIONS[f].name) + _count(Cards.FUSIONS[f].text)) * WORD, 3.5, 8.0)


## The same for a tank that turned into a class, by its card.
static func class_shown(card: int) -> float:
	return clampf(2.0 + (_count(Cards.LIST[card].name) + _count(Cards.LIST[card].text)) * WORD, 3.5, 6.0)


## Someone else's class only gets a glimpse: its card is on the table right after, with everything it does.
const CLASS_NEWS := 1.8


static func _count(text: String) -> int:
	return text.split(" ", false).size()
