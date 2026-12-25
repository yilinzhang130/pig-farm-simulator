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
	"ped": {"on": true, "who": "Newborn piglets die of it, older pigs get over it", "how": "Through muck, and a trace is enough: on lorries, boots and tools. Worst in winter."},
	"fmd": {"on": true, "who": "Pigs of every age, and cattle and sheep too", "how": "By touch, on people and lorries, and on the wind. A sick pig breathes out a great deal of it.", "law": true},
	"flu": {"on": true, "who": "Whole barns at once", "how": "Through the air and by touch, and between people and pigs, both ways. The fastest of them all."},
	"pcv": {"on": true, "who": "Pigs of 8 to 18 weeks", "how": "By touch, from pig to pig and from mothers to their piglets. It is in many herds, and very hard to wash away."},
	"parvo": {"on": true, "who": "Unborn litters of first-time mothers", "how": "Through muck. It is in many herds, and the mother does not show it."},
	"worms": {"on": true, "who": "Young growing pigs most of all", "how": "Worm eggs in muck and soil, mites from skin to skin. Slow, but it never stops by itself."},
}
## The six with a decision of their own. Rules: ills.gd. "law": it has to be reported.
const NEW := ["ped", "fmd", "flu", "pcv", "parvo", "worms"]
const LOUD := ["flu", "fmd"]
## How each one runs. Lengths are the real days at five seconds a day: flu 3 to 7 days, the others about right. Deaths follow the sources, for pigs with no protection:
## piglet diarrhoea 50 to 100% of newborns and 1 to 3% of growing pigs, flu hardly any, foot-and-mouth mostly the very young, circovirus up to half of the sick.
## "beta" (new cases a second for each sick pig) and "air" (chance a second to reach another barn) are estimates, set so that flu sweeps a barn within days.
const COURSE := {
	"flu": {"lasts": [16.0, 34.0], "newborn": 0.05, "baby": 0.02, "young": 0.01, "adult": 0.004, "beta": 0.26, "air": 0.004},
	"ped": {"lasts": [18.0, 30.0], "newborn": 0.70, "baby": 0.45, "young": 0.02, "adult": 0.0, "beta": 0.20, "air": 0.0},
	"fmd": {"lasts": [45.0, 70.0], "newborn": 0.50, "baby": 0.40, "young": 0.10, "adult": 0.01, "beta": 0.24, "air": 0.012},
	"pcv": {"lasts": [60.0, 110.0], "newborn": 0.0, "baby": 0.0, "young": 0.30, "adult": 0.15, "beta": 0.0, "air": 0.0},
}
const PCV := {"from": 50.0, "to": 126.0, "share": 0.30, "thin": 0.5, "slow": 0.84, "price": 0.88}
const PED := {"fluids": 0.55, "milk": 0.80, "boots": 0.35, "shut": 60.0}
const PARVO := {"first": 0.30, "later": 0.05, "takes": [0.30, 0.60]}
const PESTS := {"grow": 0.0013, "slow": 0.12, "routine": 0.30, "days": 5.0}
const FMD := {"near": [85.0, 130.0], "comes": 0.80, "ask": 30.0, "pay": 0.80, "late": 0.50, "ban": 45.0, "found": 0.35, "talk": 0.02, "gap": [1500.0, 2400.0]}
## First trouble from outside, the gap to the next, and what a farm must have to be worth it. "home": seconds a helper with flu stays away, "cough": chance to pass it on with each job.
const EPI := {"first": 420.0, "old": 300.0, "gap": [200.0, 330.0], "pigs": 10, "fmd_first": 1100.0, "fmd_pigs": 25, "ask": 22.0, "home": 35.0, "cough": 0.45}
## The vaccine plan. Prices are estimates: no source gave Chinese prices for a dose.
static var SHOTS := {
	"pcv": {"name": "Circovirus", "cost": 2.0, "last": 1.0e9, "text": "One jab for every piglet, $2. Without it some pigs waste away, and never catch up."},
	"parvo": {"name": "Parvovirus", "cost": 4.0, "last": 1500.0, "text": "$4 a mother, before she goes to a father. Without it many first litters are small."},
	"ped": {"name": "Piglet diarrhoea", "cost": 5.0, "last": 420.0, "text": "$5 a mother, before the birth. Her milk then protects about four piglets in five."},
	"fmd": {"name": "Foot-and-mouth", "cost": 1.5, "last": 750.0, "text": "$1.50 a pig, again every five months. China asks it of every pig farm."},
	"worm": {"name": "Worms and mange", "cost": 1.0, "last": 0.0, "text": "$1 a pig, in the feed, whenever a pen needs it. The pigs wait 5 days before they can be sold."},
}
static var KEPT := {
	"wheel": "The lorry wash stopped %s at the gate", "shower": "Showers and clean boots kept %s out", "vaccine": "Your vaccines kept %s out", "home": "%s stayed away from the pigs, because your helper went home", "luck": "This time %s passed your farm by",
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
	"stray": "A runaway pig brought it home.", "visitor": "A visitor brought it in.", "lorry": "It came on the wheels of a lorry.", "cough": "A helper with the flu gave it to the pigs.", "air": "It came on the wind.", "boar": "A wild boar brought it to the fence.", "old": "It was already here.", "scraps": "It came in the kitchen scraps you bought.",
}
## What would have stopped it. The rules decide which of these fit an outbreak.
static var CURB := {
	"shower": ["Showers at every barn", "Your people carried it from one barn to the next on their clothes."], "vaccine": ["A vaccine", "The %s vaccine covers it, and %d of these pigs had none."],
	"clean": ["A clean floor", "This illness lives in muck."], "space": ["More space", "Crowded pigs share every cough."], "mix": ["One group to a barn", "Two groups were mixed, and older pigs pass illness to younger ones."],
	"soon": ["Medicine sooner", "The first pig was ill for %s. All that time it could pass it on."], "wheel": ["A lorry wash", "It came in on a lorry."], "fence": ["A pig-proof fence", "It came in from outside the fence."],
	"boots": ["Boot baths at every gate", "Boots carried it from pen to pen."], "quarantine": ["Quarantine", "It came in with new pigs."], "gate": ["A closed gate", "In an outbreak, nobody new should come in."],
	"home": ["Helpers with a cough stay at home", "People give flu to pigs, and get it back from them."], "shut": ["Closing the birth barn at the first case", "It went from litter to litter on boots and tools."], "report": ["Reporting it the same day", "Every hour it is on the farm, the wind takes it further."],
	"shot_pcv": ["The circovirus jab", "One jab for every piglet is enough for life."], "shot_ped": ["Vaccinated mothers", "Their milk protects most of the piglets."], "scraps": ["No kitchen scraps", "Pork in them can carry the virus. That is why feeding them is banned."],
	"shot_fmd": ["The foot-and-mouth vaccine", "A herd that has it gives the virus nowhere to go."],
}
