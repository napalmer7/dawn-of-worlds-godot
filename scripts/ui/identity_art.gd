extends Control
## Deterministic native illustrations; no network or simulation RNG is used.
const TINCTURES = {"Or":"dfbf7c","Argent":"e3e9ed","Gules":"a43f4b","Azure":"315c91","Vert":"2b796a","Sable":"172234","Purpure":"775091"}
var data = {}
var kind = "heraldry"

static func design(record: Dictionary, style: String) -> Dictionary:
	var seed_value = absi(str(record.get("id",record.get("name","identity"))).hash())
	var source = record.get("color",record.get("banner_color","657d96"))
	var primary: Color = source if source is Color else Color.html(str(source) if not str(source).is_empty() else "657d96")
	var charge = "Radiant Sun"
	var secondary = Color("e4c98f")
	if style == "heraldry":
		var arms: Dictionary = record.get("heraldry",{})
		primary = Color(TINCTURES.get(arms.get("field","Azure"),"315c91"))
		secondary = Color(TINCTURES.get(arms.get("secondary","Or"),"dfbf7c"))
		if primary == secondary: secondary = Color("172234") if primary.get_luminance() > 0.5 else Color("e3e9ed")
		charge = arms.get("charge","Radiant Sun")
	elif style == "deity":
		var domain = str(record.get("domain","")).to_lower()
		charge = ["Radiant Sun","Elder Oak","Obsidian Eye","Wyvern","Anvil","Crossed Swords"][seed_value % 6]
		if "sun" in domain: charge = "Radiant Sun"
		elif "earth" in domain: charge = "Anvil"
		elif "growth" in domain or "nature" in domain: charge = "Elder Oak"
		elif "shadow" in domain: charge = "Obsidian Eye"
	return {"seed":seed_value,"primary":primary,"secondary":secondary,"charge":charge,"skin":str(record.get("carapace_or_skin","Normal")).to_lower(),"archetype":record.get("archetype_id",""),"limbs":str(record.get("limbs","")).to_lower(),"senses":str(record.get("sensory","")).to_lower(),"stature":record.get("stature","Medium")}

func configure(record: Dictionary, style: String) -> void:
	kind = style
	data = design(record,style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),color)

func _draw() -> void:
	if data.is_empty(): return
	var scale_value = minf(size.x / 160.0,size.y / 196.0)
	draw_set_transform((size - Vector2(160,196) * scale_value) / 2.0,0,Vector2(scale_value,scale_value))
	if kind == "portrait": _portrait()
	elif kind == "deity":
		draw_circle(Vector2(80,93),70,data.primary.darkened(0.7))
		draw_arc(Vector2(80,93),70,0,TAU,80,data.secondary,2,true)
		draw_arc(Vector2(80,93),61,0,TAU,80,data.primary.lightened(0.25),1,true)
		for ray in 12:
			var angle = ray * TAU / 12
			var at = Vector2(80,93) + Vector2.from_angle(angle)*66
			draw_circle(at,2,data.secondary)
		_charge(data.charge,Vector2(80,93),0.8,data.secondary)
	else:
		# Pennant, shield and field follow stored tinctures and charge.
		_poly([Vector2(16,12),Vector2(144,12),Vector2(140,185),Vector2(80,171),Vector2(20,185)],data.primary.darkened(0.35))
		draw_line(Vector2(11,12),Vector2(149,12),data.secondary,4,true)
		var shield = [Vector2(30,29),Vector2(130,29),Vector2(130,91),Vector2(119,127),Vector2(80,157),Vector2(41,127),Vector2(30,91),Vector2(30,29)]
		_poly(shield,data.primary)
		draw_polyline(PackedVector2Array(shield),data.secondary,3,true)
		_charge(data.charge,Vector2(80,83),0.68,data.secondary)
		draw_line(Vector2(38,167),Vector2(80,157),data.secondary.darkened(0.2),1,true)
		draw_line(Vector2(80,157),Vector2(122,167),data.secondary.darkened(0.2),1,true)
	draw_set_transform(Vector2.ZERO)

