class_name SimState
extends RefCounted
## What a match is made of: tanks, bolts, everything on the floor, and the small helpers every other sim_*.gd uses.
## The rules are spread over these files, each building on the one before:
##   sim_state   tanks, bolts, moving, who is who
##   sim_harm    damage, explosions, what happens when someone is hit
##   sim_bolts   casting, and how bolts fly, bounce and strike
##   sim_class   what the tank classes do: Bulldozer and Magic Show
##   sim_castle  Rolling Castle
##   sim_grave   Hearse
##   sim_shed    Garden Shed
##   sim_floor   Ice Cream Truck
##   sim_beat    Tour Van
##   sim_rail    Little Train
##   sim_sub     Submarine
##   sim_clock   Grandfather Clock
##   sim_things  potions, puddles, twins, sandwiches, the hot potion, lava and other hazards
##   sim_party   what tanks do to each other: stolen upgrades, debts, shared pain, picnics and ropes
##   sim_old_bots  the first, simple bots, kept for balance tests
##   sim_bots    how bots think, and how good they are
##   sim_drive   driving, hopping, ramming, falling
##   sim_hat     the golden hat: who wears it, and coming back after a fizzle
##   sim_team    teammates: rescuing a fizzled one, and the cards that link two tanks
##   sim_hunt    boss fights: attacks that take two to beat, and a job for each class
##   sim_ball    Cauldron Ball: the balls, whose cauldron they spill
##   sim_boss    the attacks that bosses do by themselves
##   sim_gallery what the fizzled throw at everyone else
##   sim         players joining and leaving, rounds, card picks, snapshots. The rest of the game only uses this one.
## A file may only call functions from itself and the files above it in this list.

enum Ph { LOBBY, COUNT, FIGHT, OVER, DRAFT, WIN }
enum Ev { CAST, HIT, TICK, FIZZ, BOOM, WARD, REFLECT, HEAL, DIE, SPARE, WALL, GO, PICK, SWAP, WIN, OVER, FUSE, TAUNT, HOP, LAND,
	STICK, LEAP, EAT, OWL, SNACK, POTATO, POP, SHOCK, FALL, BUMP, TUBE,
	MUDDLE, FUMBLE, PUFF, SIGN, KICK, CLANG, GNOME, BUBBLE, VANISH, LAP, QUAKE, STAR, LOAN, HAT, BACK,
	TRAIN, SPRING, FIND, BOSS,
	RUBBLE, BOULDER, SQUASH, DOUBLE, SWITCH,
	GUARD, CATCH, HURL, HOME, SPILL,
	GHOST, RISE, FADE, HAUNT, PLANT, WILT, CHOMP,
	AXEL, STUCK,
	BEAT, SQUEAK, FEEDBACK, CHORD, BASS,
	CALL,
	THROW, BONK,
	SOUL, SEND, BITE, BOING, CLING, FLING,
	FAME, OWE, PAY, STEAL, DEAL, PAIN, HUG, PICNIC,
	RESCUE, OOP, ZAP, FIVE,
	HUNT,
	BOWL, THUMP, SPLASH,
	BELL,
	WHY, KEG, GUN,  ## WHY comes just before DIE: who, why, and which fusion plus 1. See why.gd
	CRACK, BOUNTY,
	TIP, SHARK,
	GOAL,  ## What SimGoal.Goal says, and how many points that makes.
	NIBBLE, SQUISH,  ## A mouse ate cheese: who, how many in this match, and SimMice.bites. One was squashed: whose, and by which slot, 7 for anything else.
	COUPLE, DERAIL, RUNAWAY,  ## A Little Train's wagon: whose, and how many it has now.
	DIVE, SURFACE, TORPEDO, GRAB,  ## A Submarine. SURFACE says how far the water goes, GRAB whom its tentacles have.
	REWIND, CUCKOO }  ## A Grandfather Clock leaves, or with 1 arrives.

