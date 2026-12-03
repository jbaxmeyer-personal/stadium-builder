class_name Stand
extends RefCounted
## A stand along one pitch side. Geometry is in local coords:
##   u = position along the side (0 = pitch corner, left-to-right / top-to-bottom)
##   v = rows outward from the pitch edge (0 = row touching the touchline)
## Rows [setback, setback+depth) are the stand; the concourse sits right behind it.
##
## Corner stands (side NW/NE/SW/SE) fill the square between two side stands.
## They use (a, b) = tiles outward in x and in y from the pitch corner; a tile's
## row is max(a, b), so tiers step up diagonally. A corner is depth x depth
## tiles; offset is always 0 and length always equals depth.

const SIDES := ["N", "E", "S", "W"]
const CORNERS := ["NW", "NE", "SW", "SE"]
const ROOF_STYLES := ["cantilever", "gable", "shed", "barrel", "truss", "mast", "membrane", "translucent", "solar", "sawtooth", "open"]
const FACADES := ["concrete", "brick", "glass", "steel", "club", "fins", "panels", "arcade", "painted", "heritage", "stacked", "ribs"]
## Cosmetic add-ons each stand can switch on and off, with their defaults.
##   name: lettering on the stand (text "" = the stand's own name)
##   flags: flagpoles along the roof   lights: an LED strip along the roof edge
##   clock: a clock on the roof        banners: fan banners along the front
const EXTRAS := {
	"name": { "on": false, "text": "", "line2": "", "where": "roof", "size": "M", "scale": 1.0, "color": "", "lit": true,
		"mount": "letters", "font": "classic", "depth": 0.08, "panel": "", "light": "", "light_color": "", "align": "centre" },
	"flags": { "on": false },
	"lights": { "on": false },
	"clock": { "on": false },
	"banners": { "on": false },
	"logo": { "on": false, "size": "M", "where": "centre", "lit": true, "mount": "flat", "light": "", "scale": 0.0 },
	"seats": { "pattern": "plain", "text": "", "color2": "", "u": 0.5, "tier": 0, "scale": 1.0 },
	"display": { "giant": "auto", "flag": "stripes", "spread": 0.6 },
	"uplight": { "on": false, "color": "", "spacing": 4.0 },
	"tier_front": { "style": "paint", "color": "", "text": "" },
	"windows": { "style": "default", "frame": "", "lit": true },
	"split": { "height": 0.0, "mat": "glass", "color": "" },
	"age": { "years": 0.0 },
	"entrances": { "style": "auto", "color": "", "text": "TURNSTILES" },
	"detail": { "seat_style": "tipup", "back": "standard", "aisles": -1, "rail": "", "nosing": "", "barrier": "", "steps": "", "boxes": false, "box_every": 2, "voms": -1, "front_style": "wall", "box_glass": "", "services": false, "open_back": false, "end_walls": "angled", "base_h": 1.2 },
	"roof_shape": { "reach": 1.0, "tilt": 1.0, "fascia_h": 0.55, "columns": "round", "pylons": "none", "pylon_count": 2, "pylon_h": 1.0, "top_truss": "none", "truss_h": 1.0, "edge": "straight", "ends": "open", "clear_strip": 0.0, "back": "open", "own_height": false },
	"paint": { "roof": "", "fascia": "", "steel": "", "wall": "", "trim": "", "band": "", "front": "", "pylon": "", "glow": "", "base": "",
		"base_mat": "", "roof_mat": "", "fascia_mat": "", "steel_mat": "", "wall_mat": "", "trim_mat": "", "band_mat": "", "front_mat": "", "pylon_mat": "" },
}
const LOGO_WHERE := ["centre", "left", "right"]
const CREST_MOUNTS := ["flat", "solid"]
const COLUMN_STYLES := ["round", "ibeam", "lattice", "none"]
## Finishes a player can give any part of a stand ("" = the part's default).
const FINISHES := ["concrete", "precast", "render", "plaster", "brick", "sandstone", "granite", "wood", "cladding",
	"metal_sheet", "corrugated", "steel_plate", "tiles", "rusty", "glass", "paint", "etfe", "etfe_ribs"]
