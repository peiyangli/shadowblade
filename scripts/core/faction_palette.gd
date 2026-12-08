class_name FactionPalette
extends RefCounted

## Standardized Dark Sumi-e faction & FFA color palettes + procedural Team Chroma tinting.
## Keeps each of the 20 characters' unique silhouette (headgear/mask/back-prop/hair/skin) intact
## while guaranteeing 0.1s friend-or-foe readability via uniform cloth dye, rim/outline ink,
## colored contact ink-shadow blobs, and distinct ground-ring geometry.

const TINT_ORIGINAL: StringName = &"original"
const TINT_UNIFORM: StringName = &"uniform"
const TINT_COMPETITIVE: StringName = &"competitive"

const ALL_TINT_MODES: Array[StringName] = [
	TINT_UNIFORM,
	TINT_ORIGINAL,
	TINT_COMPETITIVE,
]

# High-contrast palettes chosen to stand out cleanly on all 5 arenas
# (Shrine stone, Shoji warm tatami, Abyss dark river, Frozen white ice, Gale rust rock).
const TEAM_PALETTES: Dictionary = {
	1: {
		"id": 1,
		"name": "青月阵",
		"short": "青月",
		"primary": Color(0.22, 0.86, 0.92, 1.0),
		"deep": Color(0.11, 0.36, 0.44, 1.0),
		"outline": Color(0.03, 0.14, 0.18, 1.0),
		"shadow": Color(0.14, 0.72, 0.82, 1.0),
		"trail": Color(0.28, 0.88, 0.94, 1.0),
	},
	2: {
		"id": 2,
		"name": "赤月阵",
		"short": "赤月",
		"primary": Color(0.95, 0.26, 0.20, 1.0),
		"deep": Color(0.48, 0.11, 0.10, 1.0),
		"outline": Color(0.20, 0.03, 0.03, 1.0),
		"shadow": Color(0.90, 0.22, 0.16, 1.0),
		"trail": Color(0.98, 0.25, 0.18, 1.0),
	},
	3: {
		"id": 3,
		"name": "金乌阵",
		"short": "金乌",
		"primary": Color(0.96, 0.74, 0.18, 1.0),
		"deep": Color(0.46, 0.33, 0.08, 1.0),
		"outline": Color(0.18, 0.12, 0.02, 1.0),
		"shadow": Color(0.94, 0.68, 0.14, 1.0),
		"trail": Color(0.98, 0.76, 0.22, 1.0),
	},
	4: {
		"id": 4,
		"name": "紫电阵",
		"short": "紫电",
		"primary": Color(0.68, 0.40, 0.98, 1.0),
		"deep": Color(0.30, 0.15, 0.50, 1.0),
		"outline": Color(0.11, 0.04, 0.20, 1.0),
		"shadow": Color(0.62, 0.34, 0.94, 1.0),
		"trail": Color(0.72, 0.42, 0.98, 1.0),
	},
	5: {
		"id": 5,
		"name": "翠竹",
		"short": "翠竹",
		"primary": Color(0.26, 0.88, 0.48, 1.0),
		"deep": Color(0.12, 0.40, 0.22, 1.0),
		"outline": Color(0.03, 0.15, 0.07, 1.0),
		"shadow": Color(0.22, 0.82, 0.44, 1.0),
		"trail": Color(0.30, 0.92, 0.52, 1.0),
	},
	6: {
		"id": 6,
		"name": "樱绯阵",
		"short": "樱绯",
		"primary": Color(0.96, 0.42, 0.68, 1.0),
		"deep": Color(0.46, 0.15, 0.30, 1.0),
		"outline": Color(0.18, 0.04, 0.11, 1.0),
		"shadow": Color(0.92, 0.36, 0.64, 1.0),
		"trail": Color(0.98, 0.44, 0.70, 1.0),
	},
	7: {
		"id": 7,
		"name": "霜银阵",
		"short": "霜银",
		"primary": Color(0.76, 0.86, 0.96, 1.0),
		"deep": Color(0.32, 0.38, 0.46, 1.0),
		"outline": Color(0.10, 0.14, 0.20, 1.0),
		"shadow": Color(0.68, 0.80, 0.92, 1.0),
		"trail": Color(0.84, 0.92, 1.00, 1.0),
	},
	8: {
		"id": 8,
		"name": "琥珀阵",
		"short": "琥珀",
		"primary": Color(0.98, 0.54, 0.18, 1.0),
		"deep": Color(0.48, 0.24, 0.07, 1.0),
		"outline": Color(0.20, 0.09, 0.02, 1.0),
		"shadow": Color(0.94, 0.48, 0.14, 1.0),
		"trail": Color(1.00, 0.58, 0.22, 1.0),
	},
}