const VITAL: Array[Ev] = [Ev.DIE, Ev.SPARE, Ev.FUSE, Ev.GO, Ev.OVER, Ev.WIN, Ev.PICK, Ev.SWAP, Ev.POTATO, Ev.TAUNT, Ev.WALL, Ev.QUAKE, Ev.LOAN, Ev.HAT, Ev.BOSS, Ev.GHOST, Ev.RISE, Ev.CALL, Ev.STEAL, Ev.DEAL, Ev.RESCUE, Ev.BACK, Ev.HUNT, Ev.SPLASH, Ev.WHY, Ev.KEG, Ev.GUN, Ev.BELL, Ev.CRACK, Ev.BOUNTY, Ev.GOAL]
const W := 1280.0
const H := 720.0
const MAX_PLAYERS := 4
const CLASSIC := -1          ## A `skill` for tests: the first, simple bots.
const MAX_BOLTS := 400      ## In the air at once. Guests get them in two packets if need be, see Codec.pack_parts().
const CLASH := 1.5           ## How much stronger a bolt must be to fly on after hitting an enemy one.
const GUST_EVERY := 2.4     ## Windy Day: seconds from one gust to the next, and how long one blows.
const GUST := 0.8
const GUST_PUSH := 170.0    ## How fast it carries tanks along, in units a second.
const TIDE := 215.0         ## High Tide: how far the lava comes in, how fast, how long it stays there, and the seconds until the first and the next time.
const TIDE_PACE := 80.0
const TIDE_STAYS := 0.6
const TIDE_FIRST := 2.0
const TIDE_EVERY := 8.0
const MAX_THINGS := 60       ## Things lying on the floor that a snapshot can carry.
enum Thing { POTION, GLUE, SANDWICH, FIRE, TWIN, GNOME, STAR, HAT, FLOWER, ROOT, PICNIC, SOUP, WHIRL, BOMB }  ## Snapshot "mines" holds x, y, colour + kind * 8.
enum Kind { BOLT, BOULDER, RABBIT, BALL, SOUL, WAGON, TORPEDO, CUCKOO }  ## What a bolt is. BALL is a boulder on its chain, SOUL a ghost that a hearse sent out, WAGON one that a train let go. All of these from SOUL on they travel as Flying.
const KIND_FLIES := {Kind.SOUL: Flying.SOUL, Kind.WAGON: Flying.WAGON, Kind.TORPEDO: Flying.TORPEDO, Kind.CUCKOO: Flying.CUCKOO}
enum Flying { SHIELD, SOUL, STUCK, WAGON, TORPEDO, CUCKOO, PAST, SHADE }  ## What a snapshot's "shields" can be: colour + this * 8, x, y. STUCK is a bolt on a frying pan, PAST where a clock would go back to, SHADE one that does it all again.
enum Team { NONE, PARCEL, CRATE, GANG }  ## The attacks in sim_hunt.gd.
const SWAP_FROM := 150.0     ## How far away a double has to be to swap places with it. Closer, everyone would see it.
const DOOR_WARN := 0.3       ## Seconds a door rattles after its bell before it moves. Shorter than BELL_REST.
const CRACK_WARN := 1.2       ## Seconds of rattling before a piece with `goes` or `comes` does so.
const KEG_HURT := 38.0       ## In its middle, half at the edge.
const KEG_THROW := 520.0     ## How fast it throws tanks through the air, less further away.
const KEG_WARN := 0.3        ## Seconds a keg fizzes before it blows up. By then a guest knows too, and its tank flies off when the host's does.
const KEG_BACK := 10.0       ## Seconds until a new one stands there.
const GUN_WARN := 0.45       ## Seconds from the bell to the shot.
const GUN_REST := 2.6        ## Seconds before a bell that fires cannons can be rung again.
const GUN_SHOT := {"dmg": 48.0, "bs": 820.0, "br": Maps.GUN_BALL, "life": 2.5, "bounce": 0, "kb": 520.0}
const BELL_REST := 0.6       ## Seconds before a bell in a map can be rung again.
const READY := 9             ## Sent as a pick once a player has read what everyone picked. 5.0 ignores it.
const MORE := 10             ## The same for a player who wants more time for that.
const DRAFT_MOST := 45.0     ## Snapshots can't carry more than 51 seconds.
const BLADE_TURN := 3.0      ## How fast a bulldozer turns, in radians a second, so that others can get around its blade. Others: 11.
const OWNED := 2.0           ## How much likelier a card you already have is to be offered again.
const LAST_READER := 8.0     ## Seconds the others still get to read the cards once half of the people are ready.
const LAST_CHOOSER := 20.0    ## Seconds the last one still gets to pick a card once all other people are ready.
const FIRST_COUNT := 3.2     ## Before round 1: time to find your tank and read what the match is about.
const OVER_TIME := 3.9       ## One second of slow motion, then the replay.
const LAST_REPLAY := 1.3     ## The round that wins the match takes this much longer, because its replay slows down at the knockout.
const HAT_OVER := 2.6        ## The same after a Golden Hat round, which has no last kill to replay.
const QUICK_OVER := 1.7      ## The same when nobody scored: no replay, no cards, straight on.
const HOP_TIME := 0.46       ## How long a hop takes, without anything that changes a tank's `hop_t`.
const SHOCK := 130           ## Reach of a Cannonball landing.
const AROUND := 150          ## How near a tank has to be for a ward to shove, chill or feed it.
const FUSE := 8.0            ## Seconds a hot potion ticks.
const LOBBY_SPAWNS: Array[Vector2] = [Vector2(880, 520), Vector2(1080, 620), Vector2(1080, 480), Vector2(760, 640)]  ## The lower right, where no sheet covers them.
const FALL_HURT := 25.0      ## Falling into a gap.
const NEAR := 170.0          ## A hidden tank can be made out from this close.
const SHOWN := 1.6           ## Seconds a tank stays in sight after casting or being hit, under Hide and Seek.
const QUAKE_EVERY := 4.0
const QUAKE_WARN := 0.3      ## Seconds before a quake that guests hear of it.
const QUAKE_TOSS := 420.0    ## How fast a quake throws tanks through the air.
const SPIT := 900.0          ## How fast a Hungry Hole throws a tank out again.
const HOLE_R := 34.0         ## The mouth of a Hungry Hole.
const BOUNCE := 620.0        ## Bumper Cars: how fast a tank comes off a wall that it drove into at BOUNCE_FROM or more.
const BOUNCE_FROM := 150.0
const SIT := 0.8             ## Seconds of standing still until a folding chair is out.
const HOP_LATE := 0.4        ## Seconds after somebody took a tank's hop away in which a hop from another computer still counts: there and back on a bad line.
const HOP_EARLY := 0.1       ## Seconds a hop from another computer may be too early. Its clock is never exactly right, and it has already hopped there.
const GUARD_PACE := 0.6      ## How fast a castle drives behind its shield.
const PAN := 18.0            ## Radius of a frying pan, and how far outside the tank it circles.
const PAN_OUT := 27.0
const GIANT_TUG := 0.3       ## A boss is hard to drag along.
const BONK := 0.55           ## Seconds until the pan of a starter can hit the same tank again.
const GHOSTLY := 0.9         ## How fast a ghost floats, compared with driving.
const SUB_PACE := 1.3        ## The same for a submarine under water.
const MOST_THROWN := 2400.0  ## However much hits a tank at once: any faster, and it would be behind a wall before it touched it.
const SHOVED := 2.0          ## A fall this soon after being hit counts for whoever hit you.