## Steel on top of the roof: girders front to back, one long girder along the front, or a space frame.
const TOP_TRUSSES := ["none", "cross", "long", "space_frame"]
const ROOF_EDGES := ["straight", "wave", "arch", "sawtooth"]
const ROOF_ENDS := ["open", "closed", "glazed", "cranked"]
## Structure that carries the roof from outside the stand.
const PYLON_STYLES := ["none", "steel_pylon", "lattice_tower", "concrete_tower", "a_frame", "box_girder"]
## Signs placed on a stand's walls (cosmetic), kept in extras["signs"] as a list.
const SIGN_KINDS := ["text", "crest", "banner", "player", "mural"]
const SIGN_SURFACES := ["back", "end_left", "end_right", "inner_left", "inner_right", "front", "tier"]
const SIGN_DEFAULTS := { "kind": "text", "surface": "back", "u": 0.5, "v": 0.5, "scale": 1.0, "text": "", "line2": "",
	"mount": "letters", "font": "future", "depth": 0.08, "color": "", "panel": "", "light": "none", "light_color": "",
	"pattern": "stripes", "count": 1, "seed": 0, "fill": false }
const BANNER_PATTERNS := ["stripes", "halves", "hoops", "crest", "plain", "fans", "waves", "sunburst"]
const SEAT_STYLES := ["tipup", "bucket", "padded", "bench"]
const SEAT_BACKS := ["low", "standard", "high"]
const SEAT_PATTERNS := ["plain", "stripes", "blocks", "checks", "mosaic", "text", "crest"]
const NAME_WHERE := ["roof", "roof_top", "wall", "tier"]
const SIGN_MOUNTS := ["painted", "letters", "panel", "box", "frame"]
const SIGN_FONTS := ["classic", "future", "narrow", "blocks", "rocket", "high", "pixel"]
const SIGN_LIGHTS := ["", "none", "flood", "halo", "inside", "neon"]
const SIGN_ALIGNS := ["left", "centre", "right"]
const NAME_SIZES := ["S", "M", "L"]
const CORNER_SHAPES := ["square", "rounded"]

var side: String = "N"
var type_id: String = "seated"
var offset: int = 0
var length: int = 1
var depth: int = 1     # ground tiles deep; each tile holds ROWS_PER_TILE rows of seats
var roof_lights := false   # floodlights fitted along the roof's front edge (needs a roof)
var paving := ""   # cosmetic: this stand's concourse paving (a path item id), "" = the ground's choice
var tier_seats: Array = []   # seating of each tier (type ids); missing or "" = type_id (tier 0's)
var short: int = 0     # seat rows left off the back tile (0 .. ROWS_PER_TILE - 1): a back walkway
var setback: int = 0
## The seating's shape: rake (degrees; shallow is cheap but far, steep is close
## but intimidating), front height above the pitch (metres-ish), and extra
## concourse behind the stand (tiles) for walking room and vendors.
var rake: float = 24.0
var plinth: float = 0.35
var concourse_extra: int = 0
var overhang: int = 0  # rows each upper tier reaches out over the one below (cantilevered tiers)
var gates: int = -1    # turnstile entrances; -1 = one per 7 tiles of frontage
# Cosmetic only (the sim ignores these):
var roof: String = "open"   # a new stand starts open to the sky
var seat_color: String = ""   # html colour; "" = default for the type / club
var facade: String = "concrete"  # cosmetic cladding on the back and end walls
var tiers: int = 1            # 1 = single tier; upper tiers stack above with their own concourse level
var shape: String = "square"  # corners only: "square" or "rounded" (quarter-circle outer edge)
var oval_n := 0.0            # > 0: part of an oval bowl (all stands share one curve; see Layout.oval)
var oval_ends := 0           # rows from the goal lines to the oval's front, at the ends
var oval_sides := 0          # rows from the touchlines to the oval's front, at the sides
var oval_pitch := Vector2i.ZERO   # the pitch's size (an oval stand counts its places from its real tiles)
var _oval_cache := {}
var bow: int = 0              # side stands: rows the middle bows back from the pitch (0 = straight), for ovals
var curve: int = 0            # side stands: tiles of depth lost towards each end, so the back curves round (oval outside, square inside) and the ends are lower
var building: int = 0         # home matches left until it opens (construction time; 0 = open)
var wear: int = 0             # seasons since built or refurbished: older stands cost more to keep up
var away: bool = false       # set aside for visiting fans (they fill its empty places)
var price_adj: float = 0.0    # this stand's tickets vs its type's price: -0.5 = half price, +0.5 = 50% dearer
var sponsor: String = ""      # a naming-rights sponsor for this stand alone ("" = none)
var roundness: float = 1.0    # rounded corners: 1 = a quarter circle, towards 0 = squarer with a tight radius
var extras: Dictionary = {}   # cosmetic add-ons, only what differs from EXTRAS defaults


