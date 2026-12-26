extends RefCounted

## What the people behind bars, stoves and stalls hand over, by npc_id. Data only: net/counters.gd runs it.
## Food is eaten on the spot. It heals a share of the health at once, and "bonus" uses the words of talents and gear.
## A meal from the own stove is always better. net/homestead.gd keeps the meal somebody still feels.

const DISHES := {
	"dish_noodles": {"name": "House Noodles", "price": 12, "heal": 0.5, "minutes": 10, "bonus": {"speed": 0.05}, "text": "5% faster on your feet"},
	"dish_long_noodles": {"name": "Long Haul Noodles", "price": 24, "heal": 0.7, "minutes": 10, "bonus": {"health": 20.0}, "text": "20 more health"},
	"dish_dumplings": {"name": "Dock Dumplings", "price": 28, "heal": 0.6, "minutes": 10, "bonus": {"gun": 0.05}, "text": "5% stronger guns"},
	"dish_singing_salad": {"name": "Singing Salad", "price": 30, "heal": 0.4, "minutes": 10, "bonus": {"power": 0.06, "flux": 10.0}, "text": "6% stronger powers and 10 more flux"},
	"dish_soup": {"name": "Miner's Soup", "price": 10, "heal": 0.5, "minutes": 10, "bonus": {"health": 15.0}, "text": "15 more health"},
	"dish_thick_soup": {"name": "Double Shift Soup", "price": 22, "heal": 0.7, "minutes": 10, "bonus": {"melee": 0.06}, "text": "6% stronger blades"},
	"dish_hearth_soup": {"name": "Hearth Soup", "price": 10, "heal": 0.5, "minutes": 10, "bonus": {"shield": 15.0}, "text": "15 more shield"},
	"dish_soup_cake": {"name": "Cake Made of Soup Things", "price": 26, "heal": 0.6, "minutes": 10, "bonus": {"xp": 0.06}, "text": "6% more experience"},
	"dish_root_stew": {"name": "Mostly Root Stew", "price": 14, "heal": 0.6, "minutes": 10, "bonus": {"regen": 0.5}, "text": "small wounds close by themselves"},
	"dish_tea": {"name": "Tea Without Questions", "price": 8, "heal": 0.3, "minutes": 10, "bonus": {"flux": 10.0}, "text": "10 more flux"},
	"dish_quiet_one": {"name": "The Quiet One", "price": 20, "heal": 0.2, "minutes": 10, "bonus": {"power": 0.05}, "text": "5% stronger powers"},
	"dish_all_clear": {"name": "All Clear", "price": 26, "heal": 0.2, "minutes": 10, "bonus": {"crit_chance": 0.03}, "text": "3% more critical hits"},
	"dish_brown": {"name": "The Brown One", "price": 9, "heal": 0.2, "minutes": 10, "bonus": {"resist": 0.03}, "text": "3% less damage taken"},
	"dish_other_brown": {"name": "The Other Brown One", "price": 18, "heal": 0.2, "minutes": 10, "bonus": {"melee": 0.05}, "text": "5% stronger blades"},
	"dish_supper": {"name": "Always Supper", "price": 14, "heal": 0.6, "minutes": 10, "bonus": {"health": 20.0}, "text": "20 more health"},
	"dish_312_broth": {"name": "Broth From 3:12", "price": 26, "heal": 0.5, "minutes": 10, "bonus": {"power": 0.06}, "text": "6% stronger powers"},
	"dish_last_soup": {"name": "Soup of the Last Table", "price": 16, "heal": 0.8, "minutes": 10, "bonus": {"regen": 0.5}, "text": "small wounds close by themselves"},
	"dish_house_drink": {"name": "On the House", "price": 0, "heal": 0.2, "minutes": 3, "bonus": {"speed": 0.03}, "text": "3% faster on your feet"},
	"dish_last_year": {"name": "Last Year", "price": 24, "heal": 0.2, "minutes": 10, "bonus": {"crit_chance": 0.03}, "text": "3% more critical hits"},
	"dish_water": {"name": "First Cup of Well Water", "price": 0, "heal": 0.35, "minutes": 3, "bonus": {"regen": 0.3}, "text": "small wounds close by themselves"},
	"dish_cold_flask": {"name": "Cold Flask", "price": 8, "heal": 0.5, "minutes": 10, "bonus": {"speed": 0.04}, "text": "4% faster on your feet"},
}

## "menu" is eaten here, "goods" go into the bag as [item, price], and "buys" takes materials at the usual price.
const COUNTERS := {
	"meridian_yarafinch": {"ask": "What is hot today?", "menu": ["dish_noodles", "dish_long_noodles", "dish_dumplings", "dish_singing_salad"], "goods": [["ration_pack", 9]], "line": "Sit, stand, lean, I do not mind. Eat it while it is hot."},
	"meridian_margueriteoyelaran": {"ask": "What are you pouring?", "menu": ["dish_tea", "dish_quiet_one", "dish_all_clear"], "line": "Three bottles have a name. The others have a history."},
	"cinder_sableokoro": {"ask": "Is there soup?", "menu": ["dish_soup", "dish_thick_soup"], "goods": [["ration_pack", 9]], "line": "There is soup. Bowls are by the door, and they come back by the door."},
	"frosthollow_beaquist": {"ask": "What is on the stove?", "menu": ["dish_hearth_soup", "dish_soup_cake"], "goods": [["ration_pack", 9]], "line": "Soup. And since you ask so nicely, it is somebody's birthday somewhere."},
	"glowmire_dovharrow": {"ask": "I could eat some stew", "menu": ["dish_root_stew"], "line": "One bowl each. The tree counts."},
	"rustfall_perrinosei": {"ask": "What is there to drink?", "menu": ["dish_brown", "dish_other_brown"], "line": "The brown one, or the other brown one. People have strong opinions."},
	"rustfall_nadiaroan": {"ask": "A cup of water, please", "menu": ["dish_water", "dish_cold_flask"], "line": "The first cup is free. The flask is for the road, and the road costs."},
	"rustfall_teolindqvist": {"ask": "Show me the table", "goods": [["scrap_metal", 4], ["copper_wire", 5], ["circuit_board", 24], ["fuel_cell", 40], ["repair_kit", 18]], "buys": true, "line": "Sky iron, sky wire, sky boards. I buy, too."},
	"meridian_jinokoro": {"ask": "Which of them are for sale?", "goods": [["seed_lampfruit", 12], ["seed_nightcap", 9], ["seed_brineleaf", 7]], "line": "Those three. Keep them in the dark until you plant them."},
	"glowmire_casimirbold": {"ask": "Do you have seeds?", "goods": [["seed_sunroot", 6], ["seed_ashbean", 7], ["seed_rustgourd", 9], ["seed_rimeberry", 9]], "line": "Seeds from four worlds. The labels are correct. The maps, I make no promises."},
	"nocturne_tamsinoyelaran": {"ask": "What is for supper?", "menu": ["dish_supper", "dish_312_broth"], "goods": [["ration_pack", 9]], "line": "Supper. It is always supper."},
	"nocturne_casshalloran": {"ask": "What are you pouring?", "menu": ["dish_house_drink", "dish_last_year"], "line": "First one is on the house. The second one has a price, like everything after midnight."},
	"wei": {"ask": "May I have some soup?", "menu": ["dish_last_soup"], "line": "Sit. Eat first, then talk. In that order."},
	"cinder_petralind": {"ask": "Can you weigh something for me?", "buys": true, "line": "Ore, metal, glass, whatever you dug up. I weigh it, I pay for it, and I write nothing down."},
}