class Tank:
	var id := ""            # who controls it: a network id, "me" or "bot..."
	var name := ""          # nobody else in the game has the same one
	var asked := ""         # what they typed, which may be taken
	var c := 0              # colour slot, unique in a match
	var bot := false
	var wins := 0           # points
	var half := 0           # round wins toward the next point
	var cards: Array = []
	var starter := -1       # which of Cards.STARTERS its player asked for in the lobby, or -1 for any
	var look: Array = []    # hat, paint, face and wand tip, see looks.gd. For show only
	var mark := 0           # which copy of the game drives it, see friends.gd. 0: not known
	var s: Dictionary = {}  # stats from Cards.stats
	var alive := false
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var h := 0.0            # heading of the hull
	var aim := 0.0
	var hp := 0.0
	var lives := 0
	var cd := 0.0           # cooldowns and effects, in seconds
	var ward := 0.0
	var ward_cd := 0.0
	var hop_cd := 0.0
	var hop_late := 0.0     # so long a hop still counts that was made before the news of a ban was there, see ban_hops()
	var hop_was := 0.0      # and what hop_cd would be without that ban
	var slow := 0.0
	var ice := 0.0
	var air := 0.0
	var hop_vel := Vector2.ZERO
	var landed := false
	var bumped := false     # hit a bumper, or came out of a tunnel, in this step
	var tubed := false
	var struck := false     # by a train
	var sprung := false     # thrown by a spring
	var struck_t := -9.0    # when a train last hurt it
	var safe := Vector2.ZERO    # the last solid ground, for climbing out of a gap
	var shover: Tank        # who hit it last, and when
	var shoved_t := -9.0
	var mine_t := 0.0
	var ram_t := 0.0
	var quill_t := 0.0
	var taunt_t := 0.0            # when they may talk again
	var breath := Chat.MOST       # how much they can still say in a row
	var casts := 0
	var idle := 0.0         # seconds since the last cast
	var itch := 0.0         # seconds of curse left
	var itch_t := 0.0
	var itch_by: Tank
	var trade_t := 0.0
	var owl_t := 0.0
	var policy_t := 0.0
	var muddle := 0.0       # seconds of backward steering left
	var muddle_t := 0.0     # when it can be muddled again
	var fumble := 0.0
	var puff := 0           # how far it is blown up, 0 to 3
	var puff_t := 0.0
	var big_t := 0.0       # Big Head: from when on it can grow, or shrink, again
	var small_t := 0.0
	var size := 20.0        # its radius when not blown up
	var sign := 0.0         # extra damage of the next hit, 0 without a sign
	var bubble := false
	var bubble_t := 0.0
	var zoom := 0.0         # seconds of victory lap left
	var sit := 0.0          # seconds spent standing still
	var vanish := 0.0       # seconds of being invisible left
	var smoke_t := 0.0
	var doors_t := 0.0      # when Oven Doors are shut again
	var leap_t := 0.0       # when Jumpy Springs work again
	var bonk_t := 0.0       # until when no frying pan hits it
	var hats := 0           # Second Hats still on, and seconds until the others are back
	var hats_t := 0.0
	var shown := 0.0        # seconds in sight left, under Hide and Seek
	var gnome_t := 0.0
	var star := false       # has a lucky star
	var pay := 0.0          # seconds left for a cast made stronger by a ward
	var rubble := 0         # boulders a bulldozer can throw
	var dig_t := 0.0        # seconds spent pushing against a wall
	var scrape_t := 0.0     # until an empty one finds something to throw
	var swing: Bolt         # its wrecking ball, while it is on the chain
	var doubles: Array = [] # Tanks of a Magic Show that aren't real, see sim_class.gd
	var mirror := Vector2.ONE  # for a double: how it turns its tank's steering around
	var show_t := 0.0       # seconds until popped doubles are back
	var trick_t := 0.0      # seconds left for a cast made stronger by a swap
	var fake := {}          # the stats of its doubles' bolts
	var shields := 0        # those of a Rolling Castle that aren't out flying
	var guard := false      # and holding one up
	var guard_t := 0.0      # for at least this long
	var caught := 0         # bolts in it
	var haunt := 0.0        # seconds left as a ghost, 0 for a tank in one piece
	var haunt_all := 0.0    # how long that was at first
	var haunt_t := 0.0      # until it can steal health again
	var risen := 0          # times it has come back this round
	var slain: Tank         # who made it a ghost
	var fell := 0           # and how, see why.gd
	var souls := 0          # ghosts that ride along with a hearse
	var soul_t := 0.0       # when the next one can be pulled out of someone
	var stuck_on: Array[float] = []  # the damage of each bolt that sticks to its pans, for a Fridge Magnet
	var held := 0.0         # seconds a flower holds it
	var ground := 0         # what an Ice Cream Truck has made of the floor below it, see Rink
	var stuck := false      # frozen to the ice until it hops
	var still_t := 0.0      # seconds it has stood still on the ice, below 0 for a while after it broke free
	var twirl := false      # hopping with a Triple Axel
	var streak := 0         # casts on the beat in a row, for a Tour Van
	var chord := 0          # which of four casts that was
	var beat := -1          # the number of the last beat it cast on
	var pressed := -9.0     # when its player last pressed cast or ward, by the game clock
	var swell := 1.0        # how much harder the cast it is just making hits
	var tap_t := 0.0        # when a bot presses next
	var keen_t := -9.0      # and when it last wanted to
	var track: Track        # the way a Little Train has come, its wagons as the health of each, and where they are
	var wagons: Array[float] = []
	var wagon_at := PackedVector3Array()
	var wagon_t := 0.0      # when the next can couple on
	var deep := 0.0         # seconds a Submarine can still stay down
	var past: Array = []    # what a Grandfather Clock was doing for the last three seconds: [when, where, its health, its aim], and its casts
	var did: Array = []
	var hurry := 0.0        # seconds of a Second Wind left
	var rev := 0.0          # how far casting without a break has sped up, 0 to 1
	var loan := -1          # card borrowed for this round
	var loot: Array = []    # cards it has stolen for this round, and those that were stolen from it
	var lost: Array = []
	var robbed := {}        # colour slot -> how many it has stolen there this round
	var dealt := false      # has swapped health this round
	var fame := 0.0         # seconds of being famous left, and who is to blame
	var fame_by: Tank
	var owe := 0.0          # seconds it still owes a Loan Shark, and which one
	var owe_to: Tank
	var coin_t := 0.0       # when others' hits may next show that they pay it
	var tug := Vector2.ZERO # how the ropes of a Three-Legged Race pull it along
	var gift := -1          # colour slot of whoever it picks an upgrade for under Secret Santa
	var trail_at := Vector2.INF
	var killer: Tank
	var sore_t := 0.0
	var hat := false        # wearing the golden hat
	var worn := 0.0         # seconds it has worn it this round
	var parcel := 0.0       # seconds a boss's parcel around it still lasts, see sim_hunt.gd
	var parcel_t := 0.0     # until a friend's flower opens it
	var taps := 0           # buttons pressed up to the last step
	var gone := 0.0         # seconds since it fizzled, in a mode where tanks come back
	var down := false       # fizzled, and a teammate can still rescue it at `pos`, where its hat lies
	var saved := 0.0        # how far that has got, 0 to 1
	var saves := 0          # times it has been rescued this round
	var zap_t := 0.0        # when jumper cables can hurt it again
	var five_t := 0.0       # when it can high five again
	var pot := -1           # which corner its cauldron is in, see SimBall.corner()
	var spills := 0
	var got := 0.0          # how far it is on a map with a goal of its own, and where it started. See sim_goal.gd
	var home := Vector2.ZERO
	var seen := 0            # the spots of a tour it has been to, as bits, or the first gate of its race
	# latest controls, and how many presses have been used up
	var move := Vector2.ZERO
	var want_aim := 0.0
	var far := 0.0          # how far away the pointer is, 0 with a controller
	var fire := false
	var hold := false       # the ward button is held down
	var shots := 0
	var wards := 0
	var hops := 0
	var taunts := 0
	var taunt_kind := 0
	var spot := Vector2i.ZERO     # what a mark or a face is about, see Chat
	var ack := 0
	var ack_t := 0.0        # seconds these controls have been in use
	var away := false      # lost its connection: a bot drives until its player is back
	var used_shots := 0
	var used_wards := 0
	var used_hops := 0
	var hop_way := Vector2.INF  # where a guest was steering when they pressed the hop that is still to come
	var trade := 0         # a guest's word on whether its last hop swapped places with a double: 1 no, 2 yes, 0 not told
	var lean := 0          # by which side it leaves a box it landed in, if two are about as near. A guest decides that and tells the host
	var hop_wait := 0.0     # seconds a hop from another computer has been waiting until it is possible
	var used_taunts := 0
	# card draft
	var offer: Array = []
	var outs := 0          # that many of the last places in it throw a house rule out instead of making a new one, see throws_out()
	var pick := -1
	var bot_t := 0.0
	var ready := false     # has read the table after a draft
	var more := false      # or would like more time for it
	# bot thinking
	var rival := -1        # a position in Rivals.LIST, for bots with a character
	var skill := -2        # -2: as good as Sim.skill says
	var mind: RefCounted   # a SimBots.Mind, made when it first thinks
	var move_t := 0.0
	var wobble := 0.0
	var tally := {}

	## Whether things on the floor can touch it.
	func grounded() -> bool:
		return alive and air <= 0.0 and haunt <= 0.0 and deep <= 0.0

	## Up in the air or down below the floor, where bolts and other tanks can't get at it.
	func out_of_reach() -> bool:
		return air > 0.0 or deep > 0.0