## Aisles and vomitories (shared by the sim and the renderer so they agree).
## An aisle is a strip of steps up the stand; a vomitory is a slot cut into
## the seating right beside one, so fans come out of the tunnel onto the stairs.
const AISLE_HALF := 0.21
const VOM_HALF := 0.6


## How many aisles: the player's number, or one every 7 m.
func aisle_count(L: float) -> int:
	var a := int(extra("detail")["aisles"])
	return a if a >= 0 else maxi(1, int(L / 7.0))


## Where the aisles run: distances along the stand, evenly spaced.
func aisle_us(L: float) -> Array[float]:
	var out: Array[float] = []
	var n := aisle_count(L)
	for g in n:
		out.append((g + 0.5) * L / n)
	return out


## Where a vomitory may sit: just to either side of each aisle (distances
## along the stand, in order).
func vom_slots(L: float) -> Array[float]:
	var out: Array[float] = []
	for u in aisle_us(L):
		for e in [-1.0, 1.0]:
			var c: float = u + e * (AISLE_HALF + VOM_HALF + 0.02)
			if c >= VOM_HALF and c <= L - VOM_HALF:
				out.append(c)
	out.sort()
	return out


## The spots automatic placement uses first: one beside each aisle (on
## alternate sides, so neighbours don't bunch up); then the other sides.
func vom_slots_preferred(L: float) -> Array[float]:
	var first: Array[float] = []
	var rest: Array[float] = []
	var aus := aisle_us(L)
	var d := AISLE_HALF + VOM_HALF + 0.02
	for g in aus.size():
		var pref := 1.0 if g % 2 == 0 else -1.0
		var a := aus[g] + pref * d
		var b := aus[g] - pref * d
		var a_ok := a >= VOM_HALF and a <= L - VOM_HALF
		var b_ok := b >= VOM_HALF and b <= L - VOM_HALF
		if a_ok:
			first.append(a)
			if b_ok:
				rest.append(b)
		elif b_ok:
			first.append(b)
	return first + rest


## The wall signs on this stand, defaults filled in.
func signs() -> Array:
	var out := []
	for d in extras.get("signs", []):
		var o: Dictionary = SIGN_DEFAULTS.duplicate()
		o.merge(d, true)
		out.append(o)
	return out


## An add-on's settings, defaults filled in.
func extra(key: String) -> Dictionary:
	var out: Dictionary = (EXTRAS[key] as Dictionary).duplicate()
	if extras.has(key):
		out.merge(extras[key], true)
	return out


static func make(p_side: String, p_type: String, p_offset: int, p_length: int, p_depth: int, p_setback := 0) -> Stand:
	var s := Stand.new()
	s.side = p_side
	s.type_id = p_type
	s.offset = p_offset
	s.length = p_length
	s.depth = p_depth
	s.setback = p_setback
	if s.is_corner():
		s.offset = 0
		s.length = p_depth
	return s


static func make_corner(p_corner: String, p_type: String, p_depth: int) -> Stand:
	return make(p_corner, p_type, 0, p_depth, p_depth)


func is_corner() -> bool:
	return side.length() == 2


func label() -> String:
	return "%s %s" % [side, type_id]


static func side_length(p_side: String, pitch: Rect2i) -> int:
	if p_side.length() == 2:
		return 1
	return pitch.size.x if p_side == "N" or p_side == "S" else pitch.size.y