const FACTION_NUMERALS: Array[String] = ["", "①", "②", "③", "④", "⑤", "⑥", "⑦", "⑧", "⑨", "⑩"]
const EXTENDED_FACTION_NAMES: Array[String] = [
	"玄铁阵", "绯玉阵", "碧岚阵", "绛霞阵",
	"墨竹阵", "霜菊阵", "苍松阵", "丹枫阵",
	"青莲阵", "赤铜阵", "紫岚阵", "金桂阵",
]
const EXTENDED_FACTION_SHORTS: Array[String] = [
	"玄铁", "绯玉", "碧岚", "绛霞",
	"墨竹", "霜菊", "苍松", "丹枫",
	"青莲", "赤铜", "紫岚", "金桂",
]
const EXTENDED_CREST_MARKS: Array[String] = ["◆", "▲", "●", "■", "✦", "❖", "⬟", "✛"]

static var _extended_palette_cache: Dictionary = {}

static func get_faction_badge_num(team_id: int) -> String:
	if team_id >= 1 and team_id < FACTION_NUMERALS.size():
		return FACTION_NUMERALS[team_id]
	return "#%d" % team_id

## Returns a deterministic geometric crest symbol for factions beyond the 8 base Sumi-e colors,
## providing shape + unique number + color triple encoding for 9+ factions.
static func get_faction_crest(team_id: int) -> String:
	if team_id <= 8:
		return ""
	return EXTENDED_CREST_MARKS[(team_id - 9) % EXTENDED_CREST_MARKS.size()]

static func get_faction_badge_with_crest(team_id: int) -> String:
	if team_id <= 0:
		return "混"
	var num_s: String = get_faction_badge_num(team_id)
	var crest: String = get_faction_crest(team_id)
	return (num_s + crest) if not crest.is_empty() else num_s

static func get_team_display_with_num(team_id: int) -> String:
	if team_id <= 0:
		return "自由混战"
	return "%s %s" % [get_faction_badge_with_crest(team_id), get_team_name(team_id)]

static func get_team_short_with_num(team_id: int) -> String:
	if team_id <= 0:
		return "混战"
	return "%s%s" % [get_faction_badge_with_crest(team_id), get_team_short(team_id)]

## Unified party tag shared by Lobby, HUD, Kill Feed, Round Result & Match Result.
static func get_party_badge_label(party_id: int, is_ffa: bool, actor_name: String = "") -> String:
	if party_id <= 0:
		return "平局"
	if is_ffa:
		var nm: String = actor_name if not actor_name.is_empty() else ("忍者%d" % party_id)
		return "#%d %s" % [party_id, nm]
	return get_team_display_with_num(party_id)

static func get_tint_mode_label(mode: StringName) -> String:
	match mode:
		TINT_ORIGINAL:
			return "原皮+强影环"
		TINT_COMPETITIVE:
			return "竞技纯色"
		_:
			return "阵营战袍"

static func get_next_tint_mode(cur: StringName) -> StringName:
	var idx: int = ALL_TINT_MODES.find(cur)
	if idx < 0:
		return TINT_UNIFORM
	return ALL_TINT_MODES[(idx + 1) % ALL_TINT_MODES.size()]

static func get_team_name(team_id: int) -> String:
	if team_id <= 0:
		return "自由混战"
	var p: Dictionary = get_team_palette(team_id)
	return String(p.get("name", "第%d阵" % team_id))

static func get_team_short(team_id: int) -> String:
	if team_id <= 0:
		return "混战"
	var p: Dictionary = get_team_palette(team_id)
	return String(p.get("short", "阵%d" % team_id))

static func get_team_palette(team_id: int) -> Dictionary:
	var tid: int = maxi(1, team_id)
	if TEAM_PALETTES.has(tid):
		return TEAM_PALETTES[tid]
	if _extended_palette_cache.has(tid):
		return _extended_palette_cache[tid]
	# Procedural high-contrast Sumi-e palette for factions 9+ (decoupled from the 8-color table!)
	var ext_idx: int = tid - 9
	# Golden-ratio hue offset shifted away from the 8 primary hues + alternating brightness/saturation bands
	var hue: float = fposmod(0.08 + float(ext_idx) * 0.61803398875, 1.0)
	var sat: float = 0.64 if (ext_idx % 2 == 0) else 0.78
	var val: float = 0.92 if ((ext_idx / 2) % 2 == 0) else 0.80
	var primary: Color = Color.from_hsv(hue, sat, val, 1.0)
	var deep: Color = Color.from_hsv(hue, minf(0.88, sat + 0.12), val * 0.44, 1.0)
	var outline: Color = Color.from_hsv(hue, minf(0.92, sat + 0.14), 0.18, 1.0)
	var shadow: Color = Color.from_hsv(hue, minf(0.90, sat + 0.08), val * 0.88, 1.0)
	var trail: Color = Color.from_hsv(hue, maxf(0.50, sat - 0.06), minf(1.0, val + 0.08), 1.0)
	var nm: String = EXTENDED_FACTION_NAMES[ext_idx] if ext_idx < EXTENDED_FACTION_NAMES.size() else ("第%d阵" % tid)
	var sh: String = EXTENDED_FACTION_SHORTS[ext_idx] if ext_idx < EXTENDED_FACTION_SHORTS.size() else ("阵%d" % tid)
	var entry: Dictionary = {
		"id": tid,
		"name": nm,
		"short": sh,
		"crest": get_faction_crest(tid),
		"primary": primary,
		"deep": deep,
		"outline": outline,
		"shadow": shadow,
		"trail": trail,
	}
	_extended_palette_cache[tid] = entry
	return entry