class Bolt:
	var id := 0
	var o: Tank
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var s: Dictionary
	var r := 6.0
	var d := 0.0
	var age := 0.0
	var life := 1.0
	var bounces := 0
	var gen := 0
	var heal := false
	var safe := false      # from back or side wands, or spikes: never hurts its own caster
	var hot := false       # can hurt its own caster, see spares_caster()
	var home := 0          # 1: boomerang, 2: came back because of the house rule
	var kind := Kind.BOLT
	var fake := false      # from a double: looks like any other, and does nothing
	var mark: Tank         # who a rabbit is after
	var orbiting := false
	var orbit := 0.0
	var orbit_r := 0.0
	var meals := 0         # enemy bolts a hungry one has eaten
	var mirrored := 0      # times it was tripled by a Hall of Mirrors
	var stuck := 0         # 1: waiting on a wall or the floor, 2: has leapt
	var turns := 0         # times it has stopped to think
	var turn_t := 0.0      # its age when it last flew off
	var hang := 0.0        # seconds it still hangs in the air
	var keep := Vector2.ZERO  # where it was going before
	var oops := 0          # times a teammate's ward has passed it on
	var why := 0           # what to say if it finishes someone off, see why.gd. 0: it can tell by looking
	var rico := 0          # walls it has bounced off since it was cast or sent back
	var sent := false      # someone caught or warded it, and sent it back
	var met := []          # the tanks a wave has already gone through
	var bend := 0.0        # how fast it still turns by itself, in radians a second, and for how long
	var bend_t := 0.0

	## Whether its own caster has nothing to fear from it: that is over once it has bounced, but never for a boomerang or a Ring of Ruin.
	func spares_caster() -> bool:
		return not hot or (s.ret or s.orbit) and not heal

	func copy() -> Bolt:
		var b := Bolt.new()
		b.o = o; b.pos = pos; b.vel = vel; b.s = s; b.r = r; b.d = d; b.age = age; b.life = life
		b.bounces = bounces; b.gen = gen; b.heal = heal; b.hot = hot; b.safe = safe; b.home = home; b.meals = meals; b.mirrored = mirrored
		b.oops = oops; b.turns = turns; b.turn_t = turn_t; b.hang = hang; b.keep = keep
		b.kind = kind; b.fake = fake; b.mark = mark; b.why = why; b.rico = rico; b.sent = sent; b.bend = bend; b.bend_t = bend_t
		return b


## A castle's shield that has been thrown, see sim_castle.gd.
class Shield:
	var o: Tank
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var d := 0.0
	var age := 0.0
	var skips := 0          # bounces left
	var caught := 0
	var home := false       # on its way back
	var dash := false       # and hurting whoever is in the way
	var hit: Array[Tank] = []