## Corner coords: a tiles outward in x, b tiles outward in y from the pitch corner.
static func corner_to_grid(corner: String, pitch: Rect2i, a: int, b: int) -> Vector2i:
	var x := pitch.position.x - 1 - a if corner.ends_with("W") else pitch.end.x + a
	var y := pitch.position.y - 1 - b if corner.begins_with("N") else pitch.end.y + b
	return Vector2i(x, y)


static func local_to_grid(p_side: String, pitch: Rect2i, u: int, v: int) -> Vector2i:
	match p_side:
		"N": return Vector2i(pitch.position.x + u, pitch.position.y - 1 - v)
		"S": return Vector2i(pitch.position.x + u, pitch.end.y + v)
		"W": return Vector2i(pitch.position.x - 1 - v, pitch.position.y + u)
		_: return Vector2i(pitch.end.x + v, pitch.position.y + u)  # "E"


## Rows back from the stand front where tier k starts: each upper tier sits
## further back, so bigger stands need more ground, not just more height.
func tier_front(k: int) -> int:
	return k * maxi(1, depth / 2 - overhang)


## Rows of ground the whole stand covers (lower tier plus upper tiers' setback).
func footprint_depth() -> int:
	return depth + tier_front(tiers - 1)


## Every tile the stand stands on.
func tiles(pitch: Rect2i) -> Array[Vector2i]:
	if is_corner():
		return _corner_band(pitch, setback, footprint_depth())
	return _band(pitch, setback, footprint_depth())


## Tiles of the bottom tier only.
func lower_tiles(pitch: Rect2i) -> Array[Vector2i]:
	if is_corner():
		return _corner_band(pitch, setback, depth)
	return _band(pitch, setback, depth)


## Concourse tiles. Small stands have it behind them; big ones (internal = true)
## have it inside, under the raised back rows, like real stadiums.
func concourse_tiles(pitch: Rect2i, concourse_depth: int, internal := false) -> Array[Vector2i]:
	var start := concourse_start(concourse_depth, internal)
	var rows := concourse_depth
	if concourse_extra > 0:
		# extra walking room behind the stand: the concourse runs past the back
		rows = maxi(rows, setback + footprint_depth() - start) + concourse_extra
	if is_corner():
		return _corner_band(pitch, start, rows)
	return _band(pitch, start, rows, true)


## Corner tiles whose row lies in [r_start, r_start + rows).
func _corner_band(pitch: Rect2i, r_start: int, rows: int) -> Array[Vector2i]:
	if is_oval():
		return _oval_band(pitch, r_start, rows)
	var out: Array[Vector2i] = []
	for ab in _corner_cells(r_start, rows):
		out.append(corner_to_grid(side, pitch, ab.x, ab.y))
	return out


## Row of corner cell (a, b): square corners step by max(a, b); rounded ones
## by distance from the pitch corner, so the outer edge is a quarter circle.
func corner_row(a: int, b: int) -> int:
	if shape == "rounded":
		var p := corner_power()
		if is_equal_approx(p, 2.0):
			return floori(Vector2(a + 0.5, b + 0.5).length())
		return floori(pow(pow(a + 0.5, p) + pow(b + 0.5, p), 1.0 / p))
	return maxi(a, b)


## The superellipse power of a rounded corner's outline: 2 is a quarter
## circle; higher is squarer (a big square with a rounded-off tip).
func corner_power() -> float:
	return 2.0 / clampf(roundness, 0.15, 1.0)


