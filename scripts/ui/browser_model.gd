extends RefCounted
## Browser view data is rebuilt from live records and excludes foreign strategy.
const Common = preload("res://scripts/simulation/miracle_rules.gd")
const Learning = preload("res://scripts/simulation/learning_rules.gd")
const Evolution = preload("res://scripts/simulation/evolution_rules.gd")
const NAMES = {"martial":"Warfare", "agriculture":"Agriculture", "philosophy":"Knowledge", "arcane":"Arcane", "naval":"Naval"}

static func research_entry_visible(entry: Dictionary, registry: Node) -> bool:
	if entry.get("category", "") != "research" and not entry.get("action", "") in ["advance_civ", "natural_research", "learning_disrupted"]: return true
	var id = str(entry.get("civ_id", ""))
	if not id.is_empty(): return Common.find(registry.civilizations,id).get("creator_deity_id", "") == "player_deity"
	return entry.get("deity_id", "") == "player_deity"

static func civilization(id: String, registry: Node, cells: Array, deities: Array) -> Dictionary:
	var civ = Common.find(registry.civilizations, id)
	if civ.is_empty(): return {}
	var race = Common.find(registry.races, civ.race_id)
	var capital = Common.find(registry.cities, civ.capital_city_id)
	var founder = Common.find(deities, civ.creator_deity_id)
	var population = 0
	var settlements = []
	for city in registry.cities:
		if city.civ_id == id:
			population += int(city.population)
			settlements.append({"name":city.name,"population":int(city.population),"ruined":bool(city.is_ruined),"cell_index":int(city.cell_index)})
	var territory = cells.filter(func(cell): return cell.get("civ_id", "") == id).size()
	var appearance = {}
	for key in ["id","name","archetype_id","category","carapace_or_skin","stature","limbs","locomotion","sensory","banner_color"]: appearance[key] = race.get(key, "")
	var adaptations = []
	for entry in race.get("evolutions", []): adaptations.append(Evolution.PRESETS[entry.preset].name)
	var result = {"id":id,"name":civ.name,"art":{"id":id,"name":civ.name,"heraldry":civ.heraldry.duplicate(true),"color":civ.color},"portrait":appearance,"race":race.name,"founder":founder.get("name","Unknown"),"founder_id":civ.creator_deity_id,"capital":capital.get("name","No surviving capital"),"capital_index":int(capital.get("cell_index",-1)),"population":population,"alignment":int(civ.alignment),"fallen":civ.get("is_extinct",false),"territory":territory,"settlements":settlements,"myth":race.get("myth","The founding stories have not yet been recorded."),"culture":race.get("culture","The customs of this people are still taking shape."),"traits":race.traits.duplicate(),"adaptations":adaptations,"profile":"%s · %s · %s\n%s · %s\nLifespan %d years · %s\nSociety: %s · Thought: %s\nHomelands: %s" % [race.carapace_or_skin,race.stature,race.limbs,race.get("locomotion","Normal Bipedal Gait"),race.get("sensory","Normal Trichromatic Vision"),race.lifespan_years,race.metabolism,race.societal_behavior,race.intelligence_level,", ".join(race.get("favored_biomes",[]))],"private":{}}
	if civ.creator_deity_id == "player_deity": result.private = _strategy(civ, race, registry, cells)
	return result