## A big one for everyone, see sim_ball.gd.
class Ball:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var last: Tank          # who touched it last
	var wait := 0.0         # seconds until it is in play
	var fresh := true       # and that is for the first time
	var calm := 0.0         # seconds it has hardly moved
	var thump_t := 0.0      # when it can be heard again


var tanks: Array[Tank] = []
var bolts: Array[Bolt] = []
var shields: Array[Shield] = []
var most_bolts := MAX_BOLTS  # fewer while this computer can't keep up, see keep_up()
var mines: Array[Dictionary] = []
var puddles: Array[Dictionary] = []   # glue and fire: pos, o, t
var snacks: Array[Vector2] = []
var twins: Array[Dictionary] = []     # cardboard twins: pos, o, t
var gnomes: Array[Dictionary] = []    # pos, o, t, cd
var bowls: Array[Dictionary] = []     # Chicken Soup: pos, o, t, heal
var stars: Array[Vector2] = []
var whirls: Array[Dictionary] = []    # of Submarines: pos, o, t
var bombs: Array[Dictionary] = []     # of Grandfather Clocks: pos, o, t
var repeats: Array[Dictionary] = []   # their last three seconds happening again, see sim_clock.gd
var flowers: Array[Dictionary] = []   # of Garden Sheds, see sim_shed.gd
var echoes: Array[Dictionary] = []    # casts about to repeat
var meteors: Array[Dictionary] = []
var rules: Array = []
var custom := Custom.normal()  # what the host changed from the normal rules
var awards: Array = []
var events: Array = []
var ph := Ph.LOBBY
var tm := 0.0
var t := 0.0
var clock := 0.0
var round_no := 0
var target := 5
var length := -1             # which of Stakes.LENGTHS the host picked: target follows it and the number of tanks. -1 leaves target alone
var extra := 0               # wins added to the target by playing on after a match
var mode := 0               # position in Modes.LIST
var carry := {}             # a saved match that start_match() goes on with, see CarryOn
var tonight := {}           # name -> matches won since the host opened the game
var skill := 1              # how good the bots are: a position in SimBots.SKILLS, or CLASSIC
var boss := -1              # colour slot of the giant tank in a boss fight
var boss_kind := -1         # which boss it is, a position in Bosses.LIST, or -1
var boss_aims: Array[Dictionary] = []  # where a boss is about to strike: pos, r, and soon in the last moment. Bots keep out if they can see it
var hunt := {}              # a boss's mark on the floor, see sim_hunt.gd: kind, on (who it follows), pos, t (seconds left), all, locked, under, fooled (a bot that doesn't see it coming)
var boss_harm := {}         # colour slot -> damage done to the boss this round
var map := 0:
	set(v):
		map = v
		goal = {}  # belongs to the map it was made for
var stakes := 0               # how far the match has come, a Stakes.Stage
var pointed_at := 0           # the first round that could end this match, or 0 if there hasn't been one
var twist := -1               # what is special about this round, a position in Twists.LIST, or -1
var _twist_again := -1        # the twist of a round that begins again on another computer, so that it means the same
var wanted := -1              # colour slot of whoever has a price on their head this round
var twist_bag: Array = []     # twists still to come before any repeats
var plain := 0                # rounds in a row without one
var gentle := false         # the host is new to the game: the first two rounds are on calm maps
var map_bag: Array = []     # maps still to come before any repeats
var broken := 0
var wall_hp := {}
var rising := {}              # doors that a bell will bring up or down, and kegs that will be back -> when
var _first_out := INF         # when the first tank of this round was out, by `clock`
var _rattled := {}            # pieces that have begun to rattle this round
var fuses := {}               # kegs and cannons about to go off -> [when, who did it]
var map_harm := 0.0           # damage by kegs, cannons, trains and falls, and how many they finished off. For measuring.
var map_kills := 0
var lava := 0.0
var winner := -1            # colour slot
var reveal := 0.0              # how long everyone's cards have been face up
var read_t := 0.0              # how long they stay up
var slow_t := 0.0              # and how long while somebody has asked for more time
var fused: Array[int] = []     # fusions made in this draft
var swap_t := 7.0
var meteor_t := 1.0
var snack_t := 2.0
var star_t := 2.0
var quake_t := QUAKE_EVERY
var _quake_no := 0
var potato: Tank            # who holds the hot potion
var potato_by: Tank         # who passed it on, and gets the credit
var potato_t := 1.0         # seconds left, or until the next one appears
var potato_wait := 0.0
var balls: Array[Ball] = []
var hat_at := Vector2.INF    # where the golden hat lies, INF while someone wears it or in other modes
var hat_home := Vector2.ZERO # where it starts, and goes back to
var hat_t := 0.0             # seconds until a dropped one goes back
var goal := {}                # a second way to win this round, see sim_goal.gd. {} on most maps
var goal_at := Vector2.INF    # where the trophy, the gem or the ring is. INF while someone carries the trophy
var goal_by: Tank             # who carries it, or has the ring
var goal_shy: Tank            # who has just dropped it
var goal_hp := 0.0            # the most health its carrier has had
var goal_t := 0.0             # seconds until a dropped one goes back, or a gem has come down
var goal_lit := 0             # which bell glows
var goal_fought := false      # enemies are in the ring together
var goals_seen := 0           # kinds of goals this match has had, as bits of SimGoal.KINDS
var goal_paint := {}          # bumper -> whose it is
var goal_rang: Array = []     # pieces of the map hit by bolts in this step, by whom, and how hard
var rink := Rink.new()        # the floor an Ice Cream Truck has frozen
var picnic := Vector2.INF     # where the picnic blanket lies, INF while there is none
var picnic_t := 0.0           # seconds until it is packed up, or laid out again
var picnic_on := false        # enemies are sharing it right now
var _feud := {}
var _ev_id := 0
var _bolt_id := 0
var _pending: Array[Bolt] = []
var _flags := {}
var _plain := {}            # stats of a tank with no cards, for owls and bursts
var _specials := {}         # and those of boulders and rabbits