func _corner_cells(r_start: int, rows: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for a in r_start + rows:
		for b in r_start + rows:
			var r := corner_row(a, b)
			if r >= r_start and r < r_start + rows:
				out.append(Vector2i(a, b))
	return out


## Tiles of one row (v counted from the front of the stand), for rendering.
func row_tiles(pitch: Rect2i, v: int) -> Array[Vector2i]:
	if is_corner():
		return _corner_band(pitch, setback + v, 1)
	return _band(pitch, setback + v, 1)


## Tiles in rows [v_start, v_start + rows) from the pitch. A curved stand
## (curve > 0) is shallower towards its ends: in each column the lower tier's
## back rows are gone and everything behind them (upper tiers' ground, the
## concourse) moves in to meet the curve. `behind` bands (the concourse) move
## in whole.
func _band(pitch: Rect2i, v_start: int, rows: int, behind := false) -> Array[Vector2i]:
	if is_oval():
		return _oval_band(pitch, v_start, rows)
	var out: Array[Vector2i] = []
	for v in range(v_start, v_start + rows):
		for u in range(offset, offset + length):
			var vv := v
			if curve > 0:
				var cs := curve_shift(u - offset)
				var back := setback + depth
				if behind:
					vv = v - cs
				elif v >= back:
					vv = v - cs              # upper tiers' ground: moves in with the back
				elif v >= back - cs:
					continue                 # a back row this column doesn't have
			out.append(local_to_grid(side, pitch, u, vv + bow_shift(u - offset)))
	return out


## Tiles of depth column c (0 .. length-1) loses to the curve: none in the
## middle, `curve` at the very ends.
func curve_shift(c: int) -> int:
	if curve <= 0 or is_corner():
		return 0
	var x := 2.0 * (c + 0.5) / float(maxi(1, length)) - 1.0
	return mini(depth - 1, roundi(curve * x * x))


## The same, smooth: tiles lost at fraction t (0..1) along the stand.
func curve_at(t: float) -> float:
	if curve <= 0 or is_corner():
		return 0.0
	var x := 2.0 * clampf(t, 0.0, 1.0) - 1.0
	return minf(depth - 1.0, curve * x * x)


## Rows of ground (tiles) in column c of each tier.
func depth_at(c: int) -> int:
	return depth - curve_shift(c)


## Row v of tier k: the tiles under it (a curved stand's row is shorter).
func tier_row_tiles(pitch: Rect2i, k: int, v: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var vv := setback + tier_front(k) + v
	for u in range(offset, offset + length):
		if v < depth_at(u - offset):
			out.append(local_to_grid(side, pitch, u, vv + bow_shift(u - offset)))
	return out


# --- oval bowls -----------------------------------------------------------------
# Every stand of an oval bowl sits on one family of curves round the pitch's
# centre: superellipses |x/(A+r)|^n + |z/(B+r)|^n = 1, where A and B reach the
# oval's front at the ends and sides and r counts rows outward. A stand keeps
# its own stretch of ground (beside its side of the pitch, or beyond its
# corner); its rows are the tiles whose r falls in each row.

func is_oval() -> bool:
	return oval_n > 0.0


## The oval's front semi-axes (tiles from the pitch centre) for a pitch.
func oval_axes(pitch: Rect2i) -> Vector2:
	return Vector2(pitch.size.x / 2.0 + oval_ends, pitch.size.y / 2.0 + oval_sides)


## r of a point (tile offsets from the pitch centre, both >= 0): which curve
## of the family passes through it (negative = inside the front curve).
static func oval_r(x: float, z: float, ax: Vector2, n: float) -> float:
	var lo := -minf(ax.x, ax.y) + 0.01
	var hi := 400.0
	for i in 40:
		var mid := (lo + hi) / 2.0
		var f := pow(x / (ax.x + mid), n) + pow(z / (ax.y + mid), n)
		if f > 1.0:
			lo = mid
		else:
			hi = mid
	return (lo + hi) / 2.0


## True if the oval's front curve passes outside the pitch's corners.
static func oval_clears(pitch: Rect2i, ax: Vector2, n: float) -> bool:
	return pow(pitch.size.x / 2.0 / ax.x, n) + pow(pitch.size.y / 2.0 / ax.y, n) <= 1.0


func _oval_band(pitch: Rect2i, r_start: int, rows: int) -> Array[Vector2i]:
	var key := "%s|%d|%d|%d|%d|%s|%d|%d|%d" % [side, offset, length, r_start, rows, pitch, oval_ends, oval_sides, roundi(oval_n * 100.0)]
	if _oval_cache.has(key):
		return _oval_cache[key]
	var out: Array[Vector2i] = []
	var ax := oval_axes(pitch)
	var c := Vector2(pitch.position) + Vector2(pitch.size) / 2.0
	var reach := maxi(oval_ends, oval_sides) + r_start + rows + 40
	var cells: Array[Vector2i] = []
	if is_corner():
		for a in reach:
			for b in reach:
				cells.append(corner_to_grid(side, pitch, a, b))
	else:
		for u in range(offset, offset + length):
			for v in reach:
				cells.append(local_to_grid(side, pitch, u, v))
	for t in cells:
		var q := (Vector2(t) + Vector2(0.5, 0.5) - c).abs()
		var r := floori(oval_r(q.x, q.y, ax, oval_n))
		if r >= r_start and r < r_start + rows:
			out.append(t)
	if _oval_cache.size() > 64:
		_oval_cache.clear()
	_oval_cache[key] = out
	return out


## How far back column `c` (0 at the stand's first column) sits in a bowed
## stand: `bow` rows in the middle, nothing at the very ends, a smooth arc
## between, so with rounded corners the bowl is an oval.
func bow_shift(c: int) -> int:
	return roundi(bow_at((c + 0.5) / float(maxi(1, length))))


## The same curve, continuous: rows back at fraction t (0..1) along the stand.
func bow_at(t: float) -> float:
	if bow <= 0 or is_corner():
		return 0.0
	var x := 2.0 * clampf(t, 0.0, 1.0) - 1.0
	return bow * (1.0 - x * x)


## Rows of seats per ground tile of depth (a stand is drawn and sold by the row).
const ROWS_PER_TILE := 3


## Places per tile of each seating type (filled in when the config loads, so a
## stand with mixed tiers can count its places without a config to hand).
static var places_per_tile := {}


## The seating of tier k: terrace, seated, premium, family or safe standing.
func tier_type(k: int) -> String:
	if k > 0 and k < tier_seats.size() and String(tier_seats[k]) != "":
		return String(tier_seats[k])
	return type_id


## Do the tiers have different seating?
func mixed() -> bool:
	for k in range(1, tiers):
		if tier_type(k) != type_id:
			return true
	return false


## Rows of seats in one tier.
func rows() -> int:
	return depth * ROWS_PER_TILE - short


## Places in one tier (the back tile counts only the rows it holds).
func tier_capacity(t: StandType) -> int:
	var tiles := length * depth
	if curve > 0 and not is_corner():
		tiles = 0
		for c in length:
			tiles += depth_at(c)
	if is_oval() and oval_pitch.x > 0:
		tiles = _oval_band(Rect2i(Vector2i.ZERO, oval_pitch), setback, depth).size()
	elif is_corner():
		tiles = _corner_cells(setback, depth).size()
	if short <= 0:
		return tiles * t.capacity_per_tile
	return roundi(tiles * t.capacity_per_tile * float(rows()) / (depth * ROWS_PER_TILE))


## Turnstile entrances: the player's number, or by default enough for the
## stand's frontage and size (one per gates_per_tiles tiles, at least one per
## `places_per_gate` places).
func gate_count(per_tiles: int, places_per_gate := 0, places := 0) -> int:
	if gates >= 0:
		return gates
	var by_len := maxi(1, int(length / float(per_tiles)))
	if places_per_gate > 0:
		return maxi(by_len, ceili(places / float(places_per_gate)))
	return by_len


## Places across all tiers (each tier matches the footprint of the lower one;
## a tier with other seating holds that seating's places per tile).
func capacity(t: StandType) -> int:
	if not mixed():
		return tier_capacity(t) * tiers
	var total := 0
	for k in tiers:
		total += tier_places(k, t)
	return total


## Places in tier k. `t` is tier 0's type (type_id).
func tier_places(k: int, t: StandType) -> int:
	var id := tier_type(k)
	if id == type_id or not places_per_tile.has(id):
		return tier_capacity(t)
	var own := tier_capacity(t)
	return roundi(own * float(places_per_tile[id]) / maxf(1.0, float(t.capacity_per_tile)))


## Splits the stand into sections of up to section_length tiles. Each section's
## fans start walking from the concourse tile directly behind its middle.
## Returns [{ "source": Vector2i, "weight": float }], weights sum to 1.
## First concourse row: behind the stand; or, for big stands, inside it: under
## the upper tier (multi-tier) or under the raised back rows (deep single tier).
func concourse_start(concourse_depth: int, internal: bool) -> int:
	if not internal:
		return setback + footprint_depth()
	if tiers > 1:
		return setback + depth
	return setback + depth - concourse_depth


func sections(pitch: Rect2i, section_length: int, internal := false, concourse_depth := 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var row := concourse_start(concourse_depth, internal) + (concourse_depth - 1 if internal and tiers == 1 else 0)
	if is_corner():
		var k := 0
		while corner_row(k, k) < row:
			k += 1
		return [{ "source": corner_to_grid(side, pitch, k, k), "weight": 1.0 }]
	var u := offset
	while u < offset + length:
		var n: int = min(section_length, offset + length - u)
		var mid := u + floori(n / 2.0)
		out.append({
			"source": local_to_grid(side, pitch, mid, row - curve_shift(mid - offset)),
			"weight": float(n) / float(length),
		})
		u += n
	return out


func to_dict() -> Dictionary:
	return {
		"side": side, "type": type_id, "offset": offset,
		"length": length, "depth": depth, "setback": setback,
		"roof": roof, "seat_color": seat_color, "shape": shape, "roundness": roundness, "sponsor": sponsor, "price_adj": price_adj, "away": away, "wear": wear, "bow": bow, "curve": curve, "building": building, "oval_n": oval_n, "oval_ends": oval_ends, "oval_sides": oval_sides, "oval_pitch": [oval_pitch.x, oval_pitch.y], "tiers": tiers, "facade": facade,
		"rake": rake, "plinth": plinth, "concourse_extra": concourse_extra, "gates": gates, "overhang": overhang, "short": short, "tier_seats": tier_seats.duplicate(), "roof_lights": roof_lights, "paving": paving,
		"extras": extras.duplicate(true), "v": 2,
	}


static func from_dict(d: Dictionary) -> Stand:
	# grass banks were dropped: an old save's bank comes back as a terrace
	var s := make(d["side"], "terrace" if String(d["type"]) == "bank" else d["type"], int(d["offset"]), int(d["length"]),
		int(d["depth"]), int(d.get("setback", 0)))
	s.roof = d.get("roof", "cantilever")
	s.seat_color = d.get("seat_color", "")
	s.shape = d.get("shape", "square")
	s.roundness = float(d.get("roundness", 1.0))
	s.sponsor = ""   # stand naming rights were dropped; old saves lose them
	s.paving = String(d.get("paving", ""))
	s.price_adj = float(d.get("price_adj", 0.0))
	s.away = bool(d.get("away", false))
	s.wear = int(d.get("wear", 0))
	s.short = clampi(int(d.get("short", 0)), 0, ROWS_PER_TILE - 1)
	s.roof_lights = bool(d.get("roof_lights", false))
	var ts: Variant = d.get("tier_seats", [])
	if ts is Array:
		s.tier_seats = (ts as Array).duplicate()
	s.bow = int(d.get("bow", 0))
	s.curve = int(d.get("curve", 0))
	s.building = int(d.get("building", 0))
	s.oval_n = float(d.get("oval_n", 0.0))
	s.oval_ends = int(d.get("oval_ends", 0))
	s.oval_sides = int(d.get("oval_sides", 0))
	var op: Array = d.get("oval_pitch", [0, 0])
	s.oval_pitch = Vector2i(int(op[0]), int(op[1]))
	s.tiers = int(d.get("tiers", 1))
	s.facade = d.get("facade", "concrete")
	s.rake = float(d.get("rake", 24.0))
	s.plinth = float(d.get("plinth", 0.35))
	s.concourse_extra = int(d.get("concourse_extra", 0))
	s.gates = int(d.get("gates", -1))
	s.overhang = int(d.get("overhang", 0))
	var ex: Variant = d.get("extras", {})
	if ex is Dictionary:
		s.extras = (ex as Dictionary).duplicate(true)
	# before v2 a side stand's name was on unless switched off
	if int(d.get("v", 1)) < 2 and not s.is_corner():
		var nm: Dictionary = s.extras.get("name", {})
		if not nm.has("on"):
			nm["on"] = true
			s.extras["name"] = nm
	return s
