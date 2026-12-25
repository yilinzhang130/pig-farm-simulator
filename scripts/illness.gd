extends RefCounted
## What is known about each illness: whether it is catching, who gets it, how it travels, and the words for how a case began.
## Facts and sources: docs/what-is-real.md.
static var CATCH := {
	"prrs": {"on": true, "who": "Pigs of every age", "how": "From pig to pig, through the air in a barn, and on clothes, boots, needles and lorries."},
	"pneumonia": {"on": true, "who": "Growing pigs most of all", "how": "Nose to nose, and through coughed air in a crowded, stuffy pen. It is slow, but it goes on for weeks."},
	"erysipelas": {"on": true, "who": "Pigs from about 12 weeks", "how": "Through muck, soil and water. Many healthy pigs carry it, so it can start by itself."},
	"dysentery": {"on": true, "who": "Growing pigs most of all", "how": "Through muck: pig to pig, and on dirty boots, clothes and tools."},
	"asf": {"on": true, "who": "Pigs of every age", "how": "Pig to pig, on lorries, boots and clothes, in meat scraps, and from wild boar."},
	"edema": {"on": false, "who": "Young pigs soon after weaning", "how": "Not passed on by the sick pig itself. The germ is in most pens, and weaning on rich feed sets it off."},
	"wound": {"on": false, "who": "Pigs after an operation", "how": "It stays in this one pig."},
}
const RED := Color("d2452f")                 # ill, and catching
const AMBER := Color("e39a2e")               # could catch it
const GREEN := Color("5a9a63")               # clear
const BLUE := Color("5b93c4")                # protected
const PLAIN := Color("a77f8e")               # ill, but not catching
## How a case began when no sick pig passed it on.
static var BEGAN := {
	"muck": "It began in the muck on the floor.", "crowd": "It began in a crowded pen.", "carrier": "A pig that looked healthy carried it.", "soil": "It lives in soil and in healthy pigs, and began by itself.",
	"wean": "Rich feed soon after weaning set it off.", "cut": "Germs got into a wound.", "outside": "It came in from outside the farm.",
	"feed": "It came with the feed lorry.", "pigs": "It came with pigs you bought.", "market": "It came with the lorry that fetches pigs.", "plant": "It came back with the lorry from your factory.",
	"stray": "A runaway pig brought it home.", "visitor": "A visitor brought it in.", "boar": "A wild boar brought it to the fence.", "old": "It was already here.",
}
## What would have stopped it. The rules decide which of these fit an outbreak.
static var CURB := {
	"shower": ["Showers at every barn", "Your people carried it from one barn to the next on their clothes."], "vaccine": ["A vaccine", "The %s vaccine covers it, and %d of these pigs had none."],
	"clean": ["A clean floor", "This illness lives in muck."], "space": ["More space", "Crowded pigs share every cough."], "mix": ["One group to a barn", "Two groups were mixed, and older pigs pass illness to younger ones."],
	"soon": ["Medicine sooner", "The first pig was ill for %s. All that time it could pass it on."], "wheel": ["A lorry wash", "It came in on a lorry."], "fence": ["A pig-proof fence", "It came in from outside the fence."],
	"boots": ["Boot baths at every gate", "Boots carried it from pen to pen."], "quarantine": ["Quarantine", "It came in with new pigs."], "gate": ["A closed gate", "In an outbreak, nobody new should come in."],
}