func has(rule: String) -> bool:
	return rules.has(Cards.at(rule))


## When lava starts closing in, in seconds.
func sudden_death() -> float:
	return Stakes.LAVA[stakes]


## Whether this round has that twist.
func twisted(id: String) -> bool:
	return twist >= 0 and Twists.LIST[twist].id == id


## Which way the wind blows, `seconds` into the game. The same on every computer. It turns right after a gust, so the streaks in
## the arena show where the next one goes.
static func wind_angle(seconds: float) -> float:
	return fposmod(floorf(seconds / GUST_EVERY) * 2.4, TAU)


## How hard it blows just then, from 0 to 1.
static func gust(seconds: float) -> float:
	return maxf(0.0, sin(PI * (fposmod(seconds, GUST_EVERY) - GUST_EVERY + GUST) / GUST)) if fposmod(seconds, GUST_EVERY) > GUST_EVERY - GUST else 0.0


## How a gust pushes a tank of that size along just then. Never into a gap.
static func gust_at(at: Vector2, r: float, map_no: int, seconds: float) -> Vector2:
	var way := Vector2.from_angle(wind_angle(seconds))
	return way * GUST_PUSH * gust(seconds) if not Maps.gaps(map_no) or not Maps.over_gap(map_no, at + way * (r + 14.0)) else Vector2.ZERO


## High Tide: how far in the lava has rolled, that long after the start of a round.
static func tide(seconds: float) -> float:
	var at := fposmod(seconds - TIDE_FIRST, TIDE_EVERY) if seconds > TIDE_FIRST else 0.0
	return clampf(minf(at, 2.0 * TIDE / TIDE_PACE + TIDE_STAYS - at) * TIDE_PACE, 0.0, TIDE)


static func panicking(p: Tank) -> bool:
	return p.haunt <= 0.0 and p.hp < p.s.hp * p.s.panic


## Whether the tank drives the opposite way of its steering. Muddled on Opposite Day means forward again.
static func backward(p: Tank) -> bool:
	return bool(p.s.flip) != (p.muddle > 0.0)


## The radius of a tank that has been puffed up `level` times. A giant one hardly grows, or it would get stuck.
static func puffed(r: float, level: int) -> float:
	return r * (1.0 + level * (0.16 if r < 34.0 else 0.05))