## Resolves visual palette for any actor:
## - Team battles (team_id > 0): shared faction palette so allies match at a glance.
## - FFA (team_id == 0): unique seat palette (1..N, no 8-color wraparound!) per combatant.
static func get_actor_palette(team_id: int, actor_id: int) -> Dictionary:
	if team_id > 0:
		return get_team_palette(team_id)
	return get_team_palette(maxi(1, actor_id))

static func get_team_color(team_id: int, actor_id: int = 1) -> Color:
	var p: Dictionary = get_actor_palette(team_id, actor_id)
	return p.get("primary", Color(0.22, 0.86, 0.92, 1.0))

## Computes non-destructive per-material colors for NinjaVisual without modifying cached NinjaSkinDefinition.
static func compute_skin_colors(
	skin: NinjaSkinDefinition,
	palette: Dictionary,
	tint_mode: StringName,
	apply_faction_visuals: bool
) -> Dictionary:
	var primary: Color = palette.get("primary", skin.accent_color)
	var deep: Color = palette.get("deep", skin.haori_color)
	var p_out: Color = palette.get("outline", skin.outline_color)
	var p_shadow: Color = palette.get("shadow", primary)

	if not apply_faction_visuals:
		return {
			"cloth_dark": skin.cloth_dark_color.lightened(0.06),
			"haori": skin.haori_color,
			"accent": skin.accent_color.darkened(0.08),
			"armor": skin.armor_color.lightened(0.10),
			"scarf": skin.scarf_color,
			"rim": skin.accent_color.lerp(Color(0.76, 0.84, 0.92, 1.0), 0.55),
			"rim_strength": 0.15,
			"outline": skin.outline_color,
			"outline_width": 0.0155,
			"ring": skin.accent_color,
			"shadow_tint": skin.accent_color.lerp(Color(0.06, 0.08, 0.11, 1.0), 0.45),
			"shadow_tint_strength": 0.35,
			"is_tinted": false,
		}

	match tint_mode:
		TINT_ORIGINAL:
			# 100% original character clothes; rely on vivid colored ink shadow, faction rim, and ring!
			return {
				"cloth_dark": skin.cloth_dark_color.lightened(0.06),
				"haori": skin.haori_color,
				"accent": skin.accent_color.darkened(0.08),
				"armor": skin.armor_color.lightened(0.10),
				"scarf": skin.scarf_color,
				"rim": primary.lerp(Color(0.90, 0.94, 0.98, 1.0), 0.25),
				"rim_strength": 0.34,
				"outline": skin.outline_color.lerp(p_out, 0.72),
				"outline_width": 0.0185,
				"ring": primary,
				"shadow_tint": p_shadow,
				"shadow_tint_strength": 0.85,
				"is_tinted": false,
			}

		TINT_COMPETITIVE:
			# High-contrast esports readability: strong faction uniform dye + bright silhouette ink!
			var bright_haori: Color = deep.lerp(primary, 0.44)
			var dark_cloth: Color = deep.darkened(0.45)
			var dyed_armor: Color = deep.lerp(primary, 0.22)
			return {
				"cloth_dark": skin.cloth_dark_color.lerp(dark_cloth, 0.62),
				"haori": skin.haori_color.lerp(bright_haori, 0.80),
				"accent": primary.darkened(0.04),
				"armor": skin.armor_color.lerp(dyed_armor, 0.72),
				"scarf": primary,
				"rim": primary.lightened(0.20),
				"rim_strength": 0.46,
				"outline": p_out.lerp(primary, 0.34),
				"outline_width": 0.021,
				"ring": primary,
				"shadow_tint": p_shadow,
				"shadow_tint_strength": 0.96,
				"is_tinted": true,
			}

		_: # TINT_UNIFORM (Recommended default: preserves character identity while uniting team colors!)
			var uniform_haori: Color = deep.lerp(primary, 0.30)
			var dark_base: Color = deep.darkened(0.52)
			var tinted_armor: Color = deep.lerp(Color(0.20, 0.22, 0.26, 1.0), 0.35)
			return {
				"cloth_dark": skin.cloth_dark_color.lerp(dark_base, 0.30),
				"haori": skin.haori_color.lerp(uniform_haori, 0.54),
				"accent": skin.accent_color.lerp(primary, 0.82).darkened(0.05),
				"armor": skin.armor_color.lerp(tinted_armor, 0.42),
				"scarf": skin.scarf_color.lerp(primary, 0.86),
				"rim": primary.lerp(Color(0.88, 0.92, 0.96, 1.0), 0.22),
				"rim_strength": 0.32,
				"outline": p_out.lerp(primary, 0.16),
				"outline_width": 0.0175,
				"ring": primary,
				"shadow_tint": p_shadow,
				"shadow_tint_strength": 0.82,
				"is_tinted": true,
			}
