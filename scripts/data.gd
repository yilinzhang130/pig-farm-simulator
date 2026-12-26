extends RefCounted
## Every number and name that shapes the game. Balance changes happen here, not in the rules.

## Real seconds that one day of pig biology takes. 170 days from birth to market is about 14 minutes.
const DAY := 5.0
const GESTATION := 114.0
const FARROWING := 6.0
const WEAN := 21.0
const RECOVER := 5.0
const PRIME := 185.0
const MAX_AGE := 260.0
const GROWTH := [[0.0, 1.4], [21.0, 6.5], [70.0, 30.0], [120.0, 70.0], [185.0, 125.0], [230.0, 152.0], [260.0, 165.0]]
const READY_KG := 105.0
const HEAVY_KG := 145.0

## Land: W by H tiles to build on, then LANE rows of road in front.
const W := 30
const H := 20
const LANE := 3
const TRUCK_STOP := Vector2(23.5, 21.6)
const CHEST := Vector2(1.5, 20.6)

const BREED_ORDER := ["meishan", "jinhua", "min", "ningxiang", "tongcheng", "rongchang", "laiwu", "luchuan", "tibetan", "bama",
	"large_white", "berkshire", "tamworth", "spots", "saddleback", "landrace", "pietrain", "iberian", "mangalica", "duroc", "hampshire", "mong_cai", "potbelly", "kunekune"]