## Where the frying pans of a tank are, `seconds` into the game. The same on every computer.
static func pans(at: Vector2, r: float, colour: int, count: int, seconds: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i in count:
		out.append(at + Vector2.from_angle(fmod(seconds, 1000.0) * 3.2 + colour * 1.3 + i * TAU / count) * (r + PAN_OUT))
	return out


## Seconds between two potions of a tank with these stats.
static func potion_wait(s: Dictionary) -> float:
	return (2.1 if s.brew else 2.8) / s.mine


## Whether place `k` of what is on offer to `p`, a tank or a player in the roster, throws out a house rule that holds now.
static func throws_out(p: Variant, k: int) -> bool:
	return k >= p.offer.size() - p.outs and k < p.offer.size()


## How the Spin Cycle carries things along at this spot.
static func spin_at(at: Vector2) -> Vector2:
	var out := at - Vector2(W, H) / 2.0
	return (out.orthogonal() * -0.45).limit_length(170.0)


## How a Hungry Hole pulls at a tank here. Nobody drives away from close by, only a hop helps.
static func hole_at(at: Vector2) -> Vector2:
	var to := Vector2(W, H) / 2.0 - at
	return to.normalized() * clampf(25000.0 / maxf(1.0, to.length()), 75.0, 250.0)


## Invisible to everyone but its teammates, except from close by. The golden hat gives its wearer away, and so does being famous.
func hidden(p: Tank) -> bool:
	return p.alive and not p.hat and p.fame <= 0.0 and (p.vanish > 0.0 or (p.shown <= 0.0 and ph == Ph.FIGHT and has("hide")))


func unseen(p: Tank, from: Vector2) -> bool:
	return p.deep > 0.0 or hidden(p) and p.pos.distance_squared_to(from) > NEAR * NEAR


## True for two different tanks on the same team, or both hunting the boss. Always false when everyone plays alone.
func mates(a: Tank, b: Tank) -> bool:
	if a == null or b == null or a == b:
		return false
	return (a.c != boss and b.c != boss) if boss >= 0 else Modes.mates(mode, a.c, b.c)


## How much of the time needed to win this tank and its teammate have worn the golden hat, 0 to 1.
func worn(p: Tank) -> float:
	var sum := p.worn
	for q in tanks:
		if mates(p, q):
			sum += q.worn
	return clampf(sum / Modes.hold(twist), 0.0, 1.0)


## Everything solid in a map, `now` seconds into the game.
## Is there no floor here? Without a time every trapdoor counts as open. See Maps.over_gap().
func _over_gap(at: Vector2, margin := 0.0, now := -1.0) -> bool:
	return Maps.over_gap(map, at, margin, now, broken)


## The closest spot to `at` where a tank of that size can stand. Usually `at` itself, but floor can drop out.
func _floor_near(at: Vector2, r: float) -> Vector2:
	return floor_near(at, r, map, broken, t)


static func floor_near(at: Vector2, r: float, map_no: int, gone: int, now: float) -> Vector2:
	if not Maps.plan(map_no) or not Maps.over_gap(map_no, at, r + 2.0, -1.0, gone):
		return at
	var walls := live_walls(map_no, gone, now)
	for far in range(20, 700, 20):
		for k in 16:
			var to := at + Vector2.from_angle(k * TAU / 16.0) * far
			if Rect2(0, 0, W, H).grow(-r).has_point(to) and not Maps.over_gap(map_no, to, r + 6.0, -1.0, gone) and not walls.any(func(w): return w.touches(to, r)):
				return to
	return at


static func live_walls(map_no: int, broken_mask: int, now := 0.0) -> Array:
	return Maps.solids(map_no, broken_mask, now)


## Whether a tank can hop, or could within `early` seconds.
static func can_hop(p: Tank, early := 0.0) -> bool:
	return (p.hop_cd <= early or early > 0.0 and p.hop_late > 0.0 and p.hop_was <= early) and p.air <= 0.0 and p.ice <= 0.0 and p.held <= 0.0 and p.haunt <= 0.0 and p.deep <= 0.0


## Somebody keeps `p` from hopping for a while. Its player may have hopped already without knowing.
static func ban_hops(p: Tank, wait: float) -> void:
	if wait <= p.hop_cd:
		return
	if p.hop_late <= 0.0:
		p.hop_was = p.hop_cd
	p.hop_late = HOP_LATE
	p.hop_cd = wait


## `p` hops now, so it has to wait for the next one. What was left of the last wait comes on top.
static func spend_hop(p: Tank) -> void:
	p.hop_cd = p.s.hop_cd + maxf(0.0, p.hop_was if p.hop_late > 0.0 and p.hop_was < p.hop_cd else p.hop_cd)
	p.hop_late = 0.0


static func rest_hop(p: Tank, dt: float) -> void:
	p.hop_cd -= dt
	p.hop_was -= dt
	p.hop_late -= dt


static func start_hop(p: Tank) -> void:
	var a: float = p.move.angle() + PI * int(backward(p)) if p.move != Vector2.ZERO else p.h
	p.air = p.s.hop_t
	p.stuck = false
	p.hop_vel = Vector2.from_angle(a) * float(p.s.hop_v)


## By which side a tank at `at` would be pushed out of the box it is in, see Maps.Solid.side_of(). 0 if it is in none.
static func side_out(at: Vector2, r: float, walls: Array) -> int:
	for w: Maps.Solid in walls:
		var side := w.side_of(at, r)
		if side:
			return side
	# Just beside a box: that side. On the host it may land a step further, with its middle inside.
	for w: Maps.Solid in walls:
		if not w.is_round and w.touches(at, r):
			var gap := at - at.clamp(w.rect.position, w.rect.end)
			if absf(gap.x) > absf(gap.y):
				return 1 if gap.x < 0.0 else 2
			return 3 if gap.y < 0.0 else 4
	return 0


## Throws a tank through the air. It comes down as far away as `way` takes it in the time of an ordinary hop.
static func _toss(p: Tank, way: Vector2) -> void:
	p.air = p.s.hop_t
	p.hop_vel = way * HOP_TIME / float(p.s.hop_t)
	p.vel = p.hop_vel * 0.4  # a guest works out hop_vel from this
	p.stuck = false
	p.held = 0.0


## Which way chance throws the tank of colour `c`, the same on every computer: a guest does it to its own tank as well. `when` is
## any number that both know.
static func toss_way(when: int, c: int) -> Vector2:
	return Vector2.from_angle(hash(when * 8 + c) % 1000 / 1000.0 * TAU)


## Into the hole in the middle, and out again. True if that happened.
static func hole_toss(p: Tank, now: float) -> bool:
	if not p.grounded() or p.pos.distance_to(Vector2(W, H) / 2.0) >= HOLE_R:
		return false
	_toss(p, toss_way(int(now / 2.0), p.c) * SPIT)
	return true


## A keg at `at` blows up: up into the air, and over whatever is behind you. A guest does this to its own tank as well.
static func keg_throw(p: Tank, at: Vector2) -> void:
	var far := p.pos.distance_to(at)
	if p.out_of_reach() or p.haunt > 0.0 or p.held > 0.0 or far >= Maps.KEG_REACH + p.s.r:
		return
	p.air = p.s.hop_t
	p.hop_vel = at.direction_to(p.pos) * KEG_THROW * (1.0 - 0.5 * far / (Maps.KEG_REACH + p.s.r)) * HOP_TIME / float(p.s.hop_t)
	p.vel = p.hop_vel * 0.4  # a guest works out hop_vel from this


## `walls` comes from live_walls for the same map.
static func move_tank(p: Tank, dt: float, walls: Array, active: Array, map_no: int) -> void:
	var r: float = p.s.r
	var wrap := active.has(Cards.at("wrap"))
	var floats := p.haunt > 0.0 or p.deep > 0.0  # a ghost, or a submarine below: no walls, and nothing on the floor matters
	if p.air > 0.0:  # in the air nothing steers it, and walls pass underneath
		var fly := minf(dt, p.air)  # not a whole step at the end, or two computers would land it in different places
		p.air -= dt
		dt -= fly
		var tall := [] if floats else walls.filter(func(w): return w.tall)
		var parts := maxi(1, ceili(p.hop_vel.length() * fly / 8.0)) if tall else 1  # small steps, so that it always leaves where it came in
		for i in parts:
			p.pos += p.hop_vel * fly / parts
			for w: Maps.Solid in tall:
				p.pos += w.push(p.pos, r)
		p.vel = p.hop_vel * 0.4
		p.h = rotate_toward(p.h, p.hop_vel.angle(), 11.0 * dt)
		p.pos = _keep_in(p.pos, r, wrap)
		if p.air > 0.0:
			return
		p.air = 0.0
		p.landed = true
	var dir := -p.move if backward(p) else p.move
	if active.has(Cards.at("brakes")) and dir == Vector2.ZERO:
		dir = Vector2.from_angle(p.h)
	var patch: Dictionary = {} if floats else Maps.patch_at(map_no, p.pos)
	var kind: String = patch.get("kind", "")
	var speed: float = 0.0 if p.ice > 0.0 or p.held > 0.0 else float(p.s.spd) * (0.4 if p.slow > 0.0 else 1.0) * (SUB_PACE if p.deep > 0.0 else GHOSTLY if floats else 1.0) * (1.35 if panicking(p) else 1.0) * (1.4 if p.zoom > 0.0 else 1.0) * (float(Modes.HAT.speed) if p.hat else 1.0) * (0.5 if kind == "glue" else 1.0) * (GUARD_PACE if p.guard else 1.0)
	if p.stuck:
		speed = 0.0
	elif p.ground == Rink.SKATES:
		speed *= p.s.skate
	var bouncy := active.has(Cards.at("bumper"))
	var k := 1.0 - exp(-grip_of(p, active.has(Cards.at("ice")) or kind == "slick", bouncy) * dt)
	p.vel += (dir.normalized() * speed - p.vel) * k
	if dir != Vector2.ZERO:
		p.h = rotate_toward(p.h, dir.angle(), (BLADE_TURN if p.s.dozer else 11.0) * dt)
	var pull := Vector2.ZERO
	if active.has(Cards.at("hole")) and not floats:
		pull = hole_at(p.pos)
	if active.has(Cards.at("spin")) and not floats:
		pull += spin_at(p.pos)
	pull += p.tug
	if kind == "belt" or kind == "fan":
		pull += patch.push
	elif kind == "turn":
		var out: Vector2 = p.pos - patch.box.get_center()
		pull += out.orthogonal() * -float(patch.spin)
		p.h += float(patch.spin) * dt
	elif kind == "spring" and p.ice <= 0.0:
		p.air = p.s.hop_t
		p.hop_vel = patch.push * HOP_TIME / float(p.s.hop_t)  # it lands in the same place under any rule
		p.vel = p.hop_vel * 0.4  # a guest works out hop_vel from this
		p.sprung = true
		return
	p.pos += (p.vel + pull) * dt
	var was := p.pos
	var pushed := false
	for w: Maps.Solid in walls if not floats else []:
		var out := w.push(p.pos, r, 0 if w.tall else p.lean)
		if out == Vector2.ZERO:
			continue
		p.pos += out
		pushed = true
		if w.bumper:
			p.vel = out.normalized() * Maps.BUMP
			p.bumped = true
		elif bouncy and p.vel.dot(out.normalized()) < -BOUNCE_FROM:
			p.vel = p.vel.slide(out.normalized()) + out.normalized() * BOUNCE
			p.bumped = true
		elif w.train and out.dot(w.drift) >= 0.0:  # thrown ahead of it and to the side, never dragged along
			var way := w.drift.normalized()
			var side := way.orthogonal()
			p.vel = way * w.drift.length() * 1.3 + side * (420.0 if (p.pos - w.rect.get_center()).dot(side) >= 0.0 else -420.0)
			p.struck = true
	if pushed:
		var ends := _keep_in(p.pos, r, wrap)
		if walls.any(func(w): return w.touches(ends, r * 0.6)):
			p.pos = _past_all(was, r, walls)
	var exit: Variant = Maps.way_out(map_no, p.pos) if not floats else null
	if exit:
		p.pos = exit.at + exit.out * (Maps.TUBE + r + 4.0)
		p.vel = exit.out * maxf(p.vel.length(), 260.0)
		p.h = exit.out.angle()
		p.tubed = true
	p.pos = _keep_in(p.pos, r, wrap)


## Where a tank ends up that came down on things side by side, which would push it into each other for ever, or on one at the
## arena's edge: the shortest way straight past all of them.
static func _past_all(at: Vector2, r: float, walls: Array) -> Vector2:
	var best := at
	var least := INF
	for side in 4:
		var to := at
		for i in 12:
			var block := walls.find_custom(func(w): return w.touches(to, r - 0.5))
			if block < 0:
				break
			to += walls[block].straight_out(to, r, side)
		var far := at.distance_to(to) + (0.0 if to.is_equal_approx(_keep_in(to, r, false)) else 2000.0)
		if far < least:
			least = far
			best = to
	return best


## How fast a tank gets up to speed, and stops again.
static func grip_of(p: Tank, slick: bool, bouncy := false) -> float:
	if p.ground == Rink.SKATES:
		return 5.0
	return 1.3 if slick or p.ground == Rink.SLIPS and not p.stuck else 6.0 if bouncy else 12.0


static func _keep_in(p: Vector2, r: float, wrap: bool) -> Vector2:
	if wrap:
		return p.posmodv(Vector2(W, H))
	return p.clamp(Vector2(r, r), Vector2(W - r, H - r))


static func clean_name(n: Variant) -> String:
	var out := str(n).strip_escapes().strip_edges().left(12)
	return out if out != "" else "Wizard"


func find(id: String) -> Tank:
	for p in tanks:
		if p.id == id:
			return p
	return null


func by_colour(c: int) -> Tank:
	for p in tanks:
		if p.c == c:
			return p
	return null


func _event(type: int, at: Vector2, a := 0, b := 0, c := 0) -> void:
	_ev_id += 1
	events.append([_ev_id, type, roundi(at.x), roundi(at.y), a, b, c, t])


## The newest `most` events, but a crowd of small ones never pushes out one that players must hear about.
static func newest(list: Array, most: int) -> Array:
	var extra := list.size() - most
	if extra <= 0:
		return list
	var out := []
	for e in list:
		if extra > 0 and not VITAL.has(e[1]):
			extra -= 1
		else:
			out.append(e)
	return out.slice(-most)


func _next_bolt() -> int:
	_bolt_id = (_bolt_id + 1) % 60000
	return _bolt_id


## How far a Wind-Up Spell is wound, 0 to 1.
func _wound(p: Tank) -> float:
	return clampf((p.idle - p.s.rate) / 1.6, 0.0, 1.0) if p.s.charge else 0.0


func _resize(p: Tank, level: int) -> void:
	p.puff = level
	p.s.r = puffed(p.size, level)


func _vanish(p: Tank) -> void:
	p.vanish = p.s.vanish
	_event(Ev.VANISH, p.pos, p.c)
	if p.s.cloak:
		_leave_twin(p)


func _leave_twin(p: Tank) -> void:
	twins = twins.filter(func(d): return d.o != p)
	twins.append({"pos": p.pos, "o": p, "t": 6.0})