static func _strategy(civ: Dictionary, race: Dictionary, registry: Node, cells: Array) -> Dictionary:
	var learning = Learning.metadata(civ)
	var rows = []
	for branch in Learning.BRANCHES:
		var progress = learning.learning_progress[branch]
		var threshold = Learning.THRESHOLDS[int(civ.tech_tiers[branch])]
		var target_name = "Selected path complete"
		var definition = registry.get_parent().get_node("TechTree").tree_definition(branch)
		var rules = definition.rules
		var prefix = definition.prefix
		var meta = rules.metadata(civ)
		var path = meta[prefix + "_study_path"]
		var target = rules.next_node(civ,path)
		if path != definition.primary:
			progress = meta[prefix+"_study_progress"][target] if not target.is_empty() else 0
			threshold = rules.THRESHOLDS[rules.NODES[target].depth] if not target.is_empty() else 0
		if not target.is_empty(): target_name = rules.NODES[target].name
		rows.append("%s · %s\n%s · Last gain +%d" % [NAMES[branch],target_name,"%d/%d study" % [progress,threshold] if threshold > 0 else "Selected path complete",learning.learning_last_gains[branch]])
	var status = "Natural learning · Focus: %s · Last studied round %d\nWarfare doctrine: %s · Arcane tradition: %s" % [NAMES.get(learning.learning_focus,"Automatic / none"),learning.learning_last_round,Learning.Warfare.PATHS[civ.get("warfare_doctrine","metallurgy")],Learning.Arcane.PATHS[civ.get("arcane_tradition","mage")]]
	var discoveries = []
	for id in civ.get("warfare_discoveries",[]): discoveries.append(Learning.Warfare.NODES[id].name)
	for id in civ.get("arcane_discoveries",[]): discoveries.append(Learning.Arcane.NODES[id].name)
	for id in civ.get("knowledge_discoveries",[]): discoveries.append(Learning.Knowledge.NODES[id].name)
	status += "\nKnowledge policy: " + Learning.Knowledge.PATHS[civ.get("knowledge_policy","writing")]
	status += "\nAgriculture policy: " + Learning.Agriculture.PATHS[civ.get("agriculture_policy","cultivation")]
	status += "\nNaval policy: " + Learning.Naval.PATHS[civ.get("naval_policy","navigation")]
	for id in civ.get("agriculture_discoveries",[]): discoveries.append(Learning.Agriculture.NODES[id].name)
	for id in civ.get("naval_discoveries",[]): discoveries.append(Learning.Naval.NODES[id].name)
	var cities = []
	for city in registry.cities:
		if city.civ_id == civ.id:
			var multiplier = Learning.Arcane.growth_multiplier(civ,race,cells[int(city.cell_index)].terrain)
			cities.append("%s · Wealth %d · Last growth +%d · Arcane growth ×%.2f" % [city.name,city.get("wealth",0),city.get("last_growth",0),multiplier])
			cities[-1] += " · Agriculture growth ×%.2f · Coastal trade +%d" % [Learning.Agriculture.growth_multiplier(civ,race,cells[int(city.cell_index)].terrain),Learning.Naval.wealth_income(civ,cells[int(city.cell_index)],cells)]
	var chapters = []
	for order in registry.orders:
		if order.civ_id == civ.id: chapters.append(order.name)
	return {"status":status,"rows":rows,"discoveries":", ".join(discoveries),"skills":"Racial military %+d · Growth affinity %.2f× · Research affinity %.2f×" % [race.military_bonus,race.get("procreation_rate",1.0),race.get("tech_affinity",1.0)],"cities":cities,"chapters":chapters}

static func deity(id: String, registry: Node, deities: Array) -> Dictionary:
	var god = Common.find(deities,id)
	if god.is_empty(): return {}
	var profile: Dictionary = god.get("ai_profile",{})
	var realms = []
	for civ in registry.civilizations:
		if civ.creator_deity_id == id: realms.append({"id":civ.id,"name":civ.name})
	var personality = {}
	for key in ["aggression","patience","curiosity"]:
		if profile.has(key): personality[key] = int(profile[key])
	return {"id":id,"name":god.name,"art":{"id":id,"name":god.name,"domain":god.domain,"color":god.color},"title":god.get("title","Deity"),"domain":god.domain,"power":god.power,"thrift":god.get("thrift",0),"realms":realms,"myth":profile.get("myth",god.domain),"ethos":profile.get("ethos","Your will shapes the world's unfolding story."),"traits":profile.get("traits",[]).duplicate(),"personality":personality,"private":{}}