## Where breeds come from, for the tabs in the menus.
static var LANDS := [["china", "China"], ["britain", "Britain"], ["europe", "Europe"], ["far", "Other lands"]]
## Sources: Oklahoma State breed pages and The Pig Site (Meishan, Jinhua), phys.org (Min cold resistance),
## Michigan State E3108 (Large White, Landrace, Duroc), ILRI (Min litters of 11.0 to 11.9).
## "heat" and "cold" move the comfortable range in degrees. Min cold resistance is sourced. A tropical trial put Large White
## ahead of Landrace and Duroc in heat. The Meishan, Jinhua and Landrace shifts, and Min growth, are estimates.
## The 18 breeds added on 25 December 2026, and what each source says:
##   Ningxiang: litters of 11.5, lard, silvery collar (The Pig Site), roughage tolerance (MDPI). Tongcheng: litters of 8.5 to 11.3 (Cambridge),
##   resists PRRS (PMC5535966). Rongchang: white, black eye patches, good bristle, litters of 8 to 9 (GB/T 7223-2008). Laiwu: 10 to 13% fat in the
##   muscle (PMC7054625). Luchuan: 79 kg adults, litters of 12.5, black and white (Chinese Wikipedia). Tibetan: 25 kg at a year, litters of 5 to 6,
##   pasture all year, ill suited to barns (The Pig Site, ILRI). Bama: 45 kg adults. Mong Cai: 60 kg at 12 months, litters of 12, poor feed, the
##   usual mother of crosses (The Pig Site). Pot-bellied: about 50 kg, sold as pets (Oklahoma State). Berkshire: daily gain between Yorkshire and
##   Duroc, marbled (Michigan State E3108). Tamworth: 50% longer to grow (Slow Food), litters of 7.8 (RBST), milky mothers (The Pig Site).
##   Old Spots: orchard fruit, docile, good mothers (Livestock Conservancy). Saddleback: litters of 10, docile, fine mothers (RBST). Pietrain:
##   very lean, stress gene (The Pig Site). Hampshire: lean terminal sire. Iberian: slower, fewer piglets (Cambridge), acorn hams (The Pig Site).
##   Mangalica: litters of 5 to 7, about 10 kg a month, woolly, cold-hardy. Kunekune: lives on grass, 54 to 136 kg (National Zoo).
## Every new "heat", "cold", "hardy" and "meat" number, the size of each strength, and the litters of Laiwu, Bama and pot-bellied pigs are estimates.
## "size" makes a small breed: it weighs, eats, earns and takes up less. "gift" is the breed's own strength; a cross has half of each parent's.
## "dear" breeds get a better price on contracts too, because buyers know what the meat is worth.
static var BREEDS := {
	"meishan": {"name": "Meishan", "local": true, "from": "china", "home": "Shanghai, China", "brand": "Three Wells", "gift": {"rest": 0.5}, "growth": 0.80, "eat": 0.80, "litter": 1.60, "meat": 1.10, "hardy": 1.35, "heat": 2.0, "cold": 0.0, "note": "Huge litters and tough, but slow and fatty", "perk": "Super mothers: ready for the next litter in half the time"},
	"jinhua": {"name": "Jinhua", "local": true, "from": "china", "home": "Zhejiang, China", "brand": "Golden Leg", "gift": {"floor": 1.0, "ham": 1.0}, "growth": 0.76, "eat": 0.72, "litter": 1.20, "meat": 1.40, "hardy": 1.10, "heat": 2.0, "cold": 0.0, "note": "Famous ham pig. Top price, slow to grow", "perk": "Ham makers always pay a good price, even when pork is cheap"},
	"min": {"name": "Min", "local": true, "from": "china", "home": "Northeast China", "brand": "North Wind", "growth": 0.86, "eat": 0.84, "litter": 1.15, "meat": 1.14, "hardy": 2.10, "heat": -1.0, "cold": -20.0, "note": "Shaggy northern pig, hard to make ill", "perk": "Needs no heating and hardly ever falls ill"},
	"large_white": {"name": "Large White", "local": false, "from": "britain", "home": "Yorkshire, England", "brand": "Green Valley", "place": 0.8, "growth": 1.05, "eat": 1.00, "litter": 1.08, "meat": 1.00, "hardy": 0.95, "heat": 1.0, "cold": 0.0, "note": "Good at everything, best at nothing", "perk": "Calm in a crowd: a pen holds a quarter more of them"},
	"landrace": {"name": "Landrace", "local": false, "from": "europe", "home": "Denmark", "brand": "Long Meadow", "gift": {"tech": 0.2}, "growth": 1.06, "eat": 0.98, "litter": 1.28, "meat": 1.05, "hardy": 0.70, "heat": -1.0, "cold": 3.0, "note": "Long body and big litters, but delicate", "perk": "Grows 20% faster in a modern barn or with climate control"},
	"duroc": {"name": "Duroc", "local": false, "from": "far", "home": "United States", "brand": "Red Barn", "gift": {"sire_growth": 0.10}, "growth": 1.30, "eat": 1.14, "litter": 0.80, "meat": 1.10, "hardy": 1.02, "heat": 0.0, "cold": 0.0, "note": "Grows fastest, smaller litters", "perk": "Piglets with a Duroc father grow 10% faster"},
	"ningxiang": {"name": "Ningxiang", "local": true, "from": "china", "home": "Hunan, China", "brand": "Silver Collar", "gift": {"rough": 1.0}, "dear": true, "growth": 0.80, "eat": 0.80, "litter": 1.15, "meat": 1.25, "hardy": 1.15, "heat": 2.0, "cold": 0.0, "note": "Black and white lard pig that eats almost anything", "perk": "Grows at full speed on the cheapest feed"},
	"tongcheng": {"name": "Tongcheng", "local": true, "from": "china", "home": "Hubei, China", "brand": "Tea Hill", "gift": {"prrs": 0.8}, "growth": 0.84, "eat": 0.84, "litter": 1.13, "meat": 1.20, "hardy": 1.30, "heat": 2.0, "cold": 0.0, "note": "Good mothers and fine meat, but not a fast grower", "perk": "Hardly ever catches blue ear disease"},
	"rongchang": {"name": "Rongchang", "local": true, "from": "china", "home": "Chongqing, China", "brand": "Panda Eye", "gift": {"bristle": 18.0}, "growth": 0.82, "eat": 0.82, "litter": 0.95, "meat": 1.18, "hardy": 1.15, "heat": 2.0, "cold": 0.0, "note": "White pig with black patches round the eyes", "perk": "Its bristles make fine brushes, and bring in extra money with every pig"},
	"laiwu": {"name": "Laiwu", "local": true, "from": "china", "home": "Shandong, China", "brand": "Snowflake", "gift": {"marble": 0.2}, "dear": true, "growth": 0.74, "eat": 0.80, "litter": 1.10, "meat": 1.45, "hardy": 1.25, "heat": 0.0, "cold": -6.0, "note": "Black pig, known for very marbled pork", "perk": "In your own factory its meat sells for 20% more"},
	"luchuan": {"name": "Luchuan", "local": true, "from": "china", "home": "Guangxi, China", "brand": "Round Belly", "size": 0.68, "dear": true, "growth": 0.90, "eat": 0.85, "litter": 1.25, "meat": 1.38, "hardy": 1.15, "heat": 5.0, "cold": 3.0, "note": "Small, short-legged and round, with big litters", "perk": "Small, and at home in the heat: a pen holds 30% more of them"},
	"tibetan": {"name": "Tibetan", "local": true, "from": "china", "home": "Tibetan Plateau", "brand": "High Pasture", "size": 0.42, "gift": {"open": 0.25}, "dear": true, "growth": 0.74, "eat": 0.85, "litter": 0.66, "meat": 2.15, "hardy": 1.60, "heat": -3.0, "cold": -16.0, "note": "Small mountain pig. Tiny litters, but very dear meat", "perk": "Born to roam: grows 25% faster in an open pen than in a barn"},
	"bama": {"name": "Bama", "local": true, "from": "china", "home": "Guangxi, China", "brand": "Little Sweet", "size": 0.36, "dear": true, "growth": 1.12, "eat": 0.80, "litter": 0.95, "meat": 1.95, "hardy": 1.25, "heat": 5.0, "cold": 3.0, "note": "Tiny pig with thin skin, sold whole for roasting", "perk": "The smallest of all: a pen holds twice as many"},
	"berkshire": {"name": "Berkshire", "local": false, "from": "britain", "home": "Berkshire, England", "brand": "Black Label", "gift": {"deal": 0.12}, "growth": 1.03, "eat": 1.05, "litter": 0.90, "meat": 1.18, "hardy": 1.05, "heat": 0.0, "cold": -2.0, "note": "Black pig with white feet and marbled pork", "perk": "Buyers pay 12% more on every contract"},
	"tamworth": {"name": "Tamworth", "local": false, "from": "britain", "home": "Staffordshire, England", "brand": "Red Ribbon", "gift": {"milk": 0.3}, "dear": true, "growth": 0.74, "eat": 0.85, "litter": 0.80, "meat": 1.38, "hardy": 1.50, "heat": 2.0, "cold": -10.0, "note": "Golden red, hardy and slow. The old bacon pig", "perk": "Milky mothers: piglets grow 30% faster until they move out"},
	"spots": {"name": "Old Spots", "local": false, "from": "britain", "home": "Gloucestershire, England", "brand": "Old Orchard", "gift": {"orchard": 0.5}, "dear": true, "growth": 0.86, "eat": 1.00, "litter": 0.95, "meat": 1.28, "hardy": 1.30, "heat": 1.0, "cold": -4.0, "note": "The orchard pig: white, spotted and gentle", "perk": "Eats half as much of your feed in autumn, when fruit falls from the trees"},
	"saddleback": {"name": "Saddleback", "local": false, "from": "britain", "home": "Southern England", "brand": "White Belt", "gift": {"careful": 0.8, "calm": 1.0}, "growth": 0.95, "eat": 0.98, "litter": 1.00, "meat": 1.14, "hardy": 1.40, "heat": 0.0, "cold": -5.0, "note": "Black with a white belt. Gentle, and at home outdoors", "perk": "Careful mothers hardly ever lose a piglet, and the herd never runs away"},
	"pietrain": {"name": "Pietrain", "local": false, "from": "europe", "home": "Belgium", "brand": "Strong Back", "gift": {"sire_meat": 0.08}, "growth": 0.99, "eat": 0.92, "litter": 0.98, "meat": 1.22, "hardy": 0.80, "heat": -2.0, "cold": 2.0, "note": "Spotted and full of muscle, but easily stressed", "perk": "Piglets with a Pietrain father are worth 8% more"},
	"iberian": {"name": "Iberian", "local": false, "from": "europe", "home": "Spain", "brand": "Black Hoof", "gift": {"joy": 0.5, "ham": 1.0}, "dear": true, "growth": 0.78, "eat": 1.00, "litter": 0.78, "meat": 1.68, "hardy": 1.25, "heat": 5.0, "cold": 2.0, "note": "Dark, long-legged ham pig. Slow, with small litters", "perk": "The happier it is, the better its price: up to 25% more"},
	"mangalica": {"name": "Mangalica", "local": false, "from": "europe", "home": "Hungary", "brand": "Golden Curl", "gift": {"lard": 1.0}, "dear": true, "growth": 0.78, "eat": 1.00, "litter": 0.66, "meat": 1.70, "hardy": 1.70, "heat": -2.0, "cold": -22.0, "note": "Curly-haired lard pig. Tough, with very small litters", "perk": "Never too heavy: the fatter it gets, the better the price of a kilo"},
	"hampshire": {"name": "Hampshire", "local": false, "from": "far", "home": "United States", "brand": "Lean Mile", "gift": {"sire_eat": -0.10}, "growth": 1.14, "eat": 0.95, "litter": 0.95, "meat": 1.06, "hardy": 1.12, "heat": 0.0, "cold": 0.0, "note": "Black with a white belt. Lean, lively and hardy", "perk": "Piglets with a Hampshire father eat 10% less"},
	"mong_cai": {"name": "Mong Cai", "local": false, "from": "far", "home": "Vietnam", "brand": "River Bend", "size": 0.62, "gift": {"hybrid": 0.12, "rough": 0.5}, "dear": true, "growth": 0.86, "eat": 0.76, "litter": 1.25, "meat": 1.25, "hardy": 1.30, "heat": 5.0, "cold": 3.0, "note": "Vietnam's favourite mother pig. Lives well on poor feed", "perk": "Crossed with another breed, its piglets grow 12% faster"},
	"potbelly": {"name": "Pot-bellied", "local": false, "from": "far", "home": "Vietnam", "brand": "Best Friend", "size": 0.45, "gift": {"steady": 1.0}, "dear": true, "growth": 0.90, "eat": 0.72, "litter": 0.75, "meat": 2.10, "hardy": 1.20, "heat": 4.0, "cold": 2.0, "note": "Small, black and friendly. Many are sold as pets", "perk": "Sold as pets, so a pork crash never touches the price"},
	"kunekune": {"name": "Kunekune", "local": false, "from": "far", "home": "New Zealand", "brand": "Grass Hill", "size": 0.70, "gift": {"graze": 0.6}, "dear": true, "growth": 0.78, "eat": 0.80, "litter": 0.85, "meat": 1.70, "hardy": 1.30, "heat": 2.0, "cold": -4.0, "note": "Round, woolly and very gentle. Lives on grass", "perk": "Grazes: needs 60% less feed in an open pen, and 25% less in a barn"},
}
## A plan for each breed: what to build, in what order, and why. The Plan menu turns it into a checklist.
static var PLANS := {
	"meishan": {"level": "Easy start", "name": "The nursery farm", "idea": "Meishan mothers raise the biggest litters, so mothers are your engine. Give them Duroc fathers and the piglets grow fast too.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["barn", "line"], "vet": false, "sell": "Sign supermarket contracts. You will have the numbers for them."},
	"jinhua": {"level": "Easy start", "name": "The ham farm", "idea": "Jinhua pigs grow slowly, but ham makers always pay well. Stay small, keep the pigs happy and never worry about the pork price.", "father": "jinhua", "pens": 4, "size": [5, 4], "mothers": 4, "gear": [["mother", "lamp"], ["grow", "ball"], ["grow", "fan"]], "tech": ["genes", "robot"], "vet": false, "sell": "Sign ham contracts whenever one appears."},
	"min": {"level": "Easy start", "name": "The outdoor farm", "idea": "Min pigs shrug off winter and illness. Skip stoves, vaccines and the vet room, and spend the savings on more pens.", "father": "duroc", "pens": 5, "size": [4, 4], "mothers": 5, "gear": [["grow", "fan"], ["grow", "shower"]], "tech": ["robot", "line"], "vet": false, "sell": "Sell to the ham house and the market."},
	"large_white": {"level": "Medium", "name": "The big barn farm", "idea": "Large Whites stay calm in a crowd. Build a few big pens, fill them up, then turn them into modern barns.", "father": "duroc", "pens": 3, "size": [6, 5], "mothers": 6, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["barn", "line", "robot"], "vet": false, "sell": "Sign big contracts with supermarkets and exporters."},
	"landrace": {"level": "Harder", "name": "The high-tech farm", "idea": "Landrace grow 20% faster in a modern barn, but fall ill easily. Go for technology and vaccines early.", "father": "duroc", "pens": 3, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["barn", "camera", "climate"], "vet": true, "sell": "Sign supermarket and export contracts."},
	"duroc": {"level": "Medium", "name": "The quick-sale farm", "idea": "Duroc grow fastest. Buy half-grown pigs, sell them soon after and repeat. Keep only a couple of mothers.", "father": "duroc", "pens": 4, "size": [5, 4], "mothers": 3, "gear": [["grow", "fan"], ["grow", "latch"]], "tech": ["line", "forecast"], "vet": false, "sell": "Take short contracts with the butcher. You can always fill them in time."},
	"ningxiang": {"level": "Easy start", "name": "The thrifty farm", "idea": "Feed is your biggest cost, and Ningxiang do well on the cheapest there is. Choose the cheap recipe in Feed, and add sweet potato.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "robot"], "vet": false, "sell": "Sign ham contracts, and sell the rest at the market."},
	"tongcheng": {"level": "Easy start", "name": "The healthy farm", "idea": "Blue ear disease, the illness farmers fear most after swine fever, hardly touches them. Save on vaccines and raise big litters.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "barn"], "vet": false, "sell": "Sign ham and supermarket contracts."},
	"rongchang": {"level": "Easy start", "name": "The brush farm", "idea": "Every pig you sell brings bristle money too, whatever pork costs. Many pigs, sold often, suit you best.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "robot"], "vet": false, "sell": "Sell a few pigs every few minutes. Do not wait for the perfect price."},
	"laiwu": {"level": "Medium", "name": "The marbled pork farm", "idea": "Laiwu grow slowly, but cooks pay well for the marbling. Aim for your own meat factory, where they earn 20% more.", "father": "laiwu", "pens": 4, "size": [5, 4], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "ball"]], "tech": ["genes", "robot"], "vet": false, "sell": "Sign ham and restaurant contracts."},
	"luchuan": {"level": "Easy start", "name": "The little pig farm", "idea": "Luchuan are small and have big litters, so a modest farm holds a big herd. Heat does not bother them. Winter does.", "father": "luchuan", "pens": 4, "size": [5, 4], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "stove"]], "tech": ["line", "robot"], "vet": false, "sell": "Sell to restaurants that love old breeds."},
	"tibetan": {"level": "Harder", "name": "The mountain farm", "idea": "Tibetan pigs want space and fresh air. Build many simple pens, never closed barns, and keep plenty of mothers.", "father": "duroc", "pens": 6, "size": [4, 4], "mothers": 7, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["robot", "line"], "vet": false, "sell": "Restaurants pay the most by far. Sign with them first."},
	"bama": {"level": "Medium", "name": "The tiny pig farm", "idea": "Small pens hold big groups, and Bama are ready early. Keep plenty of mothers to fill the places.", "father": "bama", "pens": 4, "size": [4, 4], "mothers": 6, "gear": [["mother", "lamp"], ["grow", "stove"]], "tech": ["line", "robot"], "vet": false, "sell": "Sell often, in big groups."},
	"berkshire": {"level": "Medium", "name": "The contract farm", "idea": "Contracts pay you 12% more than anyone else, so plan everything around them. Keep a manager in the office to sign them.", "father": "berkshire", "pens": 4, "size": [5, 5], "mothers": 6, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "barn"], "vet": false, "sell": "Never be without a signed contract."},
	"tamworth": {"level": "Harder", "name": "The bacon farm", "idea": "Tamworths take their time but never mind the weather. Start your litters early and let the milky mothers do the work.", "father": "duroc", "pens": 4, "size": [5, 4], "mothers": 6, "gear": [["grow", "fan"], ["grow", "ball"]], "tech": ["genes", "robot"], "vet": false, "sell": "Sign restaurant contracts. Later, make your own bacon."},
	"spots": {"level": "Medium", "name": "The orchard farm", "idea": "Autumn is your season: fruit under the trees halves the feed bill. Have your pens full by then.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "robot"], "vet": false, "sell": "Raise as many pigs as you can through autumn, and sell at the winter festivals."},
	"saddleback": {"level": "Easy start", "name": "The gentle farm", "idea": "Nearly every piglet lives, and no pig ever runs away. A calm farm with little to go wrong.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["grow", "fan"]], "tech": ["line", "barn"], "vet": false, "sell": "Sign supermarket contracts."},
	"pietrain": {"level": "Medium", "name": "The muscle farm", "idea": "Pietrain suffer from heat and stress. Keep them cool, protect them well, and use Pietrain fathers for every mother.", "father": "pietrain", "pens": 3, "size": [5, 5], "mothers": 6, "gear": [["grow", "fan"], ["grow", "shower"]], "tech": ["barn", "climate"], "vet": true, "sell": "Exporters want lean pigs like yours."},
	"iberian": {"level": "Harder", "name": "The happy ham farm", "idea": "A happy Iberian is worth up to 25% more. Give them roomy pens, straw and a ball, and never crowd them.", "father": "duroc", "pens": 5, "size": [5, 5], "mothers": 6, "gear": [["grow", "ball"], ["grow", "straw"]], "tech": ["genes", "robot"], "vet": false, "sell": "Sign restaurant contracts. Later, age your own hams."},
	"mangalica": {"level": "Harder", "name": "The lard farm", "idea": "Let them grow heavy: past 115 kg every kilo gets dearer. Use Duroc fathers for bigger, faster litters.", "father": "duroc", "pens": 5, "size": [5, 5], "mothers": 7, "gear": [["grow", "ball"], ["grow", "fan"]], "tech": ["genes", "line"], "vet": false, "sell": "Wait until they weigh about 140 kg."},
	"hampshire": {"level": "Medium", "name": "The lean farm", "idea": "Hampshire fathers save a tenth of the feed of every piglet. Good growth and a small feed bill make a safe farm.", "father": "hampshire", "pens": 4, "size": [5, 5], "mothers": 5, "gear": [["mother", "lamp"], ["grow", "fan"]], "tech": ["line", "barn"], "vet": false, "sell": "Sign supermarket and export contracts."},
	"mong_cai": {"level": "Easy start", "name": "The crossing farm", "idea": "Mong Cai mothers are small, cheap to feed and have big litters. Cross them with Duroc and the piglets grow fast and large.", "father": "duroc", "pens": 4, "size": [5, 5], "mothers": 6, "gear": [["mother", "lamp"], ["grow", "stove"]], "tech": ["line", "barn"], "vet": false, "sell": "Sell the crosses at the market and to supermarkets."},
	"potbelly": {"level": "Harder", "name": "The pet farm", "idea": "People buy these for their gardens, not for dinner. The price hardly moves, so sell whenever pigs are ready.", "father": "potbelly", "pens": 4, "size": [4, 4], "mothers": 7, "gear": [["mother", "lamp"], ["grow", "stove"]], "tech": ["line", "robot"], "vet": false, "sell": "Sell all year round. Never wait for the pork price."},
	"kunekune": {"level": "Harder", "name": "The meadow farm", "idea": "Kunekune live mostly on grass, so your feed bill is tiny. Build many open pens and take it slowly.", "father": "kunekune", "pens": 5, "size": [5, 4], "mothers": 6, "gear": [["mother", "lamp"], ["grow", "ball"]], "tech": ["robot", "genes"], "vet": false, "sell": "Sell to restaurants that love old breeds."},
}
static var TRAITS := [["growth", "Growth"], ["litter", "Litter size"], ["meat", "Meat price"], ["hardy", "Hardiness"], ["eat", "Appetite"]]

const PRICE_YOUNG := 48
const PRICE_HALF := 112
const PRICE_MOTHER := 420
const PRICE_FATHER := 330
const IMPORT := 1.35
const MATE_PRICE := 45
const STAR := 3.2
const STAR_GAIN := 1.07

const ROOM_ORDER := ["breed", "farrow", "nursery", "finish", "grow", "mother", "boar", "feed", "vet", "surgery", "quarantine", "staff", "office", "biogas"]
static var ROOMS := {
	"breed": {"name": "Breeding barn", "min": Vector2i(5, 5), "base": 600, "tile": 40, "tech": "works", "text": "Mothers live here together while they are expecting. A whole group is mated on the same day, so they all give birth in the same week."},
	"farrow": {"name": "Birth barn", "min": Vector2i(5, 4), "base": 700, "tile": 55, "tech": "works", "text": "Each mother has her own place with a heat lamp. A group moves in together, gives birth, and moves out together after 21 days."},
	"nursery": {"name": "Nursery barn", "min": Vector2i(5, 4), "base": 600, "tile": 45, "tech": "works", "text": "Piglets grow here from 6 to 30 kg, warm and out of reach of older pigs."},
	"finish": {"name": "Finishing barn", "min": Vector2i(6, 5), "base": 700, "tile": 45, "tech": "works", "text": "One group grows here from 30 kg to market weight. It empties all at once and is washed for the next."},
	"grow": {"name": "Growing pen", "min": Vector2i(4, 4), "base": 120, "tile": 20, "text": "Pigs live here from weaning to market. Bigger pens hold more pigs."},
	"mother": {"name": "Mother pen", "min": Vector2i(3, 3), "base": 160, "tile": 24, "text": "A quiet home for one mother and her litter."},
	"boar": {"name": "Father pen", "min": Vector2i(3, 3), "base": 140, "tile": 22, "text": "Keeps one male. His matings are free."},
	"feed": {"name": "Feed store", "min": Vector2i(3, 3), "base": 180, "tile": 20, "text": "Holds 12 sacks per tile. Helpers load their carts here."},
	"vet": {"name": "Vet room", "min": Vector2i(3, 3), "base": 700, "tile": 55, "text": "Faster cures, and cold storage for the better vaccines."},
	"surgery": {"name": "Surgery room", "min": Vector2i(4, 3), "base": 1100, "tile": 50, "text": "A clean table, good light and a place to recover. Operations go wrong about half as often here as in a pen."},
	"quarantine": {"name": "Quarantine pen", "min": Vector2i(3, 3), "base": 240, "tile": 24, "text": "New pigs wait here for 14 days, so anything they carry shows before they meet the others. With one, you can buy pigs even while the gate is closed."},
	"staff": {"name": "Tea room", "min": Vector2i(3, 3), "base": 260, "tile": 30, "text": "Tired helpers recover here three times faster."},
	"office": {"name": "Farm office", "min": Vector2i(4, 3), "base": 700, "tile": 45, "text": "Opens up Technology. A manager here sells at a good price, signs contracts and keeps the pens full."},
	"biogas": {"name": "Biogas plant", "min": Vector2i(4, 4), "base": 900, "tile": 60, "tech": "biogas", "text": "Turns muck into power. Every pile cleaned earns $4."},
}
const ITEM_ORDER := ["fan", "shower", "stove", "straw", "lamp", "latch", "ball", "climate", "line", "robot", "plant"]
static var ITEMS := {
	"lamp": {"name": "Heat lamp", "cost": 140, "rooms": ["mother"], "text": "Keeps newborn piglets warm. Far fewer are lost."},
	"fan": {"name": "Big fan", "cost": 130, "rooms": ["grow", "mother", "boar"], "text": "Takes 8 degrees off a hot pen."},
	"stove": {"name": "Stove", "cost": 150, "rooms": ["grow", "mother", "boar"], "text": "Adds 10 degrees to a cold pen."},
	"latch": {"name": "Pig-proof latch", "cost": 70, "rooms": ["grow", "boar"], "text": "Gates last three times longer, and escape artists cannot open them."},
	"straw": {"name": "Straw bed", "cost": 90, "rooms": ["mother", "grow", "boar"], "text": "Pigs rest better, and the pen is 4 degrees warmer in the cold."},
	"ball": {"name": "Play ball", "cost": 70, "rooms": ["grow", "mother", "boar", "breed", "nursery", "finish"], "text": "A happy pig grows a little faster."},
	"shower": {"name": "Mud shower", "cost": 240, "rooms": ["grow", "mother", "boar"], "text": "Pigs love it. Takes 6 degrees off a hot pen, and the floor stays cleaner."},
	"climate": {"name": "Climate control", "cost": 650, "rooms": ["grow", "mother", "boar"], "tech": "climate", "text": "Keeps the pen comfortable all year, whatever the weather."},
	"line": {"name": "Feeding line", "cost": 420, "rooms": ["grow", "mother", "boar"], "tech": "line", "text": "Fills the trough from the feed store by itself."},
	"robot": {"name": "Cleaning robot", "cost": 560, "rooms": ["grow", "mother", "boar"], "tech": "robot", "text": "Drives around the pen and clears the muck by itself."},
	"plant": {"name": "Potted bamboo", "cost": 30, "rooms": ["vet", "staff", "feed"], "text": "Cheers up helpers who walk past."},
}

## Better versions of a room. Pigs and gear stay inside while you upgrade.
static var LEVELS := {
	"grow": [
		{"name": "Modern barn", "base": 300, "tile": 45, "tech": "barn", "text": "Holds a third more pigs, stays cleaner, and keeps out half of the heat and cold."},
		{"name": "Smart barn", "base": 900, "tile": 110, "tech": "smart", "text": "Holds 70% more pigs than a pen. Feeds, cleans and sets the temperature by itself."}],
	"mother": [
		{"name": "Birthing suite", "base": 250, "tile": 35, "tech": "barn", "text": "Warm floors. Bigger litters, and far fewer newborns are lost."},
		{"name": "Smart nursery", "base": 700, "tile": 90, "tech": "smart", "text": "Helps every birth, feeds, cleans and sets the temperature by itself."}],
	"finish": [
		{"name": "Slatted finishing barn", "base": 250, "tile": 18, "tech": "", "text": "Muck falls through the floor. Holds 15% more pigs, stays cleaner, and is washed in half the time."},
		{"name": "Smart finishing barn", "base": 700, "tile": 38, "tech": "scale", "text": "Holds 30% more pigs than a plain barn, and they grow 6% faster. Cameras, cool air and feeders work together."}],
	"nursery": [
		{"name": "Warm-floor nursery", "base": 250, "tile": 18, "tech": "", "text": "Piglets lie on a warm, dry floor. Holds 15% more, stays cleaner, and is washed in half the time."},
		{"name": "Smart nursery barn", "base": 650, "tile": 38, "tech": "feedai", "text": "Holds 30% more piglets than a plain nursery, and they grow 6% faster."}],
	"breed": [
		{"name": "Slatted breeding barn", "base": 250, "tile": 18, "tech": "", "text": "Holds 15% more mothers, stays cleaner, and is washed in half the time."},
		{"name": "Smart breeding barn", "base": 650, "tile": 35, "tech": "camera", "text": "Holds 30% more mothers than a plain barn. Cameras see how each of them is doing."}],
	"farrow": [
		{"name": "Warm-floor birth barn", "base": 300, "tile": 20, "tech": "", "text": "A warm floor for the piglets, a cool one for the mother. More newborns live, and they grow 8% faster."},
		{"name": "Smart birth barn", "base": 700, "tile": 40, "tech": "ears", "text": "Hears when a mother starts and when a piglet is stuck, and helps every birth by itself."}],
	"feed": [{"name": "Feed silo", "base": 400, "tile": 40, "tech": "", "text": "Holds two and a half times more, and bulk feed costs 8% less."}],
	"vet": [{"name": "Animal clinic", "base": 700, "tile": 60, "tech": "camera", "text": "Vaccines cost a third less, and cures are twice as fast."}],
	"office": [{"name": "Control room", "base": 900, "tile": 60, "tech": "", "text": "Screens for every barn. Your team works 5% faster, and new technology takes a quarter less time."}],
	"staff": [{"name": "Staff house", "base": 500, "tile": 45, "tech": "", "text": "Everyone works 12% faster and tires more slowly."}],
}
## Bought once at the farm office. "mins" is how long it takes.
const TECH_ORDER := ["works", "ears", "camera", "scale", "rover", "feedai", "pilot", "carver", "eye", "forecast", "genes", "embryo", "biogas", "line", "climate", "robot", "barn", "smart"]
const AI := ["ears", "camera", "scale", "rover", "feedai", "pilot"]
const TECH_VILLAGE := ["line", "climate", "robot", "barn", "smart"]
static var TECH := {
	"works": {"name": "Industrial barns", "cost": 2500, "mins": 2.5, "needs": [], "text": "Lets you build breeding, birth, nursery and finishing barns. Pigs move through them as groups, and every barn is washed in between."},
	"ears": {"name": "Cough microphones", "cost": 1500, "mins": 2.0, "needs": ["works"], "text": "AI listens in every barn, and hears blue ear disease and pneumonia days before anyone can see them."},
	"scale": {"name": "Camera scales", "cost": 1800, "mins": 2.0, "needs": ["works"], "text": "Cameras weigh every pig from above. By eye, your team is up to 9% out, so some pigs leave too light and earn less."},
	"rover": {"name": "Inspection robots", "cost": 2800, "mins": 2.5, "needs": ["works", "camera"], "text": "A robot on a rail checks every barn day and night, so nobody has to walk the rounds."},
	"feedai": {"name": "AI feeding", "cost": 3200, "mins": 3.0, "needs": ["works", "scale"], "text": "Gives each group just what it needs. Up to 10% less feed, and pigs grow up to 5% faster."},
	"pilot": {"name": "AI farm manager", "cost": 9000, "mins": 4.0, "needs": ["ears", "camera", "scale", "feedai"], "text": "Sets the diet in every barn, picks the day to sell, and tells each helper what to do next, so they work 15% faster."},
	"forecast": {"name": "Market forecast", "cost": 500, "mins": 1.5, "needs": [], "text": "Shows where the pork price is heading over the next 8 minutes."},
	"line": {"name": "Feeding lines", "cost": 800, "mins": 2.0, "needs": [], "text": "Lets you fit a feeding line, so nobody carries feed to that pen again."},
	"climate": {"name": "Climate control", "cost": 900, "mins": 2.0, "needs": [], "text": "Lets you fit climate control, the complete answer to heat and cold."},
	"robot": {"name": "Cleaning robots", "cost": 1000, "mins": 2.5, "needs": [], "text": "Lets you fit a robot that keeps a pen clean."},
	"barn": {"name": "Modern barns", "cost": 1400, "mins": 3.0, "needs": [], "text": "Lets you turn growing pens into modern barns and mother pens into birthing suites."},
	"camera": {"name": "Health cameras", "cost": 1200, "mins": 2.5, "needs": [], "text": "Spots illness early. Pigs fall ill less often and lose health half as fast."},
	"biogas": {"name": "Biogas", "cost": 1500, "mins": 3.0, "needs": ["robot"], "text": "Lets you build a biogas plant that turns muck into money."},
	"carver": {"name": "Cutting robots", "cost": 8000, "mins": 3.5, "needs": [], "plant": true, "text": "Robots do the heavy cuts in your meat factory. The cutting room needs half the people, works 15% faster, and leaves less meat on the bone."},
	"eye": {"name": "AI meat scanner", "cost": 6500, "mins": 3.0, "needs": [], "plant": true, "text": "Cameras grade every carcass on the rail. Pale meat goes where it does no harm, so it loses 12% of its value instead of 28%."},
	"genes": {"name": "Better breeding", "cost": 2000, "mins": 3.0, "needs": [], "text": "Every piglet born grows 6% faster, and litters are 6% bigger."},
	"embryo": {"name": "Embryo transfer", "cost": 3000, "mins": 3.0, "needs": ["genes"], "text": "A course of pFSH makes your best mother release many more eggs. Ordinary mothers then carry her piglets. Needs a surgery room."},
	"smart": {"name": "Smart barns", "cost": 5000, "mins": 5.0, "needs": ["barn", "climate", "line", "robot"], "text": "The top level: barns that feed, clean and set the temperature by themselves."},
}

## ---- Business
static var DIETS := {
	"fast": {"name": "Grow fast", "growth": 1.12, "eat": 1.32, "text": "12% faster growth for a third more feed"},
	"normal": {"name": "Normal", "growth": 1.0, "eat": 1.0, "text": "Plain and steady"},
	"hold": {"name": "Hold", "growth": 0.10, "eat": 0.55, "text": "Pigs stay the same weight on half the feed, while you wait for a better price"},
}
static var PAY := {
	"low": {"name": "Tight", "wage": 0.8, "speed": 0.88, "tire": 1.25, "text": "Wages 20% lower. Everyone works slower."},
	"normal": {"name": "Fair", "wage": 1.0, "speed": 1.0, "tire": 1.0, "text": "The usual wage."},
	"high": {"name": "Generous", "wage": 1.3, "speed": 1.14, "tire": 0.7, "text": "Wages 30% higher. Everyone works faster and tires less."},
}
static var ROLES := {"": "Anything", "feed": "Feeding", "clean": "Cleaning and mending", "care": "Pig care"}
const TRAIN_COST := 160
const LOANS := [2000, 5000, 15000, 40000]
## Buyers who offer a fixed price. "rate" multiplies the usual pork price, so a pork crash cannot touch a signed contract.
const MAX_DEALS := 3
static var BUYERS := {
	"butcher": {"name": "Butcher Luo", "text": "Small orders, no fine if you miss.", "share": [0.15, 0.30], "days": [55.0, 85.0], "rate": [1.08, 1.18], "kg": 105, "rep": 0, "grade": 0, "breeds": [], "mood": 0.0, "fine": 0.0},
	"shop": {"name": "Golden Gate Supermarket", "text": "Big, steady orders.", "share": [0.45, 0.80], "days": [100.0, 150.0], "rate": [1.03, 1.10], "kg": 105, "rep": 0, "grade": 0, "breeds": [], "mood": 0.0, "fine": 0.10},
	"ham": {"name": "Jinhua Ham House", "text": "Wants local breeds for ham.", "share": [0.20, 0.45], "days": [90.0, 140.0], "rate": [1.62, 1.85], "kg": 110, "rep": 0, "grade": 0, "breeds": ["jinhua", "min", "meishan", "ningxiang", "tongcheng", "rongchang", "laiwu"], "mood": 0.0, "fine": 0.05},
	"table": {"name": "Old Breeds Kitchen", "text": "A group of restaurants that cooks rare breeds, and pays for the flavour.", "share": [0.20, 0.45], "days": [90.0, 140.0], "rate": [1.22, 1.36], "kg": 105, "rep": 0, "grade": 0, "breeds": ["laiwu", "luchuan", "tibetan", "bama", "berkshire", "tamworth", "spots", "saddleback", "iberian", "mangalica", "mong_cai", "kunekune"], "mood": 0.0, "fine": 0.05},
	"hotel": {"name": "Lotus Hotel", "text": "Pays well for happy pigs.", "share": [0.15, 0.35], "days": [70.0, 110.0], "rate": [1.28, 1.42], "kg": 105, "rep": 65, "grade": 0, "breeds": [], "mood": 0.6, "fine": 0.10},
	"export": {"name": "Harbour Export", "text": "Very big orders for lean, fast-growing breeds.", "share": [0.80, 1.30], "days": [140.0, 200.0], "rate": [1.18, 1.30], "kg": 110, "rep": 70, "grade": 1, "breeds": ["large_white", "landrace", "duroc", "pietrain", "hampshire", "berkshire"], "mood": 0.0, "fine": 0.15},
	"island": {"name": "Pearl Island Markets", "text": "Buys from across the sea, and only from farms with a clean farm certificate.", "share": [0.30, 0.55], "days": [100.0, 150.0], "rate": [1.26, 1.40], "kg": 105, "rep": 0, "grade": 0, "breeds": [], "mood": 0.0, "fine": 0.10, "permit": "safe"},
	"breeders": {"name": "Breeders' Union", "text": "A few happy, healthy pigs to breed from, at about twice the price.", "share": [0.04, 0.09], "days": [80.0, 120.0], "rate": [1.95, 2.25], "kg": 105, "rep": 0, "grade": 0, "breeds": [], "mood": 0.55, "fine": 0.0, "permit": "breeder"},
	"wedding": {"name": "Grandma Liu", "text": "Three fat pigs for a wedding.", "share": [0.02, 0.02], "days": [60.0, 60.0], "rate": [1.55, 1.70], "kg": 100, "rep": 0, "grade": 0, "breeds": [], "mood": 0.0, "fine": 0.0, "permit": "call"},
	"green": {"name": "Green Basket", "text": "Pays very well, but only buys from farms with an A from the inspector.", "share": [0.20, 0.40], "days": [80.0, 120.0], "rate": [1.45, 1.60], "kg": 105, "rep": 0, "grade": 0, "breeds": [], "mood": 0.6, "fine": 0.10, "mark": "A"},
}

const SACK_KG := 50.0
const AID_WAIT := 120.0       # seconds between rescues from the neighbour
const RESCUE := {"wait": 40.0, "rep": 1.5}      # how long a farm may be below zero before the bank steps in, and what it costs of the good name
const STANDBY := 0.2          # an empty, washed barn has its fans turned down to this share of the power (an estimate)
const CART := 10.0
const STORE_PER_TILE := 12
const MED_PRICE := 16
const DELIVERY := 9.0

## Real pig diseases (MSD and Merck Veterinary Manuals, WOAH, University of Minnesota). Causes, signs, treatment and what a vaccine covers
## follow those sources. How fast they work, and vaccines that always hold, are simplified for play.
static var ILLS := {
	"prrs": {"name": "Blue ear disease", "short": "blue ear", "drain": 0.25, "spread": 1.5, "text": "A virus, also called PRRS, that passes from pig to pig. Hard breathing, fever, and ears that can turn blue. No drug kills it, so nursing is all you can do. A vaccine helps."},
	"pneumonia": {"name": "Enzootic pneumonia", "short": "pneumonia", "drain": 0.18, "spread": 1.2, "text": "A dry cough that will not go away. It slows growth more than it kills. Crowded, stuffy pens make it worse."},
	"erysipelas": {"name": "Erysipelas", "short": "erysipelas", "drain": 0.29, "spread": 0.7, "text": "Also called diamond skin disease, for the raised red diamonds on the back and sides. Fever and sore joints. Penicillin works well when it is given early."},
	"edema": {"name": "Oedema disease", "short": "oedema", "drain": 0.38, "spread": 0.4, "text": "Strikes the strongest young pigs soon after weaning, often on rich feed. Swollen eyelids and a drunken walk. It can kill quickly, so treat it at once."},
	"dysentery": {"name": "Swine dysentery", "short": "dysentery", "drain": 0.29, "spread": 1.5, "text": "Bloody diarrhoea and weight loss. It spreads through muck and dirty boots. None of the vaccines here cover it, so clean pens are the protection."},
	"wound": {"name": "Infected wound", "short": "wound", "drain": 0.20, "spread": 0.0, "text": "Follows an operation now and then, more often in a dirty pen. Penicillin clears it up."},
	"ped": {"name": "Piglet diarrhoea", "short": "piglet diarrhoea", "drain": 0.10, "spread": 0.0, "text": "Porcine epidemic diarrhoea, a virus. Watery diarrhoea in pigs of every age. Older pigs are well within a week, but newborns dry out, and most of them die. Water with salts saves some. Close the birth barn at once."},
	"fmd": {"name": "Foot-and-mouth disease", "short": "foot-and-mouth", "drain": 0.12, "spread": 0.0, "text": "Blisters on the snout and feet. The whole pen goes lame at once and does not want to stand. There is no treatment, and the law says it must be reported. It is harmless to people."},
	"flu": {"name": "Swine flu", "short": "flu", "drain": 0.06, "spread": 0.0, "text": "Fever, a hard cough, and a whole barn lying down within days. Nearly every pig is well again after a week of rest. No drug kills the virus. They lose time, so they sell later."},
	"pcv": {"name": "Circovirus", "short": "circovirus", "drain": 0.10, "spread": 0.5, "text": "Growing pigs turn pale and thin while the others grow on. Some die, and some stay small. No drug helps. One jab as a piglet prevents nearly all of it."},
	"parvo": {"name": "Parvovirus", "short": "parvovirus", "drain": 0.0, "spread": 0.0, "text": "The mother looks well, but part of her litter is lost before birth. It mostly hits first-time mothers. There is no treatment, only a vaccine before she goes to a father."},
	"worms": {"name": "Worms and mange", "short": "worms", "drain": 0.0, "spread": 0.0, "text": "Roundworms inside, mites on the skin. Pigs scratch and rub, and up to an eighth of their growth is lost. Nobody dies, so it is easy to miss. Treat the whole pen at once."},
	"asf": {"name": "African swine fever", "short": "swine fever", "drain": 1.1, "spread": 0.0, "text": "High fever, dark red ears and belly, no appetite. Nearly every pig that catches it dies, and there is no cure. It is harmless to people. It only comes during an outbreak."},
}
## What the made-up illnesses of older saves have become.
const OLD_ILLS := {"blue": "prrs", "hiccup": "pneumonia", "disco": "erysipelas", "balloon": "edema", "stink": "dysentery", "purple": "asf"}
static var VACCINES := {
	"basic": {"name": "Basic", "cost": 6, "covers": ["prrs"], "last": 300.0, "vet": false, "text": "Blue ear disease, for 5 minutes"},
	"combined": {"name": "Combined", "cost": 14, "covers": ["prrs", "pneumonia", "erysipelas"], "last": 600.0, "vet": false, "text": "Blue ear disease, pneumonia and erysipelas, for 10 minutes"},
	"premium": {"name": "Premium", "cost": 34, "covers": ["prrs", "pneumonia", "erysipelas", "edema"], "last": 1.0e9, "vet": true, "text": "Those three and oedema disease, for life. Needs a vet room"},
}
const VACCINE_DELAY := 25.0
const VACCINE_ADVICE := {"cases": 3, "back": 600.0}      # this many ill pigs in the last ten minutes, and the next steps offer the vaccine

static var TEMPERS := {
	"greedy": {"name": "Greedy", "text": "First to the trough, last to leave"},
	"shy": {"name": "Shy", "text": "Prefers the quiet corner"},
	"lazy": {"name": "Lazy", "text": "Naps between naps"},
	"bossy": {"name": "Bossy", "text": "Thinks this is its farm"},
	"cuddly": {"name": "Cuddly", "text": "Follows anyone with a bucket"},
	"escape": {"name": "Escape artist", "text": "Is always looking at the gate"},
}
static var QUIRKS := {
	"sings": {"name": "Sings to the pigs", "text": "Pigs nearby are happier"},
	"neat": {"name": "Neat freak", "text": "Cleans much faster"},
	"dream": {"name": "Daydreamer", "text": "Sometimes stops to look at clouds"},
	"midwife": {"name": "Born midwife", "text": "Never loses a newborn"},
	"tireless": {"name": "Runs on green tea", "text": "Gets tired half as fast"},
	"snacks": {"name": "Always snacking", "text": "Needs more breaks"},
	"boars": {"name": "Scared of males", "text": "Will not enter a father pen"},
	"chatty": {"name": "Never stops talking", "text": "Slows down next to other helpers"},
}
## Pork price: a slow boom and bust, as in real pig farming, where high prices make every farm breed more and the extra
## pigs crash the price months later (USDA, Amber Waves, March 2012). The real cycle takes 3 to 4 years; ours takes about one.
const MARKET := {"base": 2.8, "low": 2.2, "high": 4.9, "step": 6.0, "keep": 120, "swing": 0.20, "cycle": [270.0, 390.0], "stock": 0.40}
## The swing is small on purpose: a farm that sells at a bad moment earns less, but never works for nothing.
## China buys pork for a state reserve when prices are low, which is the reason for the floor in "low".
## [share of the cycle, word shown, news]
static var CYCLE := [
	[0.02, "Very low", "Village news: pork is cheap and farms are selling up. Young pigs and mothers cost very little."],
	[0.16, "Recovering", "Village news: there are fewer pigs around, and prices are starting to recover."],
	[0.32, "Climbing", "Village news: prices are climbing. Every farm in the valley is buying mothers."],
	[0.46, "Booming", "Village news: pork has never been dearer. The dentist has bought forty pigs."],
	[0.62, "Slipping", "Village news: all those extra pigs are reaching market, and prices are slipping."],
	[0.80, "Falling", "Village news: too many pigs and too few buyers. The dentist is a dentist again."],
]

## ---- The year. 360 days at DAY seconds each is 30 minutes. Day 0 is the first of March.
const YEAR := 360.0
static var MONTHS := ["March", "April", "May", "June", "July", "August", "September", "October", "November", "December", "January", "February"]
static var SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
## Daytime temperature by day of the year, close to Jinhua in Zhejiang (monthly means run from 5 in January to 29 in July).
const CLIMATE := [[0.0, 13.0], [30.0, 18.0], [60.0, 23.0], [90.0, 27.0], [135.0, 33.0], [165.0, 32.0], [195.0, 27.0], [225.0, 22.0], [255.0, 16.0], [285.0, 11.0], [315.0, 8.0], [345.0, 9.0], [360.0, 13.0]]
static var WEATHER := {
	"clear": {"name": "Sunny", "temp": 1.0}, "cloud": {"name": "Cloudy", "temp": -1.0}, "rain": {"name": "Rain", "temp": -3.0},
	"heat": {"name": "Heatwave", "temp": 5.0}, "storm": {"name": "Storm", "temp": -4.0}, "fog": {"name": "Fog", "temp": -2.0},
	"snow": {"name": "Snow", "temp": -7.0}, "cold": {"name": "Cold snap", "temp": -9.0},
}
const SPELLS := [["clear", "cloud", "rain", "rain"], ["clear", "clear", "heat", "rain", "storm"], ["clear", "clear", "cloud", "rain", "storm"], ["cloud", "clear", "snow", "snow", "cold", "fog"]]
## Comfortable range in degrees: [coldest, hottest]. Extension guides put the start of heat stress for finishing pigs,
## mothers and fathers near 21, and nursing mothers feel it first.
const COMFORT := {"pig": [10.0, 24.0], "sow": [8.0, 22.0], "boar": [8.0, 22.0], "baby": [14.0, 32.0]}

## Festivals raise the pork price. "lead" is how many days ahead the butcher places an order.
static var FESTIVALS := [
	{"id": "dragon", "name": "Dragon Boat Festival", "from": 102.0, "to": 114.0, "boost": 0.12, "lead": 62.0, "share": 0.35, "bonus": 28, "text": "Everyone wants pork for sticky rice dumplings."},
	{"id": "moon", "name": "Mid-Autumn Festival", "from": 204.0, "to": 216.0, "boost": 0.15, "lead": 66.0, "share": 0.40, "bonus": 30, "text": "Families gather to eat, and pork mooncakes sell out."},
	{"id": "spring", "name": "Spring Festival", "from": 330.0, "to": 348.0, "boost": 0.30, "lead": 96.0, "share": 0.60, "bonus": 45, "text": "The biggest pork rush of the year. Firecrackers frighten pigs, so check your gates."},
]

## ---- Escapes
const GATED := ["grow", "boar"]
const GATE_LIFE := 640.0         # seconds a gate lasts in a pen of ten pigs
const PATCH := Rect2(9.0, 23.5, 7.0, 1.7)
const CABBAGES := 14
const CABBAGE_COST := 9

## The last goals belong to the company, on every kind of farm.
static var CO_GOALS := [
	{"name": "Build upwards", "done": "Your first tower is running", "floors": 6, "cosold": 8000, "gift": 100000},
	{"name": "Run a company of a thousand", "done": "A thousand people work for you", "staff": 1000, "regions": 3, "cosold": 60000, "gift": 400000},
	{"name": "Build an empire", "done": "You feed a country", "staff": 2000, "regions": 8, "cosold": 300000, "gift": 1000000},
	{"name": "Be number one", "done": "Nobody in the country raises more pigs than you", "rank": 1, "gift": 0},
	{"name": "Sell across the sea", "done": "People across the sea eat your pork", "abroad": 3, "gift": 2000000},
	{"name": "A million pigs", "done": "A million pigs have left your sites", "cosold": 1000000, "gift": 0},
]
static var GOALS := [
	{"name": "Earn your farm licence", "done": "You earned your farm licence", "worth": 30000, "sold": 40, "rep": 60, "tech": 0, "deals": 0, "gift": 0},
	{"name": "Become a modern farm", "done": "You run a modern farm", "worth": 75000, "sold": 150, "rep": 70, "tech": 4, "deals": 3, "gift": 2000},
	{"name": "Become a pork company", "done": "You run a pork company", "worth": 150000, "sold": 400, "rep": 80, "tech": 9, "deals": 10, "gift": 8000},
	{"name": "Own the whole chain", "done": "Your pork goes from birth to the shop", "worth": 200000, "sold": 600, "rep": 80, "tech": 9, "deals": 10, "line": 150, "gift": 12000},
	{"name": "Build a famous brand", "done": "Everybody knows your brand", "worth": 400000, "sold": 900, "rep": 85, "tech": 10, "deals": 10, "line": 400, "fame": 60, "gift": 30000},
] + CO_GOALS
static var STEPS := [
	["pen", "Build a growing pen", "Open Build, pick Growing pen, then drag out at least 4 by 4 tiles.", 0],
	["pigs", "Buy your first pigs", "Open Buy pigs and choose a breed. The lorry brings them to the gate.", 0],
	["feed", "Fill their trough", "You do this on your own. Click the Feed sign to have it done first.", 100],
	["mother_pen", "Build a mother pen", "3 by 3 tiles is enough for one mother and her litter.", 100],
	["mother", "Buy a mother pig", "She arrives expecting, so have her pen ready.", 100],
	["clean", "Clean a pen", "Dirty pens make pigs ill. Click the Clean sign to have it done first.", 100],
	["birth", "Help her give birth", "Newborns are safer with help. Click the Birth sign when it appears.", 200],
	["hire", "Hire a helper", "Two people get twice as much done. Open People.", 200],
	["vaccine", "Vaccinate a pen", "Click a pen, then choose a vaccine.", 150],
	["wean", "Move a litter to a growing pen", "Piglets can leave their mother after about two minutes.", 200],
	["sell", "Sell a pig at market weight", "Pigs over 105 kg are ready. Click the Sell sign or open Sell.", 250],
	["mate", "Choose a father for the next litter", "Click a mother who is ready. Mixed breeds make stronger piglets.", 250],
	["deal", "Sign a contract", "Open Sell, then Contracts. A contract fixes your price, whatever the market does.", 200],
	["office", "Build a farm office", "It opens up Technology, and a manager can sell and sign contracts for you.", 300],
]

static var TIPS := {
	"raise": "These pigs belong to another company. They pay for the feed, and you are paid when the lorry comes back for them. Healthy pigs earn a bonus, and every pig that dies costs you a fine.",
	"wash": "A barn is empty. Wash it before the next group moves in, or they catch whatever the last one left behind. Your team does it unless you are short of hands.",
	"shower": "Everybody showers and changes into clean clothes on the way in and out of every barn. Germs travel on hair, hands and boots, so one person who skips it can make a whole barn ill.",
	"carried": "Somebody carried an illness from one barn into another on their clothes. If everybody showers in and out of every barn, that stops. You choose the rule in Control.",
	"mixed": "There was no clean, empty barn, so this group moved in with older pigs. Mixed groups fall ill more often. Another barn would fix it.",
	"nobarn": "A group is ready to move, but there is nowhere to go. Open Control to see which barn is missing.",
	"cut": "The storm has cut the power, and closed barns heat up fast without fans. A backup generator stops this from happening again.",
	"alarm": "The AI thinks a pig is ill, and it is not always right. Somebody goes to look. It makes fewer mistakes the more pigs it has watched.",
	"rounds": "In a big barn nobody sees a sick pig until somebody walks the round. Microphones, cameras and robots find it days earlier.",
	"hot": "A pen is too hot, so its pigs grow slowly. Click the Too hot sign and choose \"Fix every pen\".",
	"cold": "A pen is too cold, so its pigs eat more and grow slowly. Click the Too cold sign and choose \"Fix every pen\".",
	"gate": "A gate is wearing out. Your team will mend it. A pig-proof latch makes gates last three times longer.",
	"escape": "A pig is out! Pigs on the loose eat the neighbour's cabbages, and you pay. Click the Escaped sign to have it caught first.",
	"order": "The butcher has placed a festival order. Sell enough healthy pigs before it ends and you earn a bonus.",
	"broke": "Running out of money? Open Money to borrow from the bank. You pay it back from later sales.",
	"tab": "You were short of cash, so the mill let you pay for this feed later. It takes a quarter of each sale until you are even.",
	"hungry": "The feed store is nearly empty. Order more in Feed, or let Autopilot do it.",
	"full": "Piglets are old enough to leave their mother, but every growing pen is full. Sell pigs or build another pen.",
	"plague": "African swine fever has been found nearby, and nothing cures it. Open Care to see the ways it can get in, and close them before it arrives.",
	"plague_here": "African swine fever is on your farm. It hides for a few days before you can see it. Test the pen to find most of the hidden cases, or clear the whole pen to stop it there for certain.",
	"inspect": "The inspector grades how you treat your pigs. A good grade raises your price. Open Care to see what they will notice.",
	"village": "The neighbours are unhappy. Smell and stolen cabbages upset them. Trees, clean pens and a ham all help.",
	"packed": "Packed pens hold more pigs, but unhappy pigs fall ill more and the inspector takes marks off.",
	"stuck": "A birth is stuck. A helper tries by hand first. If that fails, click the sign: oxytocin helps a tired mother, a caesarean when a piglet is in the way.",
	"hernia": "A pig has a hernia, a soft lump that will halve its price. Click the Hernia sign to have a surgeon repair it, or sell the pig as it is.",
	"prolapse": "A pig has a prolapse and needs a surgeon now. Click the Prolapse sign.",
	"waiting": "A pig is heavy enough to sell, but there is still medicine in its body. It is sold as soon as the waiting time is over.",
	"nofix": "This pen has every fan and shower there is. Climate control is the complete answer: build a farm office, then open Technology.",
}

static var PIG_NAMES := ["Dumpling", "Truffle", "Noodle", "Pudding", "Wonton", "Biscuit", "Pickle", "Peanut", "Turnip", "Mochi", "Sesame", "Hamlet", "Waddles", "Sprout", "Ginger", "Radish", "Tofu", "Pepper", "Bean", "Lychee", "Chestnut", "Taro", "Lotus", "Pumpkin", "Button", "Marble", "Acorn", "Clover", "Nutmeg", "Toffee", "Bubbles", "Moss", "Pebble", "Ziggy", "Gizmo", "Tubs", "Duchess", "Captain", "Doodle", "Mango", "Papaya", "Olive", "Barley", "Poppy", "Rosie", "Hazel", "Maple", "Juniper", "Cricket", "Domino", "Fig", "Kiwi", "Plum", "Muffin", "Crumpet", "Rhubarb", "Squash", "Parsnip", "Sorrel", "Snowball", "Thunder", "Professor", "Rolo", "Bamboo", "Jasmine", "Oolong", "Teapot", "Buttons", "Scallion", "Congee"]
static var STAFF_NAMES := ["Mei Lin", "Old Zhang", "Auntie Wu", "Da Ming", "Xiao Li", "Uncle Chen", "Lily Huang", "Guo Qiang", "Ning Ning", "Sister Fang", "Bao Hua", "Tian Yu", "Little Sun", "Granny Zhou", "Han Bo", "Wei Wei"]
static var RADIO := [
	"Farm radio: would the owner of a very fast pig please close their gate.",
	"Farm radio: today's weather is outside.",
	"Farm radio: pigs cannot look up at the sky easily, so please describe it to them.",
	"Farm radio: the tea is hot, the helpers are not at their posts. We suspect a link.",
	"Farm radio: a reminder that mud is a feature.",
	"Farm radio: someone left a bucket by the well. It has been there since 1987.",
	"Farm radio: the rooster has been asked to try a later start.",
	"Farm radio: visitors are reminded not to race the pigs. You will lose.",
	"Farm radio: this announcement contains no information.",
	"Farm radio: the inspector has asked farmers to stop putting bow ties on the pigs. It was noticed.",
	"Farm radio: the smell competition has been cancelled. There were too many winners.",
]

## ---- How you treat your pigs
## EU rules ask for at least 0.65 square metres for a pig of 85 to 110 kg (Directive 2008/120/EC), and trials found that doubling the space
## improved welfare and kept pens cleaner. The sizes of the effects here are estimates.
const STOCK_ORDER := ["roomy", "normal", "packed"]
static var STOCK := {
	"roomy": {"name": "Roomy", "places": 0.70, "text": "30% fewer pigs. They are happier, healthier and grow a little faster."},
	"normal": {"name": "Standard", "places": 1.00, "text": "The usual space."},
	"packed": {"name": "Packed", "places": 1.35, "text": "A third more pigs. They are unhappy, fall ill more often, and the inspector takes marks off."},
}
## What the inspector looks at, how much each part counts, and the level below which it is written down as a fault.
static var PARTS := {
	"space": {"name": "Space", "share": 0.25, "low": 0.50, "bad": "Too crowded"},
	"clean": {"name": "Clean floor", "share": 0.22, "low": 0.55, "bad": "Dirty floor"},
	"comfort": {"name": "Temperature", "share": 0.13, "low": 0.55, "bad": "Too hot or too cold"},
	"health": {"name": "Health", "share": 0.20, "low": 0.62, "bad": "Sick or weak pigs"},
	"joy": {"name": "Something to do", "share": 0.20, "low": 0.45, "bad": "Nothing to play with or lie on"},
}
## "price" multiplies the market price, "next" is how long until the inspector comes back.
const MARK_ORDER := ["A", "B", "C", "D"]
static var MARKS := {
	"A": {"from": 0.85, "price": 1.06, "rep": 6.0, "next": 900.0, "text": "Happy pigs. Every pig sells for 6% more, and Green Basket will buy from you."},
	"B": {"from": 0.70, "price": 1.02, "rep": 2.0, "next": 720.0, "text": "A good farm. Every pig sells for 2% more."},
	"C": {"from": 0.54, "price": 1.00, "rep": 0.0, "next": 660.0, "text": "Just good enough. Your price stays the same."},
	"D": {"from": 0.00, "price": 0.95, "rep": -3.0, "next": 540.0, "text": "Not good enough. Pigs sell for 5% less until the inspector is satisfied."},
}
const VISIT_FIRST := 640.0
const VISIT_WARN := 90.0
const VISIT_PIGS := 6

## ---- Things bought once for the whole farm
const WASH_X := 28.0             # where the lorry wash stands on the lane
const GUARD_ORDER := ["wheel", "boots", "fence", "hedge", "filter", "lock", "power"]
static var GUARD := {
	"filter": {"name": "Air filters", "cost": 1400, "way": "", "text": "Blue ear disease travels on the wind. Filters keep most of it out of your barns, and most of the smell in."},
	"lock": {"name": "Shower block", "cost": 900, "way": "", "text": "Showers and bedrooms at the farm gate. New people wash and wait two days there before they meet a pig, and visitors bring in far less."},
	"power": {"name": "Backup generator", "cost": 1300, "way": "", "text": "Closed barns need their fans. When a storm cuts the power, the generator takes over at once."},
	"wheel": {"name": "Lorry wash", "cost": 350, "way": "Lorries", "text": "Washes every lorry on its way in, so it brings far less with it."},
	"boots": {"name": "Boot baths", "cost": 180, "way": "Boots, from pen to pen", "text": "One at every gate. Your team stops carrying illness between pens."},
	"fence": {"name": "Wire fence", "cost": 420, "way": "Wild boar", "text": "Keeps wild boar out, and your runaways away from the cabbages."},
	"hedge": {"name": "Hedge", "cost": 320, "way": "", "text": "A tall hedge between you and the village. Cuts the smell by a third."},
}

## ---- African swine fever. No cure; it shows after 4 to 19 days (WOAH) and kills nearly every pig. Real farms wash lorries and boots, hold new pigs
## in quarantine for at least 14 days (CFIA), and keep visitors out and wild boar away (USDA). Farms in China now test every pig and remove only the
## infected ones and their neighbours, which one vet there says works 70 to 80% of the time when it is caught early. China paid farmers for pigs that had to go (1,200 yuan each from September 2018),
## and pork got dearer afterwards. The chances and the size of the price rise are estimates, tuned for play.
const PLAGUE := {"first": 1320.0, "old": 420.0, "gap": [1500.0, 2300.0], "pigs": 10, "news": 80.0, "area": 240.0, "hatch": [14.0, 24.0],
	"sick": 0.0062, "quiet": 0.0016, "boar": 0.0014, "mud": 0.10, "pay": 0.6, "clear": 0.7, "cash": 600.0, "hold": 70.0, "test": 4, "finds": 0.8, "boost": 0.22, "fade": 300.0}
const CONTACT := {"feed": 0.17, "pigs": 0.25, "market": 0.17, "plant": 0.07, "stray": 0.20, "visitor": 0.10}
static var PLACES := ["Stone Bridge", "Willow Creek", "Red Clay Hill", "Three Wells"]

## ---- The village
static var FOLK := ["Auntie Luo", "Old Gao", "The schoolteacher", "The wedding planner", "Grandpa Shen"]
static var MOANS := [
	"My washing smells of pig. So does the rest of the house.",
	"The wedding guests keep asking what that is. I have run out of answers.",
	"I closed the window, the door and my eyes. I can still smell it.",
	"The children can tell the wind direction from the classroom. It is always yours.",
	"I moved here for the fresh air.",
]
static var MOANS_CABBAGE := ["Your pig ate my best cabbage. It had won prizes.", "That is not a salad bar. That is my garden."]
const ASK_TIME := 80.0
const FRIENDS := 76.0            # from here on the neighbours are happy and bring runaway pigs back

## ---- The modern farm
## Barns by stage. "per" is places for each tile of pen, "due" is the age at which a group moves on.
## Sows go to the birth barn around day 110 (NDSU and others). Alabama and Purdue: groups that move and get washed out together fall ill far less
## (7% against 43% in one Purdue trial) and grow about 9% faster. Extension guides ask for two weeks empty after washing; here it is three days, for play.
static var BARN := {
	"breed": {"per": 0.50, "short": "Breeding", "who": "mothers"},
	"farrow": {"per": 0.0, "short": "Birth", "who": "mothers"},
	"nursery": {"per": 2.30, "short": "Nursery", "who": "piglets"},
	"finish": {"per": 1.25, "short": "Finishing", "who": "pigs"},
}
const BARN_ORDER := ["breed", "farrow", "nursery", "finish"]
const GROWERS := ["grow", "nursery", "finish"]
const MUMS := ["mother", "breed", "farrow"]
const PENS := ["grow", "mother", "boar", "breed", "farrow", "nursery", "finish"]
const COUGH := ["prrs", "pneumonia"]
const TO_BIRTH := 108.0
const TO_FINISH := 70.0
## ---- Showers and clean clothes. enter/leave/gate_secs = seconds in the shower, cost = hot water and laundry, stay = how much people like to finish a barn first,
## yard = how fast clothes get dirty outside, gate = when somebody has to go back to the farm gate to wash, tread = how much dirty clothes bring in,
## carry = the chance that somebody straight from a sick barn makes a pig ill, fade = how fast it wears off a second, risk = how much more often pigs fall ill then.
const HYG := {"enter": 1.2, "leave": 0.7, "gate_secs": 1.8, "cost": 0.12, "stay": 45.0, "yard": 0.012, "gate": 0.5, "tread": 0.45, "carry": 0.70, "many": 0.04, "fade": 0.010, "risk": 7.0, "safe": 0.80, "apart": 2.0, "travel": ["prrs", "pneumonia", "dysentery", "erysipelas"]}
const SHOWER_ORDER := ["every", "gate", "none"]
static var SHOWERS := {
	"every": {"name": "In and out of every barn", "text": "What real modern farms do. Everybody showers and puts on that barn's own clothes and boots on the way in, and showers again on the way out."},
	"gate": {"name": "Once, at the farm gate", "text": "Saves time. It keeps out what comes from the road, but people still carry illness from one barn to the next."},
	"none": {"name": "No showers", "text": "The quickest and cheapest. Whatever is on hair, clothes and boots walks straight in, and one sick barn soon becomes all of them."},
}
const GERMS := {"grow": 0.00065, "dirty": 0.10, "wash": 0.32, "dry": 15.0, "quiet": 0.25, "loud": 1.35}
const PRICE_WEANED := 30
const POWER := 0.42              # dollars a minute for each tile of barn
## Without scales a pig's weight is a guess. A field study of cameras over feeders found errors of 3.6% or less.
const EYE := 0.09
const LENS := [0.050, 0.018]
## How sure the AI is: from the first number to the second, as it learns from the pigs it watches.
const SURE := [0.70, 0.97, 260.0]
const FIND := {"ai": 7.0, "robot": 13.0, "near": 26.0, "round": 0.80, "every": 48.0, "false": 0.006}
const CUT := {"secs": 48.0, "chance": 0.55, "drain": 0.55, "rent": 260}
const MODERN_MONEY := 26000.0
## How many mothers fit in one birth barn, and what else to build around it, so each breed fills a barn of 60.
static var LINES := {
	"meishan": {"level": "Easy start", "name": "The big-litter line", "crates": 4, "birth": [5, 4], "idea": "Four Meishan mothers fill a barn that takes other breeds six. Use Duroc fathers, because Meishan alone grow slowly.", "ai": ["scale", "feedai", "camera", "ears"]},
	"jinhua": {"level": "Slow start, top price", "name": "The ham line", "crates": 6, "birth": [5, 6], "idea": "Pure Jinhua grow very slowly. Use Duroc fathers: the piglets grow much faster, and the ham house still pays its high price for them.", "father": "duroc", "ai": ["ears", "camera", "scale", "feedai"], "finish": 3, "most": 5, "groups": 5},
	"min": {"level": "Easy start", "name": "The hardy line", "crates": 6, "birth": [5, 6], "idea": "Min pigs hardly ever fall ill. Leave the microphones for later, and spend early on scales and feeding.", "ai": ["scale", "feedai", "camera", "ears"]},
	"large_white": {"level": "Easy start", "name": "The volume line", "crates": 6, "birth": [5, 6], "idea": "Large Whites are calm in a crowd, and a barn holds more of them than of any other breed. Build big and fill every place.", "ai": ["ears", "scale", "camera", "feedai"]},
	"landrace": {"level": "Easy start", "name": "The high-tech line", "crates": 6, "birth": [5, 6], "idea": "Landrace grow 20% faster in a modern barn, but fall ill easily. Buy microphones, cameras and air filters first.", "ai": ["ears", "camera", "scale", "feedai"], "filter": true},
	"duroc": {"level": "Medium", "name": "The fast line", "crates": 8, "birth": [9, 4], "idea": "Duroc grow fastest but have small litters. Keep more mothers, and buy in young pigs whenever a barn stands empty.", "ai": ["scale", "feedai", "ears", "camera"], "most": 3, "groups": 5},
	"ningxiang": {"level": "Easy start", "name": "The thrifty line", "crates": 6, "birth": [5, 6], "idea": "Ningxiang grow as fast on cheap feed as on rich feed. Use Duroc fathers, and choose the cheap recipe in Feed.", "ai": ["scale", "feedai", "camera", "ears"], "father": "duroc"},
	"tongcheng": {"level": "Easy start", "name": "The healthy line", "crates": 6, "birth": [5, 6], "idea": "Blue ear disease is what empties big barns, and Tongcheng hardly catch it. Leave the microphones for later.", "ai": ["scale", "feedai", "camera", "ears"]},
	"rongchang": {"level": "Easy start", "name": "The brush line", "crates": 6, "birth": [5, 6], "idea": "Bristle money comes with every pig, so keep the groups moving and never leave a barn empty.", "ai": ["scale", "feedai", "ears", "camera"]},
	"laiwu": {"level": "Medium", "name": "The marbled line", "crates": 6, "birth": [5, 6], "idea": "Use Duroc fathers to grow faster and keep half of the marbling. Your own factory is where it pays.", "ai": ["ears", "scale", "camera", "feedai"], "father": "duroc", "finish": 3, "most": 5, "groups": 5},
	"luchuan": {"level": "Easy start", "name": "The little line", "crates": 6, "birth": [5, 6], "idea": "A smaller finishing barn is enough for these pigs, and Duroc fathers make the piglets grow bigger.", "ai": ["scale", "feedai", "ears", "camera"], "father": "duroc"},
	"tibetan": {"level": "Medium", "name": "The mountain line", "crates": 8, "birth": [9, 4], "idea": "Closed barns do not suit Tibetan pigs, and litters are tiny. Use Duroc fathers, or choose the village farm for pure ones.", "ai": ["scale", "feedai", "camera", "ears"], "father": "duroc", "most": 3, "groups": 5},
	"bama": {"level": "Medium", "name": "The tiny line", "crates": 8, "birth": [9, 4], "idea": "Small barns, big groups and quick rounds. Duroc fathers give larger pigs that still sell at a high price.", "ai": ["scale", "feedai", "ears", "camera"], "father": "duroc", "most": 3, "groups": 5},
	"berkshire": {"level": "Medium", "name": "The contract line", "crates": 6, "birth": [5, 6], "idea": "Regular groups are what buyers want, and they pay Berkshire farms 12% more. Always have a contract running.", "ai": ["ears", "scale", "camera", "feedai"]},
	"tamworth": {"level": "Medium", "name": "The bacon line", "crates": 8, "birth": [9, 4], "idea": "Tamworth litters are small, so keep eight mothers in a group and use Duroc fathers. Later, make your own bacon.", "ai": ["scale", "feedai", "camera", "ears"], "father": "duroc", "finish": 3, "most": 3, "groups": 5},
	"spots": {"level": "Medium", "name": "The orchard line", "crates": 6, "birth": [5, 6], "idea": "Feed costs half as much in autumn. Fill every barn before then, and use Duroc fathers for speed.", "ai": ["scale", "feedai", "ears", "camera"]},
	"saddleback": {"level": "Medium", "name": "The gentle line", "crates": 6, "birth": [5, 6], "idea": "Hardly a piglet is lost, so six mothers fill a barn. Little goes wrong here.", "ai": ["scale", "feedai", "ears", "camera"]},
	"pietrain": {"level": "Harder", "name": "The muscle line", "crates": 6, "birth": [5, 6], "idea": "Lean pigs that stress easily. Closed barns keep them cool. Buy microphones and air filters before anything else.", "ai": ["ears", "camera", "scale", "feedai"], "father": "pietrain", "filter": true},
	"iberian": {"level": "Medium", "name": "The happy ham line", "crates": 8, "birth": [9, 4], "idea": "Leave the barns roomy: a happy pig is worth up to 25% more. Duroc fathers are what most Spanish farms use.", "ai": ["camera", "ears", "scale", "feedai"], "father": "duroc", "finish": 3, "most": 3, "groups": 5},
	"mangalica": {"level": "Medium", "name": "The lard line", "crates": 8, "birth": [9, 4], "idea": "Small litters, slow growth and a very good price. Use Duroc fathers, and let the pigs grow heavy.", "ai": ["scale", "camera", "feedai", "ears"], "father": "duroc", "finish": 3, "most": 3, "groups": 5},
	"hampshire": {"level": "Medium", "name": "The lean line", "crates": 6, "birth": [5, 6], "idea": "Hampshire fathers cut the feed bill of every group by a tenth. Quick, lean and healthy.", "ai": ["scale", "feedai", "ears", "camera"], "father": "hampshire"},
	"mong_cai": {"level": "Easy start", "name": "The crossing line", "crates": 6, "birth": [5, 6], "idea": "Small mothers, big litters, and Duroc fathers for size and speed. This is how much of Vietnam raises its pigs.", "ai": ["scale", "feedai", "ears", "camera"]},
	"potbelly": {"level": "Harder", "name": "The pet line", "crates": 8, "birth": [9, 4], "idea": "Pets sell at a steady price, whatever pork does. Keep them pure, and send every group as soon as it is ready.", "ai": ["scale", "camera", "ears", "feedai"], "father": "potbelly", "most": 3, "groups": 5},
	"kunekune": {"level": "Harder", "name": "The meadow line", "crates": 8, "birth": [9, 4], "idea": "They eat little even indoors, but grow slowly. Use Duroc fathers, or choose the village farm for pure ones on grass.", "ai": ["feedai", "scale", "camera", "ears"], "father": "duroc", "finish": 3, "most": 3, "groups": 5},
}
## The site plan of a modern farm: three rows of barns with lanes between them. Autopilot and "Build it" fill it in this order.
const SITE := {
	"surgery": [[26, 15]],
	"finish": [[0, 0], [8, 0], [16, 0], [0, 7], [8, 7]],
	"nursery": [[24, 1], [24, 8]],
	"breed": [[16, 7], [10, 14]],
	"farrow": [[16, 14], [21, 14]],
}
const SITE_WIDE := {"surgery": [[1, 8]], "finish": [[0, 0], [8, 0], [16, 0]], "nursery": [[24, 1], [24, 8]], "breed": [[16, 7], [8, 7]], "farrow": [[19, 15], [10, 15]]}
const SITE_SIZE := {"surgery": [4, 3], "finish": [8, 6], "nursery": [6, 5]}
static var GOALS_MODERN := [
	{"name": "Get the whole line running", "done": "Your farm runs from birth to market", "worth": 100000, "sold": 100, "rep": 60, "tech": 1, "deals": 0, "gift": 0},
	{"name": "Become an AI farm", "done": "You run an AI farm", "worth": 240000, "sold": 450, "rep": 70, "tech": 5, "deals": 3, "gift": 6000},
	{"name": "Become an industrial producer", "done": "You run an industrial pig company", "worth": 600000, "sold": 1300, "rep": 80, "tech": 9, "deals": 10, "gift": 25000},
	{"name": "Own the whole chain", "done": "Your pork goes from birth to the shop", "worth": 750000, "sold": 1800, "rep": 80, "tech": 10, "deals": 10, "line": 500, "gift": 30000},
	{"name": "Build a famous brand", "done": "Everybody knows your brand", "worth": 1000000, "sold": 2600, "rep": 85, "tech": 11, "deals": 12, "line": 1200, "fame": 70, "gift": 60000},
] + CO_GOALS
static var STEPS_MODERN := [
	["finish", "Build a finishing barn", "Open Build and choose \"Build it\". A whole group grows to market weight here.", 0],
	["group", "Fill it with one group", "Open Buy pigs and choose \"Fill the barn\". Pigs of one age stay healthier than a mix.", 0],
	["breed", "Build a breeding barn", "Your mothers live here while they are expecting.", 200],
	["farrow", "Build a birth barn", "Every mother gets her own place, with a heat lamp for her piglets.", 200],
	["mother", "Buy a group of mothers", "Open Buy pigs, then Mothers. They arrive expecting, and move to the birth barn by themselves.", 200],
	["hire", "Hire a helper", "Somebody has to wash barns, help births and walk the rounds. Open People.", 200],
	["nursery", "Build a nursery barn", "Piglets move here when they are 21 days old. Have it ready in time.", 300],
	["birth", "Help the first births", "Newborns are safer with help. Your team goes by itself.", 300],
	["ai", "Research your first AI system", "Open Technology. Microphones hear a cough days before anyone sees a sick pig.", 400],
	["wean", "Move the first piglets to the nursery", "They go together, as a new group, as soon as they are old enough.", 400],
	["sell", "Sell a pig at market weight", "Pigs over 105 kg are ready. Open Sell.", 300],
	["mate", "Mate a whole group of mothers", "Click the Pick a father sign over the breeding barn. One choice does them all.", 300],
	["wash", "Wash an empty barn", "Once the last pig has left, the barn is washed and dried for the next group.", 500],
	["deal", "Sign a contract", "Open Sell, then Contracts. A contract fixes your price, whatever the market does.", 500],
]

## ---- Medicine and surgery
## Days between a treatment and the slaughterhouse. The figures are China's official ones for pigs (Ministry of Agriculture notice 278, 2003), except
## meloxicam, which is the European label (5 days). What a real vet picks depends on the case; here each disease has one drug that fits it.
const CURES := {
	"prrs": ["meloxicam", 5.0], "pneumonia": ["florfenicol", 14.0], "erysipelas": ["penicillin", 0.0], "edema": ["enrofloxacin", 10.0],
	"dysentery": ["lincomycin", 2.0], "wound": ["penicillin", 0.0], "ped": ["water with salts", 0.0],
}
static var CURE_WAYS := {
	"right": {"name": "The right drug", "price": 16, "text": "$16 a dose. It works, and most pigs can be sold again within two weeks."},
	"broad": {"name": "One cheap drug", "price": 9, "text": "$9 a dose of oxytetracycline for everything. It fails one time in four, and the pig cannot be sold for 28 days."},
}
const BROAD := {"drug": "oxytetracycline", "days": 28.0, "fail": 0.25}
const PAIN := {"drug": "meloxicam", "days": 5.0, "cost": 3}
## Sold too early: how often the slaughterhouse finds it, and what it costs. Estimates.
const RESIDUE := {"chance": 0.35, "fine": 1.0, "rep": 6.0}
## Every drug in the cabinet, for the Medicine menu: name, what it does, waiting days.
static var DRUGS := {
	"iron": {"name": "Iron", "cost": 0.5, "days": 0, "text": "Piglets are born with little iron, and milk has hardly any. One shot at three days old keeps them growing."},
	"heat": {"name": "eCG with hCG", "cost": 14, "days": 0, "text": "Brings a mother back into heat when nothing happens after her piglets have left."},
	"step": {"name": "Altrenogest", "cost": 12, "days": 0, "text": "Mixed into the feed for 14 days. When it stops, the whole group comes into heat together."},
	"start": {"name": "Prostaglandin", "cost": 6, "days": 0, "text": "Starts a birth about a day later. Right from day 113. Given earlier, the piglets come too soon."},
	"oxy": {"name": "Oxytocin", "cost": 4, "days": 0, "text": "Makes a tired mother push again. Never when a piglet is stuck, and never more than twice."},
	"fsh": {"name": "pFSH", "cost": 170, "days": 0, "text": "Three shots, a day apart. A top mother then releases far more eggs, for embryo transfer."},
	"males": {"name": "Castration vaccine", "cost": 3.5, "days": 0, "text": "Two shots, five weeks or more before market. Does the same as castration, without an operation."},
}
## Male piglets. Castrated in the first days, vaccinated twice, or left whole. A male that is left whole can have boar taint, a smell that buyers refuse.
## The price drop and the growth of whole males are estimates.
static var MALES := {
	"cut": {"name": "Castrate", "text": "In the first days, by your own team. Costs $1 a piglet, and $1 more for pain relief."},
	"shots": {"name": "Vaccinate", "text": "Two shots, $7 a pig. No operation, and they grow 4% faster until the second one."},
	"whole": {"name": "Leave whole", "text": "Free, and they grow 4% faster. But the meat can smell, so the market pays 15% less and no contract takes them."},
}
const CUT_COST := 1.0
const PAIN_COST := 1.0
const TAINT := 0.85
const SHOT1 := 78.0
const SHOT2 := 125.0
const LEAN := 1.04
## Without iron a piglet falls behind. Trials agree on the direction; the size here is an estimate.
const PALE := 0.84
const QUIET := {"first": 0.24, "other": 0.10, "thin": 0.14, "days": 21.0, "works": 0.90}
const STEP_DAYS := 18.0          # 14 days in the feed, then about 4 until they are in heat
## Births. Stuck births are rarer on real farms than here. By hand, a tired mother needs more than hands; a piglet lying across can often be turned.
const LABOUR := {"rate": 0.045, "first": 0.02, "old": 0.05, "scar": 0.30, "thin": 0.03, "tired": 0.55, "hands": {"tired": 0.35, "blocked": 0.60}, "oxy": 0.75, "grace": 20.0, "each": 9.0, "end": 115.0, "early": 113.0}
## Hernias at the navel are found in about 4% of pigs and in the scrotum in about 1% (Porcine Health Management, 2023). A pig with one sold for about half
## (National Hog Farmer). Prolapses come mostly between 30 and 60 kg, after coughing or cold (The Pig Site); how often is an estimate.
static var CASES := {
	"hernia": {"name": "Hernia", "price": 0.55, "text": "A soft lump where the gut pushes through a weak spot. The pig grows on, but it sells for about half, and it may turn bad."},
	"prolapse": {"name": "Prolapse", "price": 0.40, "text": "Part of the gut has come out at the back. Cold, coughing and crowding cause it. It has to be put right within two minutes."},
}
const HERNIA := {"navel": 0.04, "scrotal": 0.01, "shows": 12.0, "from": 25.0, "bad": 0.0003}
const PROLAPSE := {"rate": 0.00004, "from": 68.0, "to": 112.0, "drain": 1.1}
## "good" is how often it goes well with a surgeon of skill 1 in a surgery room. Of 110 caesareans in one veterinary hospital 106 mothers went home, and 10 of the 23
## that carried again needed help at a later birth. The other rates are estimates.
static var OPS := {
	"csec": {"name": "Caesarean", "kit": 60, "secs": 9.0, "good": 0.96, "rest": 0.0, "text": "The piglets are lifted out through her side."},
	"prolapse": {"name": "Prolapse repair", "kit": 14, "secs": 5.0, "good": 0.90, "rest": 25.0, "text": "Put back and held with a stitch, which stays in for five days."},
	"hernia": {"name": "Hernia repair", "kit": 22, "secs": 6.5, "good": 0.95, "rest": 18.0, "text": "The gut goes back in, and the weak spot is sewn shut."},
	"embryo": {"name": "Embryo collection", "kit": 40, "secs": 6.0, "good": 0.97, "rest": 14.0, "text": "Embryos are washed out of a top mother, for other mothers to carry."},
}
const CALLOUT := 110             # the district surgeon, for one visit and everything on the list
const EGGS := {"n": 17.0, "take": 0.62, "most": 16, "cost": 20, "cyst": 0.14}
static var DOCTORS := ["Dr Lin Yue", "Dr Zhao", "Dr Song", "Dr Qiu Hua", "Dr Ma", "Dr Feng", "Dr Xie", "Dr Tan"]
## Clenbuterol and ractopamine have been banned in Chinese pig feed since 2002. How often a load is tested, and the fine, are estimates.
const DEALER := {"first": 760.0, "gap": [1300.0, 2100.0], "stay": 70.0, "cost": 240, "boost": 1.14, "caught": 0.34, "fine": 700, "rep": 22.0, "prize": 150}
static var PITCH := ["Lean powder. Your pigs will look like athletes. Nobody ever checks.", "Growth powder, from a cousin of a friend. No label, so no questions.", "One scoop a day. The label fell off, but trust me."]

## ---- The meat factory (part F)
## A carcass is 70 to 75% of the live pig, and splits into ham 25%, loin and ribs 25%, belly 21% and shoulder 21% (University of Wisconsin). "rel" is what a kilo of
## each cut brings next to a kilo of whole carcass, after the USDA cutout of 2026. "swing": shops change their prices less than the live pig market does. The margins are estimates.
const MEAT := {"dress": 0.74, "swing": 0.5, "carcass": 1.16, "cut": 1.42, "shop": 1.20, "pale": 0.72, "eye": 0.88}
const CUT_ORDER := ["leg", "loin", "belly", "shoulder", "trim"]
static var CUTS := {
	"leg": {"name": "Leg", "share": 0.25, "rel": 0.92},
	"loin": {"name": "Loin and ribs", "share": 0.25, "rel": 1.12},
	"belly": {"name": "Belly", "share": 0.21, "rel": 1.20},
	"shoulder": {"name": "Shoulder", "share": 0.21, "rel": 0.98},
	"trim": {"name": "Trimmings and bones", "share": 0.08, "rel": 0.40},
}
const PLOT := Rect2(34.4, 1.6, 38.4, 18.0)      # the land for the factory, down the road
const DOCK_IN := 36.0            # where live pigs arrive, and where meat leaves
const DOCK_OUT := 71.0
const PLOT_COST := 6000
const LICENCE := 1500
const PLANT_FROM := 1            # the farm goal that has to be met first
## "at" is x, z, width and depth. "size" is what it holds or how much it does in a minute, by level.
const HALL_ORDER := ["pens", "kill", "chill", "lab", "cut", "cold", "kitchen", "ham"]
const HALL_NEED := ["pens", "kill", "chill", "lab"]
static var HALLS := {
	"pens": {"name": "Resting pens", "cost": [1500, 2800, 6000], "size": [16, 36, 72], "crew": [0, 1, 1], "power": [2, 3, 5], "at": Rect2(38, 10.5, 7, 6), "unit": "holds %d pigs", "text": "Pigs rest after the journey. A pig that has calmed down gives better meat."},
	"kill": {"name": "Slaughter hall", "cost": [6000, 10000, 22000], "size": [12, 30, 60], "crew": [3, 6, 11], "power": [7, 14, 25], "at": Rect2(38, 2.5, 9, 6.5), "unit": "%d pigs a minute", "text": "Pigs are put to sleep first, behind a closed door. Then a vet checks every carcass on the rail."},
	"chill": {"name": "Chill room", "cost": [3000, 5500, 12000], "size": [12, 26, 48], "crew": [0, 0, 1], "power": [6, 11, 20], "at": Rect2(48, 2.5, 6, 6.5), "unit": "holds %d carcasses", "text": "Meat has to cool to 7°C right through before it is cut. That takes about a day."},
	"lab": {"name": "Lab and water plant", "cost": [2000], "size": [1], "crew": [1], "power": [4], "at": Rect2(46, 11, 4, 5), "unit": "tests every load", "text": "Tests every load for African swine fever, and cleans the waste water. The law asks for both."},
	"cut": {"name": "Cutting room", "cost": [4000, 7500, 16000], "size": [14, 34, 66], "crew": [3, 6, 11], "power": [4, 7, 12], "at": Rect2(55, 2.5, 8, 6.5), "unit": "%d pigs a minute", "text": "Turns carcasses into cuts, which bring more than whole carcasses. You need it for sausage, bacon and ham."},
	"cold": {"name": "Cold store", "cost": [2500, 5000, 10000], "size": [5000, 12000, 26000], "crew": [1, 2, 3], "power": [5, 10, 18], "at": Rect2(63, 10.5, 6, 6), "unit": "keeps %d kg", "text": "Supermarkets only buy meat that never got warm. With a cold store they order from you, and pay more than the wholesale market."},
	"kitchen": {"name": "Kitchen", "cost": [4000, 8000, 18000], "size": [420, 1050, 2100], "crew": [1, 3, 5], "power": [3, 6, 11], "at": Rect2(51, 10.5, 5.5, 6), "unit": "%d kg a minute", "text": "Makes sausage and bacon under your own brand. They sell for a steady price, whatever the pork market does."},
	"ham": {"name": "Ham house", "cost": [3500, 7000, 15000], "size": [120, 400, 1000], "crew": [1, 1, 2], "power": [1, 2, 3], "at": Rect2(57.5, 10.5, 4.5, 6), "unit": "ages %d hams", "text": "Salted legs hang here for 8 months or longer. A ham gains value every day, even while you are away."},
}
const DOCK_KG := 1600.0          # what fits by the door when there is no cold store
const CREW_WAGE := 9.0
const CREW_FEE := 20
const CREW_MOST := 60
const PER_PIG := {"kill": 6.0, "cut": 3.0}       # water, heat and packing
## Rest of 1 to 3 hours gives the best meat; with less, more of it turns out pale and soft. The numbers here are estimates.
const PACE_ORDER := ["calm", "normal", "fast"]
static var PACE := {
	"calm": {"name": "Careful", "line": 0.80, "rest": 9.0, "pale": 0.03, "text": "Long rests and a slow line. Hardly any meat is spoiled by stress, but 20% fewer pigs get through."},
	"normal": {"name": "Normal", "line": 1.0, "rest": 6.0, "pale": 0.08, "text": "A fair rest for every pig. About 1 in 12 carcasses is pale and soft, and sells for less."},
	"fast": {"name": "Fast", "line": 1.3, "rest": 2.0, "pale": 0.22, "text": "30% more pigs get through, but tired and frightened pigs give pale, soft meat. About 1 in 5 sells for less."},
}
const CALM := {"landrace": 1.5, "duroc": 0.7, "meishan": 0.5, "jinhua": 0.5, "min": 0.5, "ningxiang": 0.5, "tongcheng": 0.5, "rongchang": 0.5, "laiwu": 0.4, "luchuan": 0.5, "tibetan": 0.5, "bama": 0.5,
	"berkshire": 0.6, "tamworth": 0.6, "spots": 0.6, "saddleback": 0.5, "pietrain": 2.6, "hampshire": 1.2, "iberian": 0.4, "mangalica": 0.4, "mong_cai": 0.5, "potbelly": 0.5, "kunekune": 0.5}      # how easily a breed gives pale meat, next to a Large White
const CHILL_SECS := 25.0
const CONDEMN := 0.003
## Sausage loses about 35% of its weight in 3 to 4 days of drying. Jinhua ham loses about 40%, and takes 8 to 10 months or longer. Bacon and all prices are estimates.
const GOOD_ORDER := ["sausage", "bacon", "ham"]
static var GOODS := {
	"sausage": {"name": "Sausage", "price": 12.5, "want": 700.0, "keep": 0.65, "secs": 18.0, "cost": 0.5, "text": "From shoulder and trimmings, dried for 3 to 4 days."},
	"bacon": {"name": "Bacon", "price": 14.0, "want": 540.0, "keep": 0.70, "secs": 35.0, "cost": 0.4, "text": "Belly, salted and dried for a week."},
	"ham": {"name": "Aged ham", "price": 16.0, "want": 420.0, "keep": 0.60, "secs": 0.0, "cost": 0.6, "text": "Whole legs, salted and hung for 8 months to 3 years."},
}
const USE := {"leg": ["fresh", "ham"], "belly": ["fresh", "bacon"], "shoulder": ["fresh", "sausage"]}
const HAM_AGE := [[240.0, 16.0], [540.0, 27.0], [1080.0, 40.0]]      # days, and what a kilo brings
const HAM_JINHUA := 0.6
static var HAM_RULES := {"young": [240.0, "At 8 months"], "good": [540.0, "At 18 months"], "best": [1080.0, "At 3 years"]}
## What you ask for your brand: price, and how much people then buy.
static var ASK := {"low": [0.88, 1.5, "Cheap"], "normal": [1.0, 1.0, "Normal"], "dear": [1.22, 0.55, "Premium"]}
static var ADS := {"none": {"name": "None", "cost": 0.0, "fame": 0.0, "text": "People only hear of you from other customers."}, "local": {"name": "Posters", "cost": 110.0, "fame": 4.0, "text": "$110 a minute. Posters at every bus stop in the county."}, "tv": {"name": "Television", "cost": 520.0, "fame": 11.0, "text": "$520 a minute. The whole country hears about you."}}
const FAME_FADE := 0.9           # points a minute at full fame
const FAME_KG := 0.010
const LABELS := ["b5332c", "2f6b4a", "2f5e8c", "c58a1f", "6b3f63", "2b2f33"]
const TOLL := {"fee": 27, "every": 20.0, "n": [5, 11], "bug": 0.002, "area": 0.03}
## Chinese rules: every load is tested; if swine fever is found, all pigs waiting are culled and the plant stops for at least 48 hours, until it is cleaned and checked.
const FEVER_STOP := 60.0
const FEVER_FIND := 0.93
const MEAT_LOAD := 6000.0        # kilos on one cold lorry

## ---- The pig company (part G)
## Real companies build six-storey pig buildings (one company has 87 multi-storey farms, and one of its buildings raises 100,000 pigs a year), carry about 60 pigs a trip in lifts, let staff live
## on site for up to two months, shower and heat-dry everything that comes in, and also work with contract farmers who are paid by the pig. A floor here holds 1,000 pigs, while real floors
## hold several thousand. A multi-storey building costs about 30% more for each pig than low barns, and needs fewer than half the people (Pig Progress, The World). All prices, wages, regional
## numbers and the way disease moves between floors are estimates, tuned for play.
const CO_FROM := 2               # farm goals that have to be met first
const CO_FLOOR := 1000           # pigs on one floor
const CO := {"lot": 0.91, "from": 30.0, "to": 115.0, "grow": 540.0, "fill": 20.0, "ship": 25.0, "wash": 20.0, "wash_sick": 60.0, "die": 0.035, "feed": 0.42, "eat": 3.0, "young": 70.0, "own": 36.0, "sows": 40000,
	"litters": 320.0, "power": 11.0, "haul": 9.0, "wage": 35.0, "hire": 150.0, "meat": 26.0, "fame": 0.12, "road": 9.0, "line": 1400.0, "trip": 60}
static var HQ := [
	{"name": "Small head office", "cost": 25000, "sites": 2, "staff": 20},
	{"name": "Head office", "cost": 180000, "sites": 4, "staff": 80},
	{"name": "Headquarters", "cost": 900000, "sites": 8, "staff": 240},
]
const KEEP := {"pigs": 1.2, "later": 0.7}      # what the next-step card leaves in the purse: minutes of feed and wages, and a part of what autopilot keeps back
const PLOTS := 4                 # building plots on one site
## The field beside a site: two more plots each time, for this many times the price of the first land. Estimates.
const NEXT_DOOR := {"plots": 2, "cost": [15, 50]}
## Pork across the sea. Hong Kong and Macau are the main buyers of Chinese pork (OEC, 2022). Singapore takes raw pork only from places free of
## swine fever (Singapore Food Agency). Japan has rules for heated pork from China (Ministry of Agriculture, Animal Quarantine Service), and heat
## kills the virus. How much each one buys, the prices, the costs and the ten minutes are estimates.
const FEVER_FREE := 600.0
const ABROAD_ORDER := ["hk", "sg", "jp"]
static var ABROAD := {
	"hk": {"name": "Hong Kong and Macau", "price": 1.11, "want": 1100.0, "road": 14.0, "cost": 1500000, "plants": 1, "vet": 1, "shut": "site", "at": [2.95, 4.55], "text": "Close by, and hungry for fresh pork every morning.", "rule": "After swine fever, only the site that had it has to wait ten minutes."},
	"sg": {"name": "Singapore", "price": 1.20, "want": 600.0, "road": 20.0, "cost": 6000000, "plants": 2, "vet": 2, "shut": "all", "at": [3.72, 4.30], "text": "Pays well, and looks at every paper twice.", "rule": "Swine fever on any of your sites closes this market for ten minutes."},
	"jp": {"name": "Japan", "price": 1.36, "want": 800.0, "road": 46.0, "cost": 15000000, "plants": 3, "vet": 3, "shut": "", "at": [3.90, 2.30], "text": "Buys cooked pork only. Cooking costs more, and brings more.", "rule": "Heat kills the virus, so this market stays open whatever happens."},
}
const FARMERS_MOST := 4          # groups of contract farmers in one region
const UNIT_ORDER := ["tower", "barns", "mill", "abattoir", "farmers"]
static var UNITS := {
	"tower": {"name": "Six-storey pig building", "short": "Building", "cost": 60000, "floor": 125000, "floors": 6, "secs": 25.0, "floor_secs": 22.0, "staff": 14, "text": "Every floor is a farm of its own, with its own air, feed and team. Six times the pigs on one plot, and few people. But if swine fever gets in, the whole building is at risk."},
	"barns": {"name": "Low barns", "short": "Barns", "cost": 220000, "floor": 0, "floors": 2, "secs": 25.0, "floor_secs": 0.0, "staff": 24, "text": "Two long barns for 1,000 pigs each. Cheaper for every pig, but they fill a whole plot and need more people."},
	"mill": {"name": "Feed mill", "short": "Feed mill", "cost": 130000, "floor": 0, "floors": 0, "secs": 20.0, "floor_secs": 0.0, "staff": 45, "text": "Mixes your own feed, which costs 12% less than bought feed on this site."},
	"abattoir": {"name": "Meat plant", "short": "Meat plant", "cost": 650000, "floor": 0, "floors": 0, "secs": 35.0, "floor_secs": 0.0, "staff": 260, "text": "Takes 1,400 pigs a minute. Live pigs may only be sold in their own region, but meat can travel to wherever it brings the most."},
	"farmers": {"name": "Contract farmers", "short": "Farmers", "cost": 60000, "floor": 0, "floors": 1, "secs": 8.0, "floor_secs": 0.0, "staff": 3, "fee": 50.0, "text": "Fifty family farms raise 1,000 pigs for you in their own barns. You bring piglets, feed and vets, and pay $50 a pig. Quick and cheap, but illness is more common."},
}
## "want" is how many pigs a minute a region takes before the price starts to slip.
const REGION_ORDER := ["zj", "ha", "sd", "hb", "sc", "ne", "gx", "gd"]
static var REGIONS := {
	"zj": {"name": "Zhejiang", "price": 1.00, "feed": 1.04, "risk": 0.9, "want": 1300.0, "land": 40000, "hot": 2.0, "cold": 1.0, "at": [2.75, 3.05], "text": "Home. Warm and wet, and famous for its ham."},
	"ha": {"name": "Henan", "price": 0.96, "feed": 0.93, "risk": 1.1, "want": 1700.0, "land": 25000, "hot": 1.0, "cold": 2.0, "at": [1.45, 2.05], "text": "Flat land full of wheat and corn. Cheap feed, and pigs everywhere."},
	"sd": {"name": "Shandong", "price": 0.98, "feed": 0.92, "risk": 1.1, "want": 1700.0, "land": 30000, "hot": 1.0, "cold": 2.0, "at": [2.60, 1.70], "text": "Big feed mills, and good roads to the cities on the coast."},
	"hb": {"name": "Hubei", "price": 0.98, "feed": 1.00, "risk": 1.0, "want": 1300.0, "land": 28000, "hot": 2.0, "cold": 1.0, "at": [1.55, 3.10], "text": "In the middle of everything, on the great river."},
	"sc": {"name": "Sichuan", "price": 1.03, "feed": 1.06, "risk": 1.0, "want": 1800.0, "land": 32000, "hot": 2.0, "cold": 1.0, "at": [0.25, 3.00], "text": "Nobody loves pork more. Damp summers, and feed has a long way to come."},
	"ne": {"name": "The Northeast", "price": 0.93, "feed": 0.84, "risk": 0.7, "want": 1000.0, "land": 18000, "hot": 0.0, "cold": 3.0, "at": [3.30, 0.45], "text": "Endless corn and the cheapest feed. The winters are long, so tough breeds do best."},
	"gx": {"name": "Guangxi", "price": 0.96, "feed": 1.04, "risk": 1.35, "want": 1000.0, "land": 16000, "hot": 3.0, "cold": 0.0, "at": [0.95, 4.15], "text": "Green hills and cheap land. Hot and humid, so illness travels fast."},
	"gd": {"name": "Guangdong", "price": 1.08, "feed": 1.08, "risk": 1.25, "want": 2000.0, "land": 70000, "hot": 3.0, "cold": 0.0, "at": [2.10, 4.20], "text": "Huge cities and the best price for pork. Land is dear, and summers are long."},
}
const GLUT := {"from": 0.30, "rate": 0.16, "most": 0.35}
## The cross most of the world's pork comes from: a Duroc father, and a mother who is half Landrace and half Large White.
static var CROSS := {"name": "Three-way cross", "growth": 1.20, "eat": 0.98, "meat": 1.08, "hardy": 1.12, "heat": 0.0, "cold": 0.0, "look": "large_white", "note": "Duroc father, and a mother who is half Landrace, half Large White", "perk": "What most of the pork industry raises: fast, lean and strong"}
const DEPT_ORDER := ["vet", "buy", "sales", "train", "tech"]
const DEPT_COST := [40000, 160000, 600000]
const DEPT_STAFF := [15, 45, 120]
static var DEPTS := {
	"vet": {"name": "Animal health", "steps": ["Vets treat ill floors by themselves, and illness is 25% rarer", "Illness is 45% rarer, swine fever 30%", "Illness is 60% rarer, swine fever 45%"]},
	"buy": {"name": "Buying", "steps": ["Feed and piglets cost 3% less", "Feed and piglets cost 6% less", "Feed and piglets cost 9% less"]},
	"sales": {"name": "Sales", "steps": ["1% better prices, and full markets hurt less", "2% better prices, and new buyers in every region", "3% better prices, and markets take far more pigs"]},
	"train": {"name": "Training school", "steps": ["New people start faster and make fewer mistakes", "People learn faster, and fewer of them leave", "The best teams in the country"]},
	"tech": {"name": "AI and robots", "steps": ["AI feeding: 3% faster growth, 12% fewer people needed", "Inspection robots: 6% faster growth, 24% fewer people, illness found sooner", "AI runs every floor: 9% faster growth, 36% fewer people"]},
}
const DEPT_TECH := {"modern": ["feedai", "rover", "pilot"], "village": ["camera", "robot", "smart"]}
const RULE_ORDER := ["pay", "leave", "entry", "vacc"]
static var RULES := {
	"pay": {"name": "Pay", "low": ["Tight", "20% lower wages. People leave as soon as they can."], "normal": ["Fair", "The usual wage."], "high": ["Generous", "30% higher wages. People stay, and work with more care."]},
	"leave": {"name": "Time off", "long": ["Two months on site", "Everybody lives on site for two months at a time, as on real high-rise farms. Few germs come in, but people miss home."], "month": ["One month on site", "Home for a week every month."], "week": ["Home every weekend", "Happy people, but more boots go in and out."]},
	"entry": {"name": "Coming in", "strict": ["Two days in quarantine", "Two nights in the guest house, two showers, and every parcel is heated to 65°C. Safest, and nobody likes it."], "shower": ["Shower at every door", "Everyone showers at the gate and again at every floor, and each floor has its own clothes and boots. What every good farm asks for."], "open": ["Boot bath only", "Quick and cheap. Without showers, illness walks from floor to floor, and soon the whole building has it."]},
	"vacc": {"name": "Vaccines", "basic": ["Basic", "$3 a pig. Covers the most common illness."], "combined": ["Combined", "$7 a pig. A third fewer ill floors."], "premium": ["Premium", "$14 a pig. Half as many ill floors."]},
}
const RULE_PICKS := {"pay": ["low", "normal", "high"], "leave": ["long", "month", "week"], "entry": ["strict", "shower", "open"], "vacc": ["basic", "combined", "premium"]}
const CO_ILL := ["prrs", "pneumonia", "dysentery", "erysipelas"]
const CO_SICK := {"rate": 0.034, "slow": 0.70, "die": 0.0016, "lasts": 95.0, "cure": 6.0, "cured": 22.0, "seen": 30.0}
const CO_ASF := {"rate": 0.0060, "wait": 480.0, "hatch": 45.0, "die": 0.012, "every": 12.0, "floor": 0.10, "barn": 0.14, "unit": 0.03, "test": 2.5, "finds": 0.9, "pay": 45.0, "safe": 30.0}
const CO_LOAN := {"base": 120000.0, "share": 0.45, "rate": 0.004}       # interest for a minute
const CO_AHEAD := {"mins": 10.0, "fee": 0.02}
const CO_LIST := {"share": 0.25, "staff": 800, "regions": 3, "mins": 12.0}
static var CHIEFS := ["Sun Weimin", "Fang Li", "Hou Jie", "Cao Yan", "Pan Rui", "Shi Lei", "Deng Hong", "Kong Fei", "Meng Qi", "Lei Tao", "Jiang Bo", "Xu Nan", "Yin Shan", "Du Peng", "Qian Lu", "Bai Xue"]
static var WAYS := {
	"clean": {"name": "Loves a clean gate", "text": "Showers twice, and so does everybody else. 25% less disease risk"},
	"count": {"name": "Counts every grain", "text": "Feed on this site costs 4% less"},
	"names": {"name": "Knows every name", "text": "People like it here, and few leave"},
	"early": {"name": "Up at four", "text": "Finds what is wrong before you do"},
	"gadget": {"name": "Talks to the robots", "text": "Needs 10% fewer people"},
	"calm": {"name": "Never in a hurry", "text": "Happy team, but every floor takes 3% longer"},
}
## What you only find when you walk through a site yourself. None of it is in the report.
static var ODD := [
	"The gate is propped open with a bucket.", "Two fans on the top floor have stopped. Somebody wrote \"noisy\" on them.", "The hot showers are cold.", "A forklift is parked across the emergency exit.",
	"The feed pipe leaks, and forty sparrows know about it.", "The lift smells like a pig. A different pig.", "The boot bath is a duck pond now.", "The night shift has a very good card game going.",
	"One floor is two degrees too warm. The sensor is in the fridge.", "The canteen has served cabbage for eleven days.",
]
const ODD_COST := 1500

# ---------------------------------------------------------------- rival companies
## Six invented companies that want the same buyers, land and people. No real company is meant. What they do is real, though:
## In June 2023 China's four largest pig companies promised not to hire each other's people. The regulator said that broke the anti-monopoly law, and they took it back (Yicai Global).
## In September 2025 the government asked the largest companies to keep fewer mothers and sell fewer pigs, because prices had fallen by about a third (The Pig Site).
## One large company built too much on borrowed money, and a competitor took it over after a year in court (Yicai Global). The 39 largest companies raised 41% of China's pigs in 2025 (porciNews).
## Every size, price, chance and fine below is an estimate.
const RIVAL_ORDER := ["ladle", "banyan", "lantern", "comet", "cloud", "hill"]
static var RIVALS := {
	"ladle": {"name": "Golden Ladle Group", "short": "Golden Ladle", "boss": "Madam Jin", "hue": "c0902c", "seed": 5, "look": "bun", "ad": "Always cheaper", "style": "The biggest and the cheapest", "text": "Six-storey buildings in every province, and never a penny too many for anything.",
		"at": {"ha": 18, "sd": 14, "ne": 10, "hb": 8, "gd": 8, "sc": 6}, "home": "ha", "pace": 1.0, "most": 110, "nerve": 0.5, "floor": 0.40, "bid": 0.045, "like": 0.35, "h": 0.85, "mean": 1.0, "show": 70.0,
		"say": {"hi": "I started with one ladle and one pot. Now I own the pot factory.", "friend": "You count well. I like people who count well.", "cross": "Enjoy your little farm while the price holds.", "tender": "We will be cheaper. We are always cheaper.", "poach": "Good people go where the money is. The money is here.", "war": "I can sell at a loss until Spring Festival. Can you?", "land": "Nice field. I will take it.", "pact": "Let us all stop stealing each other's people. It is getting expensive."}},
	"banyan": {"name": "Old Banyan Farms", "short": "Old Banyan", "boss": "Grandpa Rong", "hue": "5d7f4a", "seed": 11, "look": "beard", "ad": "Fifty years. The same tea.", "style": "Careful, with thousands of contract farmers", "text": "Never borrows, never hurries, and knows every farmer by name.",
		"at": {"gd": 14, "gx": 12, "zj": 8, "hb": 6, "sc": 4}, "home": "gd", "pace": 0.55, "most": 70, "nerve": 0.3, "floor": 0.55, "bid": 0.065, "like": 0.60, "h": 0.80, "mean": 0.5, "show": 78.0,
		"say": {"hi": "Sit down, have some tea. The pigs are not going anywhere.", "friend": "You remind me of my grandson. He also feeds them too much.", "cross": "My grandfather had a word for people like you. I am too polite to say it.", "tender": "We ask a fair price. We always have.", "poach": "That one has good hands. Would they like to live by the sea?", "war": "I do not like doing this. But I have done it before.", "land": "My farmers have looked at that land for thirty years.", "pact": "In my day we shook hands on such things."}},
	"lantern": {"name": "Paper Lantern Foods", "short": "Paper Lantern", "boss": "Ms. Deng", "hue": "b5432f", "seed": 23, "look": "bob", "ad": "Ask for the smoky one!", "style": "Known for its sausage", "text": "Raises pigs only because sausages need them. Its red packets are in every supermarket.",
		"at": {"sd": 9, "zj": 7, "hb": 6, "ha": 4}, "home": "sd", "pace": 0.60, "most": 55, "nerve": 0.5, "floor": 0.40, "bid": 0.055, "like": 0.45, "h": 0.75, "mean": 0.8, "show": 64.0,
		"say": {"hi": "Have you tried the smoky one? Everybody asks for the smoky one.", "friend": "We should make a sausage together one day.", "cross": "Our shelf is full. Your shelf, I mean. It is ours now.", "tender": "The shops know our packets. They do not know yours.", "poach": "We offer free sausage on Fridays. Nobody has ever said no.", "war": "It is not a price war. It is a festival of discounts.", "land": "The view is terrible, but the lorries will love it.", "pact": "Our lawyers say it is fine. Most of our lawyers."}},
	"comet": {"name": "Comet Pork", "short": "Comet Pork", "boss": "Mr. Fei", "hue": "6a5597", "seed": 31, "look": "shades", "ad": "BIGGER! BIGGER! BIGGER!", "style": "Builds everything on borrowed money", "text": "Doubles in every boom. Nobody mentions what happens after the boom.",
		"at": {"ha": 8, "sc": 7, "sd": 4, "hb": 3}, "home": "sc", "pace": 3.4, "most": 80, "nerve": 4.6, "floor": 0.0, "bid": 0.040, "like": 0.45, "h": 0.70, "mean": 1.2, "show": 60.0,
		"say": {"hi": "Think big! Then ring the bank, and think bigger!", "friend": "You and me, we should buy a football club.", "cross": "You are standing in the way of a comet, my friend.", "tender": "We will do it for nothing! Almost nothing!", "poach": "Double pay, a company car, and the car is a very fast one.", "war": "Losses are only profits that have not happened yet!", "land": "I have already ordered the sign.", "pact": "Sure, sure. Where do I sign? Is there a photographer?"}},
	"cloud": {"name": "Cloud Nine Farms", "short": "Cloud Nine", "boss": "Dr. Lin", "hue": "3f86a0", "seed": 43, "look": "lab", "ad": "Pigs, but cleverer", "style": "Young, clever, and full of robots", "text": "Started by engineers. Its pigs have more sensors than most aeroplanes, and it always looks for good people.",
		"at": {"zj": 6, "gd": 5, "sc": 3}, "home": "zj", "pace": 1.25, "most": 75, "nerve": 0.8, "floor": 0.35, "bid": 0.060, "like": 0.50, "h": 0.75, "mean": 0.9, "show": 68.0,
		"say": {"hi": "Our model said you would call today. It was off by four minutes.", "friend": "I have put you in the training data. That is a compliment.", "cross": "We ran the numbers. You are a rounding error.", "tender": "The computer chose our price. I am as curious as you are.", "poach": "We studied your team. That one is above the average.", "war": "It is an experiment. You are the control group.", "land": "The satellite likes this field.", "pact": "Statistically, this ends the bidding. Legally, I have questions."}},
	"hill": {"name": "Crooked Hill Farm", "short": "Crooked Hill", "boss": "Auntie Qiao", "hue": "8c6239", "seed": 57, "look": "scarf", "ad": "Mind the goose", "style": "Small, proud, and full of rare breeds", "text": "Three crooked barns, forty rare breeds, and a wall full of ribbons.",
		"at": {"gx": 2, "zj": 1}, "home": "gx", "pace": 0.12, "most": 8, "nerve": 0.2, "floor": 0.60, "bid": 0.120, "like": 0.70, "h": 0.70, "mean": 0.1, "show": 84.0,
		"say": {"hi": "Mind the third step. And the goose.", "friend": "You take care of your animals. That is all I need to know.", "cross": "I raised pigs before you could walk, dear.", "tender": "They want how many? I have eleven.", "poach": "I only asked if they wanted soup.", "war": "I would never.", "land": "The hill was crooked when we bought it.", "pact": "I do not understand a word of it, but the paper is nice."}},
}
const RIV := {"first": 150.0, "gap": [75.0, 130.0], "time": 80.0, "most": 2, "room": 0.30, "price": 110000.0, "earn": 4000.0, "staff": 14, "herd": 0.9, "share": 0.5, "dinner": 3000, "dinner_t": 180.0, "swap": 15000, "swaps": 3, "hire_t": 240.0, "attack_t": 300.0}
## What you can ask for on top of the market price. The shop takes the lowest.
const BIDS := {"keen": 0.03, "fair": 0.06, "dear": 0.10}
const TENDER := {"mins": 5.0, "spread": 0.016, "fine": 24.0}
const AUCTION := {"keen": 0.45, "fair": 0.65, "dear": 0.90, "mid": 0.62, "spread": 0.11}
const WAR := {"sit": [0.14, 200.0], "hit": [0.22, 130.0], "deal": [0.06, 300.0], "caught": 0.35}
const PACT := {"secs": 600.0, "caught": 0.45}
const GLUTCUT := {"part": 0.10, "secs": 360.0, "up": 0.03, "caught": 0.40, "level": -0.5}
const LAND := {"rush": 1.25, "hold": 0.20, "hold_secs": 600.0, "up": 1.5, "top": 3.0}
static var SHOPS := ["Big Basket supermarkets", "Seven Hills markets", "Moonlight Fresh shops", "The Railway canteens", "Early Bird supermarkets"]
## The County Pig Show, once a year in September.
const SHOW := {"open": 165.0, "day": 195.0, "prize": [900, 450, 200], "ribbon": 1.6, "least": 60.0}
static var DINNER := [
	"You talked about piglets until the fish was cold.", "The duck was excellent. The karaoke was not.", "You both agreed on one thing: feed is too dear.", "Somebody sang. It was you.",
	"They paid. That worries you a little.", "You swapped photographs of your best pigs. Nobody mentioned the children.",
]

## ---- More ways to grow. When the yard is full, the money is gone or a goal is still far away, there is always something else to do.
## Prices, rents, yields and fees are estimates. What the farmer of a real contract farm earns: Wens pays 200 to 250 yuan a pig (finance.eastmoney.com, 2025).
## One pig brings in-game about what a real one does in dollars, so the fee is about 30 dollars, and a little more here because time is short.
const GROUND_ORDER := ["meadow", "south", "terrace"]
static var GROUND := {
	"meadow": {"name": "The west meadow", "buy": 6000, "rent": 130, "rect": Rect2i(-22, 0, 22, 14), "walk": [], "barns": true, "size": 0.45, "text": "Next to your yard. Room for up to six more barns, or a field until you need it."},
	"south": {"name": "The field across the road", "buy": 8000, "rent": 170, "rect": Rect2i(0, 27, 30, 15), "walk": [Rect2i(19, 23, 3, 4)], "barns": true, "size": 0.60, "text": "Room for up to six barns, with a gate, boots and clothes of its own. Swine fever on one side of the road never reaches the other."},
	"terrace": {"name": "The rice terraces", "buy": 3500, "rent": 80, "rect": Rect2i(0, -30, 30, 24), "walk": [], "barns": false, "size": 1.0, "text": "Too steep for barns. Grow your own pig feed, or rice and vegetables to sell. Muck from your pigs makes everything grow."},
}
const GROUND_DEAL := {"village": 0.45, "back": 0.80, "deposit": 3.0}       # village prices; what you get back; minutes of rent paid first
const CROP_ORDER := ["maize", "rice", "greens"]
static var CROPS := {
	"maize": {"name": "Maize", "cost": 150, "mins": 6.0, "sacks": 84, "cash": 0, "len": 210.0, "text": "Goes into your feed store. What does not fit is sold."},
	"rice": {"name": "Rice", "cost": 180, "mins": 8.0, "sacks": 0, "cash": 1650, "len": 280.0, "text": "The most money, and the longest wait."},
	"greens": {"name": "Vegetables", "cost": 90, "mins": 3.0, "sacks": 0, "cash": 470, "len": 160.0, "text": "Quick money. The village gets the first basket, and likes you for it."},
}
const FIELD := {"pigs": 90.0, "bare": 0.55, "wave": 0.30, "smell": 0.88}      # pigs that feed a whole field; the harvest without any muck; how far prices swing
const HERD_MOST := 900                    # the manager stops building more places here
const MORE := [1.0, 1.15, 1.30]            # places in a barn, by level
const MORE_TOP := 1.60                     # and never more than this, however it is packed
const WARM_KIDS := 1.08

## Raising pigs that belong to somebody else.
static var RAISE := {
	"young": {"name": "Young pigs", "fee": 46, "age": [58.0, 68.0], "text": "From 30 kg to market weight."},
	"half": {"name": "Half-grown pigs", "fee": 25, "age": [98.0, 108.0], "text": "Only the last part. Less money, and sooner."},
}
const RAISING := {"up": 0.30, "ok": 0.03, "fine": 30, "bonus": 0.10, "trust": 0.04, "top": 0.24, "every": 100.0}
const RAISE_BREED := {"ladle": "large_white", "banyan": "landrace", "lantern": "duroc", "comet": "duroc", "cloud": "landrace", "hill": "berkshire"}

## Four permits, in any order. Each opens a new way to earn. Real ones: the disease prevention certificate, the environment permit, the breeding stock licence
## and the slaughter licence. Fees and incomes are estimates.
const PERMIT_ORDER := ["safe", "green", "breeder", "meat"]
static var PERMITS := {
	"safe": {"name": "Clean farm certificate", "fee": 900, "text": "Shows that no illness comes in or goes out.", "opens": "Pearl Island Markets buy from you, for about 30% more than the market."},
	"green": {"name": "Green farm permit", "fee": 700, "text": "Shows that your muck goes to good use and does not trouble the village.", "opens": "You sell fertiliser: $0.35 a minute for every pig you keep."},
	"breeder": {"name": "Breeding licence", "fee": 1200, "text": "Lets you sell pigs for breeding, not only for meat.", "opens": "Breeders order a few of your best pigs, for about twice the price."},
	"meat": {"name": "Meat licence", "fee": 0, "text": "Lets you slaughter and sell your own pork.", "opens": "Your own meat factory, down the road."},
}
const PERMIT := {"wait": 60.0, "village": 0.45, "muck": 0.35, "plant": 2, "company": 3, "mood": 45.0, "mums": {"modern": 8, "village": 3}}    # two permits open the factory land, three the company

## Phone calls. Every one has an answer that costs nothing, and nobody minds when you do not pick up.
const RING := {"first": 100.0, "gap": [110.0, 190.0], "left": 60.0}
## A day's work for somebody else, when there is nothing else you can pay for. An estimate.
const LEND := {"secs": 80.0, "village": 70, "modern": 150}
static var RINGS := {
	"brewer": {"who": "Old Brewery", "line": "We have warm barley left over, and it goes off tonight. Good pig feed. Do you want it?"},
	"wedding": {"who": "Grandma Liu", "line": "My grandson is getting married! We need three fat pigs, and I will not have them from anybody else."},
	"school": {"who": "The village school", "line": "Class 3B has never seen a real pig. May we come and look? They promise not to scream."},
	"melon": {"who": "A melon farmer", "line": "My melons are hungry, and I hear you have muck. Lots of it. May I?"},
	"break": {"who": "A lorry driver", "line": "My engine is dead, right outside your gate, and I have a load of young pigs in the back. Help!"},
	"power": {"who": "The power company", "line": "It is a hot day and everybody has the air conditioning on. Switch off half your fans for two minutes, and we pay you."},
	"star": {"who": "Xiao Mei, two million followers", "line": "Hi hi hi! I film cute animals. Are your pigs cute? Can I come now? I am already at the gate."},
	"hand": {"who": "Crooked Hill Farm", "line": "Two mothers giving birth, one pair of hands. Can you send somebody over for a few minutes? I pay. And there is soup."},
	"student": {"who": "The vet school", "line": "One of our students has to look at real pigs before the exam. She is very careful. Nearly always."},
	"cover": {"who": "Lucky Cat Insurance", "line": "Pigs fall ill. It happens. For a small sum, it does not have to be your problem for the next ten minutes."},
	"film": {"who": "A film crew", "line": "We need a farmyard for one scene. There is a car chase in it. A small one."},
	"bank": {"who": "The village bank", "line": "Quiet day here. Pay back part of your loan now, and we forget a tenth of it."},
	"scales": {"who": "The market inspector", "line": "Somebody bet me that nobody here can guess the weight of a pig. Shall I bring the scales?"},
}

## ---- When the company has outgrown the farm where it began.
## Group plans. Real farms in China sell at 100 to 110 kg, and fatten some pigs to 120 kg or more when the price climbs (The Pig Site, April 2025). Sausages and cured
## meat in the south-west want fat pigs before winter (Mysteel, December 2025). How much each choice changes growth, feed, illness and price is an estimate.
const GROUP_STD := {"feed": "norm", "room": "std", "to": 115}
const GROUP_PICKS := {"feed": ["lean", "norm", "rich", "fine"], "room": ["wide", "std", "tight"], "to": [100, 115, 130]}
static var GROUP := {
	"lean": {"name": "By-products", "pace": 0.91, "cost": 0.95, "text": "Bran, brewery grain and old bread. The feed bill is 5% smaller, and pigs grow 9% slower. Good when pork is cheap."},
	"norm": {"name": "Standard feed", "pace": 1.0, "cost": 1.0, "text": "Maize and soya, as usual."},
	"rich": {"name": "High-energy feed", "pace": 1.10, "cost": 1.05, "text": "Pigs grow 10% faster, and the feed bill is 5% higher. Good when pork is dear."},
	"fine": {"name": "Slow-grown", "pace": 0.90, "cost": 1.05, "text": "Better meat, for up to 5% more a kilo. It takes longer and costs more, and some buyers want nothing else."},
	"wide": {"name": "Roomy", "n": 0.85, "pace": 1.05, "risk": 0.70, "worth": 1.0, "text": "850 pigs on the floor. They grow 5% faster and are ill less often."},
	"std": {"name": "As usual", "n": 1.0, "pace": 1.0, "risk": 1.0, "worth": 1.0, "text": "1,000 pigs on the floor."},
	"tight": {"name": "Packed", "n": 1.15, "pace": 0.94, "risk": 1.40, "worth": 0.98, "text": "1,150 pigs on the floor. They grow 6% slower and are ill more often."},
}
const GROUP_MOST := 140.0          # nobody buys them heavier
const FAT := {"from": 120.0, "less": 0.004, "like": 0.008, "late": 1.25}       # above this weight every kilo brings a little less, or more where people cure their own meat, and costs more feed
const FAT_LIKE := {"sc": 1.0, "hb": 0.5, "gx": 0.5}
const EVEN := {"from": 0.80, "you": 0.04, "team": 0.015, "top": 0.96, "pay": 0.20}      # buyers pay more for a group of the same size
const FLOOR_HELP := {"mash": 150.0, "roast": 180.0, "pen": 900.0, "teach": 45.0}      # a quiet pen, a small pig for a restaurant, treating one pen early; seconds to show your team how
const LITTER := 14
## Orders from big buyers. Live pigs stay in their own region, so a floor fills an order there. A site with a meat plant can fill any.
const ORDER := {"first": 25.0, "gap": [70.0, 120.0], "stay": 170.0, "open": 3, "mine": 3, "fine": 12.0, "lot": 900}
const ORDER_KINDS := ["plain", "heavy", "light", "wide", "fine", "home"]
static var ORDERS := {
	"plain": {"name": "Everyday pork", "lo": 104, "hi": 127, "plus": 0.04, "wants": "Any healthy pigs between 105 and 125 kg."},
	"heavy": {"name": "Sausage and cured meat", "lo": 124, "hi": 142, "plus": 0.06, "wants": "Fat pigs, 125 kg or more."},
	"light": {"name": "Whole roast pig", "lo": 90, "hi": 107, "plus": 0.07, "wants": "Light pigs, no more than 105 kg."},
	"wide": {"name": "Room to move", "lo": 104, "hi": 127, "plus": 0.10, "wants": "Pigs from roomy floors."},
	"fine": {"name": "Slow-grown pork", "lo": 104, "hi": 127, "plus": 0.05, "wants": "Pigs on slow-grown feed."},
	"home": {"name": "An old Chinese breed", "lo": 95, "hi": 142, "plus": 0.10, "wants": "Pigs of any Chinese breed."},
}
## The managers of your sites ring you. Large farms in China wash and heat-dry lorries at the gate (Reuters, July 2019). The prices and what happens next are estimates.
const BOSS_RINGS := ["b_heat", "b_lorry", "b_soy", "b_home", "b_lift", "b_smell", "b_cam", "b_shelf", "b_band", "b_class"]
static var BOSS := {
	"b_heat": "It is boiling hot, and the air washers on the roof cannot keep up. What do we do?",
	"b_lorry": "A pig lorry is at the gate. Nobody has washed it, and the driver says he is in a hurry.",
	"b_soy": "Soya is about to get dearer. We can still buy ten minutes of feed at the old price.",
	"b_home": "Some of my people have not been home for two months. They are asking for a long weekend.",
	"b_lift": "The lift is stuck between two floors with sixty pigs in it. They are calm. The lift operator is not.",
	"b_smell": "The village behind us can smell the site when the wind turns. Somebody has painted a banner.",
	"b_cam": "The camera on floor %d hears coughing. The vet says it is dust. Whom do we believe?",
	"b_shelf": "A supermarket has empty shelves tonight. They want our group of %d kg pigs now, and pay 7%% more.",
	"b_band": "The night shift has started a band. They would like to play for the pigs.",
	"b_class": "The farming college asks if forty students may work here for a while. They are very keen.",
}

# ---------------------------------------------------------------- moving and changing buildings, see moving.gd. Estimates.
## Part of the first price for picking a building up, the least it costs, a new gate, what a tile gives back, and the same for a company building.
const MOVE := {"part": 0.10, "least": 50.0, "gate": 50, "back": 0.5, "site": 0.10}