func _charge(charge: String, center: Vector2, factor: float, color: Color) -> void:
	if charge == "Radiant Sun":
		draw_circle(center,22*factor,color)
		for ray in 12:
			var direction = Vector2.from_angle(ray*TAU/12)
			draw_line(center+direction*28*factor,center+direction*42*factor,color,3,true)
	elif charge == "Elder Oak":
		draw_line(center+Vector2(0,0),center+Vector2(0,44)*factor,color,7*factor,true)
		for branch in [Vector2(-21,-1),Vector2(21,-1),Vector2(0,-24)]: draw_circle(center+branch*factor,25*factor,color)
	elif charge == "Anvil":
		var shape = []
		for p in [Vector2(-44,-20),Vector2(30,-20),Vector2(45,-12),Vector2(15,0),Vector2(12,24),Vector2(29,34),Vector2(-30,34),Vector2(-13,24),Vector2(-14,-2),Vector2(-35,-7)]: shape.append(center+p*factor)
		_poly(shape,color)
	elif charge == "Obsidian Eye":
		var shape = []
		for p in [Vector2(-45,0),Vector2(-22,-22),Vector2(0,-29),Vector2(22,-22),Vector2(45,0),Vector2(22,22),Vector2(0,29),Vector2(-22,22)]: shape.append(center+p*factor)
		_poly(shape,color)
		draw_circle(center,14*factor,data.primary.darkened(0.3))
		draw_circle(center,5*factor,color)
	elif charge == "Crossed Swords":
		for sign_value in [-1,1]:
			draw_line(center+Vector2(-31*sign_value,38)*factor,center+Vector2(33*sign_value,-38)*factor,color,5*factor,true)
			draw_line(center+Vector2(-36*sign_value,17)*factor,center+Vector2(-13*sign_value,36)*factor,color,4*factor,true)
	else:
		var shape = []
		for p in [Vector2(-45,-32),Vector2(-12,-13),Vector2(-6,-40),Vector2(8,-17),Vector2(42,-35),Vector2(31,8),Vector2(9,1),Vector2(13,27),Vector2(36,33),Vector2(9,44),Vector2(-6,27),Vector2(-14,3),Vector2(-35,13)]: shape.append(center+p*factor)
		_poly(shape,color)
		draw_circle(center+Vector2(5,-20)*factor,7*factor,color)

func _portrait() -> void:
	draw_rect(Rect2(0,0,160,196),data.primary.darkened(0.78))
	for i in 7: draw_line(Vector2(i*28-40,196),Vector2(i*28+30,0),data.primary.darkened(0.5),1,true)
	var skin = Color("bd967a")
	if "scal" in data.skin or "amphib" in data.skin: skin = Color("639b84")
	elif "chitin" in data.skin: skin = Color("8b779f")
	elif "necrotic" in data.skin: skin = Color("9fa6a6")
	elif "photosynth" in data.skin: skin = Color("8bbd88")
	elif "basalt" in data.skin: skin = Color("6f7c8f")
	elif "crystal" in data.skin: skin = Color("94bfd5")
	_poly([Vector2(13,196),Vector2(25,150),Vector2(57,134),Vector2(103,134),Vector2(135,150),Vector2(147,196)],data.primary.lightened(0.15))
	if "wing" in data.limbs:
		_poly([Vector2(25,151),Vector2(3,60),Vector2(41,108),Vector2(54,141)],data.secondary.darkened(0.3))
		_poly([Vector2(135,151),Vector2(157,60),Vector2(119,108),Vector2(106,141)],data.secondary.darkened(0.3))
	draw_circle(Vector2(80,86),45,skin.darkened(0.2))
	_poly([Vector2(39,78),Vector2(46,116),Vector2(64,137),Vector2(96,137),Vector2(114,116),Vector2(121,78)],skin)
	if data.archetype == "elves":
		_poly([Vector2(43,74),Vector2(19,53),Vector2(30,96),Vector2(44,104)],skin)
		_poly([Vector2(117,74),Vector2(141,53),Vector2(130,96),Vector2(116,104)],skin)
	if "chitin" in data.skin:
		_poly([Vector2(45,66),Vector2(34,21),Vector2(65,50),Vector2(80,38),Vector2(96,50),Vector2(127,21),Vector2(116,68)],skin.lightened(0.15))
	elif not "scal" in data.skin and not "necrotic" in data.skin:
		_poly([Vector2(36,84),Vector2(42,47),Vector2(76,29),Vector2(115,44),Vector2(125,83),Vector2(99,58),Vector2(64,65)],Color("344150"))
	var eyes = Color("dce8d6") if "arcane" not in data.senses else Color("88e1e0")
	for x in [61,99]:
		draw_line(Vector2(x-7,88),Vector2(x+7,88),eyes,4,true)
		draw_circle(Vector2(x,88),2,Color("172234"))
	draw_line(Vector2(80,96),Vector2(77,110),skin.darkened(0.35),2,true)
	draw_line(Vector2(68,121),Vector2(92,121),skin.darkened(0.4),2,true)
	if data.archetype == "dwarves":
		_poly([Vector2(47,108),Vector2(79,122),Vector2(113,108),Vector2(107,158),Vector2(80,180),Vector2(53,158)],Color("5b4c43"))
	if "scal" in data.skin or "chitin" in data.skin:
		for x in [51,69,87,105]: draw_arc(Vector2(x,104),6,0,PI,8,skin.darkened(0.3),1,true)
	draw_line(Vector2(41,169),Vector2(78,189),data.secondary,2,true)
	draw_line(Vector2(119,169),Vector2(82,189),data.secondary,2,true)