extends RefCounted
## The numbers of the feed strategy. They are made for play: what is real about them and what is an estimate stands in docs/what-is-real.md.
## Prices are for a 50 kg sack, delivered.
const ORDER := ["maize", "wheat", "soy", "bran", "potato", "ricebran", "acorn"]
const GRAINS := ["maize", "wheat"]
## "swing": how much the season moves the price, dearest just before the harvest in "dear" (0 spring, 1 summer, 2 autumn, 3 winter).
static var FEEDS := {
	"maize": {"name": "Maize", "base": 12.0, "swing": 0.07, "dear": 1, "text": "Energy. The base of most pig feed."},
	"wheat": {"name": "Wheat", "base": 12.6, "swing": 0.07, "dear": 0, "text": "Energy too, and it can take the place of maize."},
	"soy": {"name": "Soybean meal", "base": 24.0, "swing": 0.03, "dear": 0, "text": "Protein for muscle. It comes by ship, so its price jumps the most."},
	"bran": {"name": "Wheat bran", "base": 7.0, "swing": 0.03, "dear": 0, "text": "Cheap filling with little energy."},
	"potato": {"name": "Sweet potato", "base": 7.6, "swing": 0.12, "dear": 1, "text": "From farmers nearby. The old pig feed of southern China."},
	"ricebran": {"name": "Rice bran", "base": 7.2, "swing": 0.05, "dear": 1, "text": "From the rice mill next door."},
	"acorn": {"name": "Acorns", "base": 9.0, "swing": 0.0, "dear": 0, "text": "Only in autumn and winter. The feed behind Spain's most famous hams."},
	"scraps": {"name": "Kitchen scraps", "base": 5.0, "swing": 0.0, "dear": 0, "text": "Against the law in China, because pork in them can carry African swine fever."},
}
## What goes into a sack, and what the additives cost.
static var RECIPES := {
	"cheap": {"name": "Cheap", "grain": 0.55, "soy": 0.10, "bran": 0.35, "extra": 0.0, "risk": 1.10, "smell": -0.05},
	"balanced": {"name": "Balanced", "grain": 0.66, "soy": 0.20, "bran": 0.14, "extra": 0.36, "risk": 1.0, "smell": 0.0},
	"fast": {"name": "Rich", "grain": 0.64, "soy": 0.36, "bran": 0.0, "extra": 1.6, "risk": 0.97, "smell": 0.12},
}
const RECIPE_ORDER := ["cheap", "balanced", "fast"]
## Growth with each recipe, by age. Young pigs need the most protein, and heavy ones can do with far less.
const AGES := ["young", "grow", "finish", "mothers"]
const GROWTH := {
	"young": {"cheap": 0.84, "balanced": 1.0, "fast": 1.15}, "grow": {"cheap": 0.90, "balanced": 1.0, "fast": 1.08},
	"finish": {"cheap": 0.98, "balanced": 1.0, "fast": 1.02}, "mothers": {"cheap": 0.94, "balanced": 1.0, "fast": 1.04},
}
const LITTER := {"cheap": 0.94, "balanced": 1.0, "fast": 1.02}
static var AGE := {"young": {"name": "Young pigs, to 30 kg", "short": "young pigs"}, "grow": {"name": "Growing pigs, to 60 kg", "short": "growing pigs"}, "finish": {"name": "Heavy pigs, from 60 kg", "short": "heavy pigs"}, "mothers": {"name": "Mothers and fathers", "short": "mothers and fathers"}}
static var RECIPE_TEXT := {
	"young": {"cheap": "Too little protein. They grow 16% slower.", "balanced": "Plain and steady.", "fast": "15% faster, and they eat little, so it often pays. A little more oedema disease after weaning."},
	"grow": {"cheap": "10% slower.", "balanced": "Plain and steady.", "fast": "8% faster. It pays while pork is dear and soybean meal is not."},
	"finish": {"cheap": "Hardly slower, and much cheaper. Lean breeds get a little fatter.", "balanced": "Plain and steady.", "fast": "2% faster. Most of the protein ends up in the muck."},
	"mothers": {"cheap": "Smaller litters, and less milk.", "balanced": "Plain and steady.", "fast": "A little more milk, and slightly bigger litters."},
}
## Feed from nearby takes the place of a third of the grain and bran. "slow": what other breeds lose in growth. "meat": what buyers pay more for breeds it suits.
const LOCAL_SHARE := 0.33
const LOCAL := {"potato": {"slow": 0.06, "meat": 0.04}, "ricebran": {"slow": 0.05, "meat": 0.03}, "acorn": {"slow": 0.07, "meat": 0.08}}
const FAT := 0.008               # what buyers take off for a lean breed fattened on the cheap recipe
## News moves a price after a short warning, and wears off again. [ingredient, times, text]
static var FEED_NEWS := [
	["soy", 1.38, "Radio: ships with soybeans are held up. Soybean meal will soon cost far more."],
	["soy", 0.74, "Radio: a record soybean harvest. Soybean meal is getting cheaper."],
	["maize", 1.30, "Radio: a drought in the north. Maize will soon cost more."],
	["maize", 0.78, "Radio: a very good maize harvest. Maize is getting cheaper."],
	["wheat", 1.26, "Radio: rain has spoiled much of the wheat. Wheat will soon cost more."],
	["wheat", 0.76, "Radio: old wheat stocks are being sold. Wheat is getting cheaper."],
	["bran", 0.70, "Radio: the flour mills have too much bran. Bran is getting cheaper."],
]
const NEWS_GAP := [150.0, 260.0]
const NEWS_RUN := {"lead": 24.0, "ramp": 30.0, "hold": [90.0, 170.0]}
const DEAL := {"fee": 0.02, "days": 90.0, "over": 0.10}      # a fixed price: what it costs, how long it holds, and what unused sacks cost
const DAMP := {"keep": 60.0, "rot": 0.0014, "wet": 2.2}       # days of feed that stay dry in a plain store, what goes mouldy a second, and how much worse rain makes it
const MILL := {"cost": 2400, "save": 0.09, "herd": 50}
const SCRAPS := {"n": 40, "price": 4.5, "gap": [520.0, 900.0], "first": 640.0, "stay": 30.0, "grow": 0.93, "fever": 0.12, "found": 0.22, "pigs": 14}
