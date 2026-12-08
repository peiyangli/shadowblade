class_name NinjaVisual
extends CharacterBody3D

## High-craft stylized Dark Sumi-e 3D character rig, 20-character model system & state-driven animator.
## Supports 6 body builds, 8 torso garments, 6 lower garments, 10 shoulder styles, 20 bespoke
## headgears/masks, 14 signature back props, multi-strand cloth/hair/tail physics, live 11-weapon
## ShurikenMeshKit props, and optional external rigged .glb/.tscn override.
## Strictly presentation-only: reads NinjaController logical state/pose, never alters rules or hitboxes.

var actor_id: int = 1
var is_ai: bool = false
var is_dummy_visual: bool = false
var is_shadow_silhouette: bool = false
var team_id: int = 1
var faction_tint_mode: StringName = FactionPalette.TINT_UNIFORM
var faction_visuals_enabled: bool = false
var is_local_player: bool = false
var _player_team_id_ref: int = 1
var _team_ring_override: Color = Color(0.0, 0.0, 0.0, 0.0)
var _resolved_faction_colors: Dictionary = {}
var skin_def: NinjaSkinDefinition = null
var accent_color: Color = Color(0.32, 0.78, 0.86, 1.0)
var equipped_weapon_id: StringName = &"straight"

# Articulated rig nodes
var rig_root: Node3D
var pelvis: Node3D
var torso: Node3D
var head: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var katana_pivot: Node3D
var weapon_prop_root: Node3D
var back_prop_root: Node3D
var hand_shuriken_root: Node3D
var scarf_anchors: Array[Node3D] = []
var _animated_prop_nodes: Array[Node3D] = []
var _gear_bracer_nodes: Array[Node3D] = []
var _gear_boots_nodes: Array[Node3D] = []
var _gear_seal_node: Node3D = null
var _vis_has_bracer: bool = true
var _vis_has_boots: bool = true
var _vis_has_seal: bool = true
static var _gear_shared_meshes: Dictionary = {}
static var _gear_shared_mats: Dictionary = {}
var _base_pelvis_y: float = 0.88

# Dynamic inertia ribbon strands (scarves, capes, long hair, 3 fox tails, ritual streamers)
const SCARF_NODES: int = 9
const SCARF_SEG_LEN: float = 0.135
var _scarf_chains: Array[Array] = []
var _scarf_widths: Array[Vector2] = []
var _scarf_mesh: ImmediateMesh
var _scarf_inst: MeshInstance3D
var _scarf_mat: Material

# Combat readability indicators
var ground_ring: MeshInstance3D
var shadow_blob_mesh: MeshInstance3D
var shadow_blob_mat: ShaderMaterial
var player_crown_ring: MeshInstance3D
var enemy_spike_ring: Node3D
var speaking_ring: MeshInstance3D
var buff_aura_ring: MeshInstance3D
var buff_aura_mat: StandardMaterial3D
var _emote_kind: StringName = &""
var _emote_timer: float = 0.0
var _emote_total: float = 1.25
var _item_cfg: ArenaItemConfig = null
var charge_ring: MeshInstance3D
var charge_ring_mat: StandardMaterial3D
var facing_chevron: MeshInstance3D
var guard_arc_mesh: MeshInstance3D
var guard_arc_mat: StandardMaterial3D
var _guard_arc_mesh_90: ArrayMesh
var _guard_arc_mesh_130: ArrayMesh
var _guard_impact_timer: float = 0.0
var _guard_impact_is_parry: bool = false
var slash_arc_mesh: MeshInstance3D
var slash_arc_mat: Material
var stamina_bar_bg: MeshInstance3D
var stamina_bar_fill: MeshInstance3D
var stamina_fill_mat: StandardMaterial3D

var _walk_phase: float = 0.0
var _death_progress: float = 0.0
var _last_state: CombatTypes.ActionState = CombatTypes.ActionState.FREE
var _in_smoke: bool = false
var _outline_pass_mat: ShaderMaterial = null
var _using_custom_rig: bool = false
var _synced_this_frame: bool = false
var crowd_lod_active: bool = false
var _last_shadow_alive: int = -1
var _scarf_dt_accum: float = 0.0
var _first_person_hidden: bool = false
var holding_katana_stance: bool = true

static var _char_tex_cache: Dictionary = {}
static var _mat_palette_cache: Dictionary = {}
static var _shared_ind_meshes: Dictionary = {}
static var _cached_outline_shader: Shader = null
static var _cached_sumie_shader: Shader = null
static var _cached_shadow_shader: Shader = null
static var _cached_slash_shader: Shader = null
static var _shaders_probed: bool = false

static func clear_visual_caches() -> void:
	_mat_palette_cache.clear()
	_shared_ind_meshes.clear()

static func _ensure_shaders_loaded() -> void:
	if _shaders_probed:
		return
	_shaders_probed = true
	if ResourceLoader.exists("res://shaders/sumie_outline.gdshader"):
		_cached_outline_shader = load("res://shaders/sumie_outline.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/sumie_character.gdshader"):
		_cached_sumie_shader = load("res://shaders/sumie_character.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/sumie_shadow_blob.gdshader"):
		_cached_shadow_shader = load("res://shaders/sumie_shadow_blob.gdshader") as Shader
	if ResourceLoader.exists("res://shaders/sumie_slash.gdshader"):
		_cached_slash_shader = load("res://shaders/sumie_slash.gdshader") as Shader

static func _load_char_tex(path: String) -> Texture2D:
	if _char_tex_cache.has(path):
		return _char_tex_cache[path] as Texture2D
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_char_tex_cache[path] = tex
	return tex

func set_smoke_stealth(in_smoke: bool) -> void:
	if _in_smoke == in_smoke:
		return
	_in_smoke = in_smoke
	if ground_ring != null and ground_ring.material_override is StandardMaterial3D:
		var rmat: StandardMaterial3D = ground_ring.material_override
		rmat.emission_energy_multiplier = 2.4 if in_smoke else 0.72
		ground_ring.scale = Vector3(1.16, 0.22, 1.16) if in_smoke else Vector3(1.0, 0.22, 1.0)

func set_equipped_weapon(weapon_id: StringName) -> void:
	if equipped_weapon_id == weapon_id and weapon_prop_root != null and weapon_prop_root.get_child_count() > 0:
		return
	equipped_weapon_id = weapon_id
	_rebuild_equipped_weapon_prop()

func set_skin(skin_id: StringName) -> void:
	apply_skin_definition(NinjaSkinDefinition.load_skin(skin_id))

func apply_skin_definition(def: NinjaSkinDefinition) -> void:
	skin_def = def if def != null else NinjaSkinDefinition.load_skin(
		NinjaSkinDefinition.SKIN_AKAKIBA_ONI if is_ai else NinjaSkinDefinition.SKIN_SHADOW_MOON
	)
	accent_color = skin_def.accent_color
	if is_inside_tree():
		_build_ninja_rig()

## One-shot full configuration avoiding redundant multi-rebuild rig construction on spawn/match start!
func configure_all(
	p_actor_id: int,
	p_is_ai: bool,
	p_skin_id: StringName,
	p_team_id: int,
	p_tint_mode: StringName,
	p_faction_enabled: bool,
	p_is_local_player: bool = false,
	p_player_team_id: int = 1,
	p_weapon_id: StringName = &"straight",
	p_combat_hud_vis: bool = true,
	p_crowd_lod: bool = false
) -> void:
	actor_id = p_actor_id
	is_ai = p_is_ai
	is_dummy_visual = false
	is_shadow_silhouette = false
	team_id = p_team_id
	faction_tint_mode = p_tint_mode
	faction_visuals_enabled = p_faction_enabled
	is_local_player = p_is_local_player
	_player_team_id_ref = p_player_team_id
	_team_ring_override = Color(0.0, 0.0, 0.0, 0.0)
	equipped_weapon_id = p_weapon_id
	crowd_lod_active = p_crowd_lod
	var chosen_skin: StringName = p_skin_id
	if chosen_skin == &"":
		chosen_skin = NinjaSkinDefinition.SKIN_AKAKIBA_ONI if is_ai else NinjaSkinDefinition.SKIN_SHADOW_MOON
	skin_def = NinjaSkinDefinition.load_skin(chosen_skin)
	accent_color = skin_def.accent_color
	if is_inside_tree():
		_build_ninja_rig()
		set_combat_hud_visible(p_combat_hud_vis)
	else:
		set_meta("_init_combat_hud_vis", p_combat_hud_vis)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	if skin_def == null:
		skin_def = NinjaSkinDefinition.load_skin(
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI if is_ai else NinjaSkinDefinition.SKIN_SHADOW_MOON
		)
	accent_color = skin_def.accent_color
	_build_ninja_rig()
	if has_meta("_init_combat_hud_vis"):
		set_combat_hud_visible(bool(get_meta("_init_combat_hud_vis")))
		remove_meta("_init_combat_hud_vis")

func set_shadow_silhouette(enabled: bool) -> void:
	if is_shadow_silhouette == enabled:
		return
	is_shadow_silhouette = enabled
	if is_inside_tree():
		_build_ninja_rig()

func configure_character(p_actor_id: int, p_is_ai: bool, p_skin_id: StringName = &"") -> void:
	actor_id = p_actor_id
	is_ai = p_is_ai
	is_dummy_visual = false
	is_shadow_silhouette = false
	is_local_player = not p_is_ai
	team_id = 2 if p_is_ai else 1
	faction_visuals_enabled = false
	_team_ring_override = Color(0.0, 0.0, 0.0, 0.0)
	var chosen_skin: StringName = p_skin_id
	if chosen_skin == &"":
		chosen_skin = NinjaSkinDefinition.SKIN_AKAKIBA_ONI if is_ai else NinjaSkinDefinition.SKIN_SHADOW_MOON
	skin_def = NinjaSkinDefinition.load_skin(chosen_skin)
	accent_color = skin_def.accent_color
	if is_inside_tree():
		_build_ninja_rig()

## Configures multi-actor / faction chroma dye, colored sumi-e ink shadow & shape-coded ground ring.
func configure_faction_visual(
	p_team_id: int,
	p_tint_mode: StringName,
	p_enabled: bool,
	p_is_local_player: bool = false,
	p_player_team_id: int = 1
) -> void:
	team_id = p_team_id
	faction_tint_mode = p_tint_mode
	faction_visuals_enabled = p_enabled
	is_local_player = p_is_local_player
	_player_team_id_ref = p_player_team_id
	_team_ring_override = Color(0.0, 0.0, 0.0, 0.0)
	if is_inside_tree():
		_build_ninja_rig()

func configure_dummy(p_actor_id: int) -> void:
	actor_id = p_actor_id
	is_ai = true
	is_dummy_visual = true
	_team_ring_override = Color(0.95, 0.68, 0.24, 0.85)
	accent_color = Color(0.95, 0.68, 0.24, 1.0)
	if is_inside_tree():
		_build_ninja_rig()

func set_team_ring_color(ring_col: Color) -> void:
	_team_ring_override = ring_col
	if ground_ring != null and ground_ring.material_override is StandardMaterial3D:
		var rmat: StandardMaterial3D = ground_ring.material_override
		rmat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, 0.86)
		rmat.emission = ring_col
		rmat.emission_energy_multiplier = 1.25

func set_combat_hud_visible(show_hud: bool) -> void:
	if stamina_bar_bg != null:
		stamina_bar_bg.visible = show_hud and not _first_person_hidden
	if stamina_bar_fill != null:
		stamina_bar_fill.visible = show_hud and not _first_person_hidden
	if facing_chevron != null:
		facing_chevron.visible = show_hud and not _first_person_hidden

func set_first_person_hidden(hide_body: bool) -> void:
	if _first_person_hidden == hide_body:
		return
	_first_person_hidden = hide_body
	var shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide_body else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	)
	if rig_root != null:
		_apply_shadow_mode_recursive(rig_root, shadow_mode)
	if _scarf_inst != null:
		_scarf_inst.cast_shadow = shadow_mode
	if hide_body:
		if ground_ring != null: ground_ring.visible = false
		if player_crown_ring != null: player_crown_ring.visible = false
		if facing_chevron != null: facing_chevron.visible = false
		if stamina_bar_bg != null: stamina_bar_bg.visible = false
		if stamina_bar_fill != null: stamina_bar_fill.visible = false
		if charge_ring != null: charge_ring.visible = false
		if guard_arc_mesh != null: guard_arc_mesh.visible = false
		if buff_aura_ring != null: buff_aura_ring.visible = false
	else:
		set_combat_hud_visible(true)

func _apply_shadow_mode_recursive(node: Node, mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = mode
	for ch: Node in node.get_children():
		_apply_shadow_mode_recursive(ch, mode)

func _build_ninja_rig() -> void:
	for child in get_children():
		child.queue_free()
	scarf_anchors.clear()
	_scarf_chains.clear()
	_scarf_widths.clear()
	_animated_prop_nodes.clear()
	_using_custom_rig = false
	_last_shadow_alive = -1
	_scarf_dt_accum = 0.0
	_first_person_hidden = false

	if skin_def == null:
		skin_def = NinjaSkinDefinition.load_skin(
			NinjaSkinDefinition.SKIN_AKAKIBA_ONI if is_ai else NinjaSkinDefinition.SKIN_SHADOW_MOON
		)
	var faction_pal: Dictionary = FactionPalette.get_actor_palette(team_id, actor_id)
	_resolved_faction_colors = FactionPalette.compute_skin_colors(skin_def, faction_pal, faction_tint_mode, faction_visuals_enabled)
	accent_color = _resolved_faction_colors.get("ring", skin_def.accent_color) if faction_visuals_enabled else skin_def.accent_color

	# Physics collider matching exact 0.35m radius & 1.7m height (never altered by character skin!)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	if is_dummy_visual:
		_build_straw_dummy_rig()
		_build_combat_indicators()
		return

	_ensure_shaders_loaded()
	var color_party_id: int = team_id if team_id > 0 else actor_id
	var use_outline_pass: bool = not crowd_lod_active
	var pal_key: String = "%s|%d|%s|%d|%d|%d" % [
		String(skin_def.skin_id),
		color_party_id if faction_visuals_enabled else 0,
		String(faction_tint_mode) if faction_visuals_enabled else "none",
		1 if faction_visuals_enabled else 0,
		1 if is_shadow_silhouette else 0,
		1 if use_outline_pass else 0,
	]
	var mats: Dictionary
	if _mat_palette_cache.has(pal_key):
		var cached_pal: Dictionary = _mat_palette_cache[pal_key]
		mats = cached_pal["mats"]
		_scarf_mat = cached_pal["scarf_mat"]
		_outline_pass_mat = cached_pal["outline"]
	else:
		# Crisp Inverted-Hull Sumi-e Ink Outline Pass (skipped in 12+ actor crowd LOD; shader ink_band stays active!)
		if use_outline_pass and _cached_outline_shader != null:
			_outline_pass_mat = ShaderMaterial.new()
			_outline_pass_mat.shader = _cached_outline_shader
			_outline_pass_mat.set_shader_parameter("outline_color", _resolved_faction_colors.get("outline", skin_def.outline_color))
			_outline_pass_mat.set_shader_parameter("outline_width", float(_resolved_faction_colors.get("outline_width", 0.0155)))
		else:
			_outline_pass_mat = null

		var sumie_shader: Shader = _cached_sumie_shader
		var cloth_tex: Texture2D = _load_char_tex("res://assets/textures/char/cloth_linen_albedo.png")
		if cloth_tex == null:
			cloth_tex = _load_char_tex("res://assets/textures/cloth_weave_albedo.png")
		var cloth_nrm: Texture2D = _load_char_tex("res://assets/textures/char/cloth_linen_normal.png")
		var silk_tex: Texture2D = _load_char_tex("res://assets/textures/char/silk_brocade_albedo.png")
		var silk_nrm: Texture2D = _load_char_tex("res://assets/textures/char/silk_brocade_normal.png")
		var armor_tex: Texture2D = _load_char_tex("res://assets/textures/char/lacquer_armor_albedo.png")
		var armor_nrm: Texture2D = _load_char_tex("res://assets/textures/char/lacquer_armor_normal.png")
		var iron_tex: Texture2D = _load_char_tex("res://assets/textures/char/iron_worn_albedo.png")
		var iron_nrm: Texture2D = _load_char_tex("res://assets/textures/char/iron_worn_normal.png")
		var bamboo_tex: Texture2D = _load_char_tex("res://assets/textures/char/bamboo_weave_albedo.png")
		var bamboo_nrm: Texture2D = _load_char_tex("res://assets/textures/char/bamboo_weave_normal.png")
		var hair_tex: Texture2D = _load_char_tex("res://assets/textures/char/hair_strands_albedo.png")
		var hair_nrm: Texture2D = _load_char_tex("res://assets/textures/char/hair_strands_normal.png")
		var fur_tex: Texture2D = _load_char_tex("res://assets/textures/char/fur_feather_albedo.png")
		var fur_nrm: Texture2D = _load_char_tex("res://assets/textures/char/fur_feather_normal.png")
		var bandage_tex: Texture2D = _load_char_tex("res://assets/textures/char/bandage_wrap_albedo.png")
		var bandage_nrm: Texture2D = _load_char_tex("res://assets/textures/char/bandage_wrap_normal.png")
		var gold_tex: Texture2D = _load_char_tex("res://assets/textures/char/gold_emboss_albedo.png")
		var gold_nrm: Texture2D = _load_char_tex("res://assets/textures/char/gold_emboss_normal.png")

		# Select garment-specific fabric texture so silk robes, samurai lacquer, straw cloaks & linen shinobi read distinctly!
		var use_silk_haori: bool = skin_def.torso_style in [&"kimono_wrap", &"onmyoji_kariginu"]
		var use_armor_haori: bool = skin_def.torso_style in [&"oyoroi_armor", &"scale_haori"]
		var haori_alb: Texture2D = silk_tex if use_silk_haori else (armor_tex if use_armor_haori else cloth_tex)
		var haori_nrm: Texture2D = silk_nrm if use_silk_haori else (armor_nrm if use_armor_haori else cloth_nrm)
		var haori_uv: Vector2 = Vector2(3.2, 3.2) if use_silk_haori else (Vector2(2.6, 2.6) if use_armor_haori else Vector2(4.2, 4.2))
		var use_worn_iron: bool = skin_def.skin_id in [NinjaSkinDefinition.SKIN_YAKSHA_IRON, NinjaSkinDefinition.SKIN_PLAGUE_CROW, NinjaSkinDefinition.SKIN_WOLF_FANG]
		var arm_alb: Texture2D = iron_tex if use_worn_iron else armor_tex
		var arm_nrm: Texture2D = iron_nrm if use_worn_iron else armor_nrm

		# Balanced painterly Dark Sumi-e material palette (zero HDR bloom blowout, rich faction readability & PBR depth!)
		mats = {}
		var cool_rim: Color = _resolved_faction_colors.get("rim", accent_color.lerp(Color(0.76, 0.84, 0.92, 1.0), 0.55))
		var rim_s: float = float(_resolved_faction_colors.get("rim_strength", 0.15))
		var c_dark: Color = _resolved_faction_colors.get("cloth_dark", skin_def.cloth_dark_color.lightened(0.06))
		var c_haori: Color = _resolved_faction_colors.get("haori", skin_def.haori_color)
		var c_accent: Color = _resolved_faction_colors.get("accent", accent_color.darkened(0.08))
		var c_armor: Color = _resolved_faction_colors.get("armor", skin_def.armor_color.lightened(0.10))
		var c_scarf: Color = _resolved_faction_colors.get("scarf", skin_def.scarf_color)
		mats["cloth_dark"] = _make_sumie_mat(sumie_shader, cloth_tex, c_dark, cool_rim, rim_s, 0.88, 0.02, 0.0, true, true, cloth_nrm, Vector2(4.5, 4.5), 0.72, 0.55)
		mats["haori"] = _make_sumie_mat(sumie_shader, haori_alb, c_haori, cool_rim, rim_s + 0.02, 0.76 if use_silk_haori else 0.80, 0.06 if use_silk_haori else 0.04, 0.0, true, true, haori_nrm, haori_uv, 0.82, 0.70)
		mats["accent"] = _make_sumie_mat(sumie_shader, silk_tex if use_silk_haori else cloth_tex, c_accent, accent_color, rim_s + 0.04, 0.70, 0.06, 0.0, true, true, silk_nrm if use_silk_haori else cloth_nrm, Vector2(3.5, 3.5), 0.72, 0.55)
		mats["armor"] = _make_sumie_mat(sumie_shader, arm_alb, c_armor, cool_rim, rim_s + 0.05, 0.36, 0.46, 0.0, true, true, arm_nrm, Vector2(2.4, 2.4), 0.85, 0.90)
		mats["gold"] = _make_sumie_mat(sumie_shader, gold_tex, skin_def.trim_gold_color.darkened(0.05), Color(0.95, 0.88, 0.66, 1.0), 0.16, 0.28, 0.56, 0.0, true, false, gold_nrm, Vector2(2.2, 2.2), 0.58, 0.65)
		mats["mask_white"] = _make_sumie_mat(sumie_shader, silk_tex, Color(0.84, 0.82, 0.78, 1.0), Color(0.78, 0.82, 0.88, 1.0), 0.10, 0.44, 0.06, 0.0, true, true, null, Vector2(2.5, 2.5), 0.22, 0.0)
		mats["bamboo"] = _make_sumie_mat(sumie_shader, bamboo_tex, Color(0.68, 0.56, 0.36, 1.0), Color(0.84, 0.72, 0.46, 1.0), 0.12, 0.76, 0.04, 0.0, true, true, bamboo_nrm, Vector2(3.2, 3.2), 0.95, 1.15)
		mats["hair"] = _make_sumie_mat(sumie_shader, hair_tex, skin_def.hair_color, Color(0.68, 0.74, 0.82, 1.0), 0.14, 0.48, 0.10, 0.0, true, true, hair_nrm, Vector2(3.0, 2.2), 0.78, 0.75)
		mats["hair_fine"] = _make_sumie_mat(sumie_shader, hair_tex, skin_def.hair_color, Color(0.68, 0.74, 0.82, 1.0), 0.14, 0.48, 0.10, 0.0, true, false, hair_nrm, Vector2(3.0, 2.2), 0.78, 0.75)
		mats["fur"] = _make_sumie_mat(sumie_shader, fur_tex, skin_def.hair_color.lightened(0.08), cool_rim, 0.14, 0.84, 0.02, 0.0, true, true, fur_nrm, Vector2(2.8, 2.4), 0.88, 0.95)
		mats["skin"] = _make_sumie_mat(sumie_shader, null, skin_def.skin_tone_color.darkened(0.05), Color(0.86, 0.76, 0.70, 1.0), 0.08, 0.76, 0.0, 0.0, false, false)
		mats["wood"] = _make_sumie_mat(sumie_shader, bamboo_tex, Color(0.42, 0.27, 0.16, 1.0), Color(0.74, 0.56, 0.38, 1.0), 0.12, 0.72, 0.04, 0.0, true, true, bamboo_nrm, Vector2(2.4, 2.4), 0.65, 0.65)
		mats["crimson"] = _make_sumie_mat(sumie_shader, silk_tex, Color(0.66, 0.15, 0.15, 1.0), Color(0.90, 0.45, 0.38, 1.0), 0.14, 0.56, 0.10, 0.0, true, true, silk_nrm, Vector2(3.0, 3.0), 0.68, 0.55)
		mats["bandage"] = _make_sumie_mat(sumie_shader, bandage_tex, Color(0.80, 0.77, 0.70, 1.0), Color(0.82, 0.79, 0.72, 1.0), 0.08, 0.86, 0.0, 0.0, true, false, bandage_nrm, Vector2(2.6, 2.6), 0.90, 0.95)

		# 20 bespoke character-specific 512x512 UV-painted face/mask textures + 3 sculpted Noh/Fox mask textures!
		var face_path := "res://assets/textures/char/faces/%s_face.png" % String(skin_def.skin_id)
		var face_tex: Texture2D = _load_char_tex(face_path)
		if face_tex != null:
			mats["face"] = _make_sumie_mat(sumie_shader, face_tex, Color(1.0, 1.0, 1.0, 1.0), cool_rim, 0.10, 0.68, 0.04, 0.0, true, true, null, Vector2.ONE, 1.0, 0.0, true)
		else:
			mats["face"] = mats["skin"]
		var mk_kit: Texture2D = _load_char_tex("res://assets/textures/char/faces/mask_kitsune.png")
		var mk_han: Texture2D = _load_char_tex("res://assets/textures/char/faces/mask_hannya.png")
		var mk_ten: Texture2D = _load_char_tex("res://assets/textures/char/faces/mask_tengu.png")
		mats["mask_kitsune"] = _make_sumie_mat(sumie_shader, mk_kit, Color.WHITE, Color(0.90, 0.72, 0.96, 1.0), 0.14, 0.34, 0.08, 0.0, mk_kit != null, true, null, Vector2.ONE, 1.0, 0.0, true)
		mats["mask_hannya"] = _make_sumie_mat(sumie_shader, mk_han, Color.WHITE, Color(0.94, 0.58, 0.52, 1.0), 0.14, 0.36, 0.08, 0.0, mk_han != null, true, null, Vector2.ONE, 1.0, 0.0, true)
		mats["mask_tengu"] = _make_sumie_mat(sumie_shader, mk_ten, Color.WHITE, Color(0.94, 0.44, 0.38, 1.0), 0.14, 0.38, 0.08, 0.0, mk_ten != null, true, null, Vector2.ONE, 1.0, 0.0, true)

		var eye_mat := StandardMaterial3D.new()
		eye_mat.albedo_color = accent_color.lightened(0.25)
		eye_mat.emission_enabled = true
		eye_mat.emission = accent_color
		eye_mat.emission_energy_multiplier = 0.95
		eye_mat.roughness = 0.2
		mats["eye_glow"] = eye_mat

		var dark_eye_mat := StandardMaterial3D.new()
		dark_eye_mat.albedo_color = Color(0.05, 0.05, 0.07, 1.0)
		dark_eye_mat.roughness = 0.2
		mats["eye_dark"] = dark_eye_mat

		var steel_mat := StandardMaterial3D.new()
		steel_mat.albedo_color = Color(0.86, 0.90, 0.95, 1.0)
		steel_mat.roughness = 0.20
		steel_mat.metallic = 0.85
		steel_mat.emission_enabled = true
		steel_mat.emission = Color(0.72, 0.80, 0.88)
		steel_mat.emission_energy_multiplier = 0.12
		mats["steel"] = steel_mat

		var veil_mat := StandardMaterial3D.new()
		veil_mat.albedo_color = Color(accent_color.r * 0.35 + 0.48, accent_color.g * 0.35 + 0.52, accent_color.b * 0.35 + 0.56, 0.30)
		veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		veil_mat.roughness = 0.72
		mats["veil"] = veil_mat

		var orb_mat := StandardMaterial3D.new()
		orb_mat.albedo_color = accent_color.lightened(0.25)
		orb_mat.emission_enabled = true
		orb_mat.emission = accent_color
		orb_mat.emission_energy_multiplier = 0.95
		orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		orb_mat.albedo_color.a = 0.88
		mats["orb"] = orb_mat

		var lantern_mat := StandardMaterial3D.new()
		lantern_mat.albedo_color = Color(0.96, 0.78, 0.46, 1.0)
		lantern_mat.emission_enabled = true
		lantern_mat.emission = Color(0.95, 0.64, 0.24)
		lantern_mat.emission_energy_multiplier = 0.95
		lantern_mat.roughness = 0.65
		mats["lantern"] = lantern_mat

		# Dynamic flowing cloth / hair / tail material (controlled luminosity, dyed to faction in multi-actor mode!)
		var s_mat := StandardMaterial3D.new()
		s_mat.albedo_color = c_scarf
		if faction_visuals_enabled or skin_def.scarf_style in [&"spirit_tails", &"twin_ribbon", &"talisman_ribbons"]:
			s_mat.emission_enabled = true
			s_mat.emission = c_scarf
			s_mat.emission_energy_multiplier = 0.30 if faction_visuals_enabled else 0.22
		s_mat.roughness = 0.58
		s_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if cloth_tex != null:
			s_mat.albedo_texture = cloth_tex
			s_mat.uv1_scale = Vector3(3.0, 1.0, 1.0)
		_scarf_mat = s_mat

		# Locked Character Inspection Mode: Atmospheric Dark Sumi-e Living Ink Shadow Silhouette!
		if is_shadow_silhouette:
			var sh_mat := _make_sumie_mat(sumie_shader, null, Color(0.026, 0.032, 0.046, 1.0), Color(0.46, 0.56, 0.70, 1.0), 0.46, 0.92, 0.04, 0.0, false, true)
			var sh_rim := _make_sumie_mat(sumie_shader, null, Color(0.042, 0.052, 0.072, 1.0), Color(0.58, 0.70, 0.84, 1.0), 0.58, 0.85, 0.08, 0.0, false, true)
			for k_m in mats.keys():
				mats[k_m] = sh_rim if (k_m in ["gold", "accent", "orb", "eye_glow", "lantern"]) else sh_mat
			var sh_scarf := StandardMaterial3D.new()
			sh_scarf.albedo_color = Color(0.038, 0.046, 0.064, 0.96)
			sh_scarf.roughness = 0.88
			sh_scarf.cull_mode = BaseMaterial3D.CULL_DISABLED
			_scarf_mat = sh_scarf

		_mat_palette_cache[pal_key] = {
			"mats": mats,
			"scarf_mat": _scarf_mat,
			"outline": _outline_pass_mat,
		}

	rig_root = Node3D.new()
	rig_root.name = "NinjaRig"
	rig_root.scale = Vector3(skin_def.width_scale, skin_def.height_scale, skin_def.width_scale)
	add_child(rig_root)

	# Future external rigged .glb/.tscn skin mount point!
	if skin_def.custom_rig_scene != null:
		var custom_inst := skin_def.custom_rig_scene.instantiate()
		if custom_inst != null:
			rig_root.add_child(custom_inst)
			_using_custom_rig = true

	if not _using_custom_rig:
		_build_sculpted_procedural_body(mats)

	# Dynamic inertia ribbon strands mesh
	_scarf_mesh = ImmediateMesh.new()
	_scarf_inst = MeshInstance3D.new()
	_scarf_inst.name = "FlowingScarfRibbon"
	_scarf_inst.mesh = _scarf_mesh
	_scarf_inst.material_override = _scarf_mat
	_scarf_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_scarf_inst)

	_build_combat_indicators()
	_rebuild_equipped_weapon_prop()

func _build_sculpted_procedural_body(mats: Dictionary) -> void:
	var cloth_dark: Material = mats["cloth_dark"]
	var haori_mat: Material = mats["haori"]
	var accent_mat: Material = mats["accent"]
	var armor_mat: Material = mats["armor"]
	var gold_mat: Material = mats["gold"]

	var is_heavy: bool = skin_def.body_type == &"heavy"
	var is_slender: bool = skin_def.body_type in [&"slender", &"mystic"]
	var is_tall: bool = skin_def.body_type == &"tall_robed"
	var is_hunch: bool = skin_def.body_type == &"agile_hunch"

	_base_pelvis_y = 0.86 if is_slender else (0.91 if is_tall else 0.88)
	var leg_x: float = 0.145 if is_heavy else (0.108 if is_slender else 0.125)
	var head_y: float = 0.525 if is_tall else (0.495 if is_heavy else (0.465 if is_slender else 0.485))
	var head_z: float = 0.032 if is_hunch else 0.0
	var arm_x: float = 0.335 if is_heavy else (0.242 if is_slender else 0.285)
	var arm_y: float = 0.39 if is_tall else (0.37 if is_heavy else 0.355)
	var arm_z: float = 0.025 if is_hunch else 0.0
	var sid_s: String = String(skin_def.skin_id)

	# Fast path: reuse pre-batched bone ArrayMeshes cached by skin_id (~8 MeshInstance3Ds instead of 50-70!)
	var all_cached: bool = (
		NinjaMeshKit.has_cached_bone_batch(sid_s + "|pelvis")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|torso")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|head")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|left_leg")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|right_leg")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|left_arm")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|right_arm")
		and NinjaMeshKit.has_cached_bone_batch(sid_s + "|katana")
	)
	if all_cached:
		pelvis = Node3D.new(); pelvis.position = Vector3(0.0, _base_pelvis_y, 0.0); rig_root.add_child(pelvis)
		left_leg = Node3D.new(); left_leg.position = Vector3(-leg_x, -0.07, 0.0); pelvis.add_child(left_leg)
		right_leg = Node3D.new(); right_leg.position = Vector3(leg_x, -0.07, 0.0); pelvis.add_child(right_leg)
		torso = Node3D.new(); torso.position = Vector3(0.0, 0.105, 0.0); pelvis.add_child(torso)
		back_prop_root = Node3D.new(); back_prop_root.name = "BackPropRoot"
		back_prop_root.position = Vector3(0.0, 0.27, -0.19 if not is_heavy else -0.23)
		torso.add_child(back_prop_root)
		weapon_prop_root = Node3D.new(); weapon_prop_root.name = "EquippedWeaponProp"
		weapon_prop_root.position = Vector3(0.0, 0.27, -0.22) if skin_def.back_prop_style == &"none" else Vector3(0.22, 0.14, -0.19)
		torso.add_child(weapon_prop_root)
		head = Node3D.new(); head.position = Vector3(0.0, head_y, head_z); torso.add_child(head)
		left_arm = Node3D.new(); left_arm.position = Vector3(-arm_x, arm_y, arm_z); torso.add_child(left_arm)
		right_arm = Node3D.new(); right_arm.position = Vector3(arm_x, arm_y, arm_z); torso.add_child(right_arm)
		katana_pivot = Node3D.new(); katana_pivot.position = Vector3(0.0, -0.47, 0.10); right_arm.add_child(katana_pivot)
		hand_shuriken_root = Node3D.new(); hand_shuriken_root.name = "HandShurikenProp"
		hand_shuriken_root.position = Vector3(0.0, -0.46, 0.12); hand_shuriken_root.visible = false
		left_arm.add_child(hand_shuriken_root)

		var sh_on := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var sh_off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		NinjaMeshKit.apply_batched_bone_mesh(pelvis, NinjaMeshKit.get_cached_bone_batch(sid_s + "|pelvis"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(torso, NinjaMeshKit.get_cached_bone_batch(sid_s + "|torso"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(head, NinjaMeshKit.get_cached_bone_batch(sid_s + "|head"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(left_leg, NinjaMeshKit.get_cached_bone_batch(sid_s + "|left_leg"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(right_leg, NinjaMeshKit.get_cached_bone_batch(sid_s + "|right_leg"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(left_arm, NinjaMeshKit.get_cached_bone_batch(sid_s + "|left_arm"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(right_arm, NinjaMeshKit.get_cached_bone_batch(sid_s + "|right_arm"), mats, sh_on)
		NinjaMeshKit.apply_batched_bone_mesh(katana_pivot, NinjaMeshKit.get_cached_bone_batch(sid_s + "|katana"), mats, sh_off)

		_build_back_prop(back_prop_root, mats)
		_bake_back_prop_meshes(mats)
		_setup_scarf_anchors(torso, pelvis, head)
		_build_gear_visual_accents()
		return

	pelvis = Node3D.new()
	pelvis.position = Vector3(0.0, _base_pelvis_y, 0.0)
	rig_root.add_child(pelvis)

	# Sculpted waist base + Obi sash + Sculpted Obi Bow Knot & Gold Clasp (no boxy blocks!)
	var waist_r: float = 0.215 if is_heavy else (0.155 if is_slender else 0.185)
	_add_taper_mesh(pelvis, Vector3(0.0, 0.0, 0.0), waist_r * 0.96, waist_r * 1.15, 0.22, cloth_dark)
	_add_taper_mesh(pelvis, Vector3(0.0, 0.075, 0.0), waist_r * 1.08, waist_r * 1.05, 0.105, accent_mat)
	# Ornate oval front obi clasp + sculpted rear bow knot
	var clasp := _add_cyl_mesh(pelvis, Vector3(0.0, 0.078, waist_r * 1.04), 0.042, 0.024, gold_mat)
	clasp.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var obi_knot := MeshInstance3D.new()
	obi_knot.mesh = NinjaMeshKit.create_sculpted_obi_knot()
	obi_knot.position = Vector3(0.0, 0.068, -waist_r * 1.02)
	obi_knot.material_override = accent_mat
	pelvis.add_child(obi_knot)

	# Lower Garment / Skirt Silhouette (6 distinct styles!)
	_build_lower_garment(pelvis, mats, waist_r)

	# Sculpted Curved Katana Scabbard (saya) slung cleanly at left hip with gold kurikata & kojiri
	var saya := MeshInstance3D.new()
	saya.mesh = NinjaMeshKit.create_curved_scabbard(0.92)
	saya.position = Vector3(-(waist_r + 0.055), -0.02, -0.14)
	saya.rotation_degrees = Vector3(16.0, 14.0, 0.0)
	saya.material_override = armor_mat
	pelvis.add_child(saya)
	var saya_ring := _add_cyl_mesh(saya, Vector3(0.0, 0.015, 0.18), 0.032, 0.06, gold_mat)
	saya_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	# Articulated Legs with contoured muscles & sculpted split-toe tabi boots (or wide hakama trousers!)
	var use_wide_hakama: bool = (skin_def.lower_style == &"wide_hakama")
	left_leg = _build_leg(Vector3(-leg_x, -0.07, 0.0), mats, is_heavy, is_slender, use_wide_hakama)
	right_leg = _build_leg(Vector3(leg_x, -0.07, 0.0), mats, is_heavy, is_slender, use_wide_hakama)
	pelvis.add_child(left_leg)
	pelvis.add_child(right_leg)

	# Sculpted Body-Typed Torso
	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.105, 0.0)
	pelvis.add_child(torso)

	var torso_mi := MeshInstance3D.new()
	torso_mi.mesh = NinjaMeshKit.create_sculpted_torso(skin_def.body_type)
	torso_mi.material_override = haori_mat
	torso.add_child(torso_mi)

	# Distinct Torso Garment / Armor Silhouette (8 styles — NO identical neon X-straps!)
	_build_torso_garment(torso, mats)

	# Distinct Sculpted Shoulder / Mantle Silhouette (10 styles!)
	_build_skin_shoulders(torso, mats)

	# Signature Back Prop Mount (14 iconic silhouettes!)
	back_prop_root = Node3D.new()
	back_prop_root.name = "BackPropRoot"
	back_prop_root.position = Vector3(0.0, 0.27, -0.19 if not is_heavy else -0.23)
	torso.add_child(back_prop_root)
	_build_back_prop(back_prop_root, mats)

	# Equipped Weapon Back/Hip Mount (offset gracefully if character has large back prop!)
	weapon_prop_root = Node3D.new()
	weapon_prop_root.name = "EquippedWeaponProp"
	if skin_def.back_prop_style == &"none":
		weapon_prop_root.position = Vector3(0.0, 0.27, -0.22)
	else:
		# Mount equipped shuriken cleanly on right lower back/hip so it never clashes with wings/drums/gourd!
		weapon_prop_root.position = Vector3(0.22, 0.14, -0.19)
	torso.add_child(weapon_prop_root)

	# Sculpted Head + 20 Bespoke Headgears/Masks/Hairstyles!
	head = Node3D.new()
	head.position = Vector3(0.0, head_y, head_z)
	torso.add_child(head)
	_build_skin_head(head, mats)

	# Setup multi-strand dynamic physics anchors (scarf / hair / fox tails / coat-tails)
	_setup_scarf_anchors(torso, pelvis, head)

	# Articulated Arms (with optional flowing wide kimono sleeves!)
	var has_wide_sleeves: bool = (skin_def.shoulder_style == &"wide_sleeves")
	left_arm = _build_arm(Vector3(-arm_x, arm_y, arm_z), mats, is_heavy, is_slender, has_wide_sleeves)
	right_arm = _build_arm(Vector3(arm_x, arm_y, arm_z), mats, is_heavy, is_slender, has_wide_sleeves)
	torso.add_child(left_arm)
	torso.add_child(right_arm)

	# Forged Curved Katana in right hand
	katana_pivot = Node3D.new()
	katana_pivot.position = Vector3(0.0, -0.47, 0.10)
	right_arm.add_child(katana_pivot)
	_add_cyl_mesh(katana_pivot, Vector3(0.0, 0.0, -0.09), 0.020, 0.23, cloth_dark).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_add_cyl_mesh(katana_pivot, Vector3(0.0, 0.0, 0.045), 0.056, 0.018, gold_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var blade_mi := MeshInstance3D.new()
	blade_mi.mesh = NinjaMeshKit.create_curved_katana()
	blade_mi.position = Vector3(0.0, 0.0, 0.055)
	blade_mi.material_override = mats["steel"]
	katana_pivot.add_child(blade_mi)

	# Throwing-hand shuriken preview during charge & windup
	hand_shuriken_root = Node3D.new()
	hand_shuriken_root.name = "HandShurikenProp"
	hand_shuriken_root.position = Vector3(0.0, -0.46, 0.12)
	hand_shuriken_root.visible = false
	left_arm.add_child(hand_shuriken_root)

	# Bake static child MeshInstance3Ds per animated bone into single multi-surface ArrayMeshes (~60 nodes -> ~9!)
	var mat_to_key: Dictionary = {}
	for k_m in mats.keys():
		var mv: Material = mats[k_m]
		if mv != null and not mat_to_key.has(mv):
			mat_to_key[mv] = String(k_m)
	var can_cache: bool = not is_shadow_silhouette
	var excl: Array = [torso, head, left_arm, right_arm, left_leg, right_leg, katana_pivot, back_prop_root, weapon_prop_root, hand_shuriken_root]
	for anc_n: Node3D in scarf_anchors:
		excl.append(anc_n)
	for anim_n: Node3D in _animated_prop_nodes:
		excl.append(anim_n)
	var sh_on2 := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sh_off2 := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	NinjaMeshKit.bake_bone_static_meshes(pelvis, mats, mat_to_key, excl, (sid_s + "|pelvis") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(torso, mats, mat_to_key, excl, (sid_s + "|torso") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(head, mats, mat_to_key, excl, (sid_s + "|head") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(left_leg, mats, mat_to_key, excl, (sid_s + "|left_leg") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(right_leg, mats, mat_to_key, excl, (sid_s + "|right_leg") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(left_arm, mats, mat_to_key, excl, (sid_s + "|left_arm") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(right_arm, mats, mat_to_key, excl, (sid_s + "|right_arm") if can_cache else "", sh_on2)
	NinjaMeshKit.bake_bone_static_meshes(katana_pivot, mats, mat_to_key, excl, (sid_s + "|katana") if can_cache else "", sh_off2)
	_bake_back_prop_meshes(mats, mat_to_key)
	_build_gear_visual_accents()

func _build_gear_visual_accents() -> void:
	_gear_bracer_nodes.clear()
	_gear_boots_nodes.clear()
	_gear_seal_node = null
	if is_shadow_silhouette or is_dummy_visual or crowd_lod_active:
		return
	if _gear_shared_meshes.is_empty():
		var br_m := CylinderMesh.new()
		br_m.top_radius = 0.088
		br_m.bottom_radius = 0.082
		br_m.height = 0.09
		br_m.radial_segments = 10
		_gear_shared_meshes["bracer"] = br_m

		var bt_m := TorusMesh.new()
		bt_m.inner_radius = 0.068
		bt_m.outer_radius = 0.105
		bt_m.rings = 10
		bt_m.ring_segments = 6
		_gear_shared_meshes["boots"] = bt_m

		var sl_m := BoxMesh.new()
		sl_m.size = Vector3(0.085, 0.085, 0.028)
		_gear_shared_meshes["seal"] = sl_m

		var br_mat := StandardMaterial3D.new()
		br_mat.albedo_color = Color(0.92, 0.78, 0.42, 1.0)
		br_mat.metallic = 0.78
		br_mat.roughness = 0.28
		br_mat.emission_enabled = true
		br_mat.emission = Color(0.95, 0.78, 0.36)
		br_mat.emission_energy_multiplier = 0.85
		_gear_shared_mats["bracer"] = br_mat

		var bt_mat := StandardMaterial3D.new()
		bt_mat.albedo_color = Color(0.42, 0.90, 0.96, 1.0)
		bt_mat.roughness = 0.25
		bt_mat.emission_enabled = true
		bt_mat.emission = Color(0.38, 0.88, 0.98)
		bt_mat.emission_energy_multiplier = 1.15
		_gear_shared_mats["boots"] = bt_mat

		var sl_mat := StandardMaterial3D.new()
		sl_mat.albedo_color = Color(1.0, 0.68, 0.24, 1.0)
		sl_mat.roughness = 0.22
		sl_mat.emission_enabled = true
		sl_mat.emission = Color(1.0, 0.62, 0.18)
		sl_mat.emission_energy_multiplier = 1.35
		_gear_shared_mats["seal"] = sl_mat

	var sh_off := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if left_arm != null:
		var lb := MeshInstance3D.new()
		lb.name = "GearBracerL"
		lb.mesh = _gear_shared_meshes["bracer"]
		lb.material_override = _gear_shared_mats["bracer"]
		lb.position = Vector3(0.0, -0.36, 0.01)
		lb.cast_shadow = sh_off
		lb.visible = _vis_has_bracer
		left_arm.add_child(lb)
		_gear_bracer_nodes.append(lb)
	if right_arm != null:
		var rb := MeshInstance3D.new()
		rb.name = "GearBracerR"
		rb.mesh = _gear_shared_meshes["bracer"]
		rb.material_override = _gear_shared_mats["bracer"]
		rb.position = Vector3(0.0, -0.36, 0.01)
		rb.cast_shadow = sh_off
		rb.visible = _vis_has_bracer
		right_arm.add_child(rb)
		_gear_bracer_nodes.append(rb)
	if left_leg != null:
		var la := MeshInstance3D.new()
		la.name = "GearBootsL"
		la.mesh = _gear_shared_meshes["boots"]
		la.material_override = _gear_shared_mats["boots"]
		la.position = Vector3(0.0, -0.60, 0.02)
		la.cast_shadow = sh_off
		la.visible = _vis_has_boots
		left_leg.add_child(la)
		_gear_boots_nodes.append(la)
	if right_leg != null:
		var ra := MeshInstance3D.new()
		ra.name = "GearBootsR"
		ra.mesh = _gear_shared_meshes["boots"]
		ra.material_override = _gear_shared_mats["boots"]
		ra.position = Vector3(0.0, -0.60, 0.02)
		ra.cast_shadow = sh_off
		ra.visible = _vis_has_boots
		right_leg.add_child(ra)
		_gear_boots_nodes.append(ra)
	if torso != null:
		var sl := MeshInstance3D.new()
		sl.name = "GearSeal"
		sl.mesh = _gear_shared_meshes["seal"]
		sl.material_override = _gear_shared_mats["seal"]
		sl.position = Vector3(-0.22, 0.12, -0.16)
		sl.rotation_degrees = Vector3(0.0, 0.0, 45.0)
		sl.cast_shadow = sh_off
		sl.visible = _vis_has_seal
		torso.add_child(sl)
		_gear_seal_node = sl

func set_gear_visuals(p_bracer: bool, p_boots: bool, p_seal: bool) -> void:
	if _vis_has_bracer == p_bracer and _vis_has_boots == p_boots and _vis_has_seal == p_seal:
		return
	_vis_has_bracer = p_bracer
	_vis_has_boots = p_boots
	_vis_has_seal = p_seal
	for n: Node3D in _gear_bracer_nodes:
		if is_instance_valid(n):
			n.visible = p_bracer
	for n: Node3D in _gear_boots_nodes:
		if is_instance_valid(n):
			n.visible = p_boots
	if _gear_seal_node != null and is_instance_valid(_gear_seal_node):
		_gear_seal_node.visible = p_seal

func _bake_back_prop_meshes(mats: Dictionary, mat_to_key_in: Dictionary = {}) -> void:
	if back_prop_root == null or back_prop_root.get_child_count() == 0:
		return
	var mat_to_key: Dictionary = mat_to_key_in
	if mat_to_key.is_empty():
		for k_m in mats.keys():
			var mv: Material = mats[k_m]
			if mv != null and not mat_to_key.has(mv):
				mat_to_key[mv] = String(k_m)
	var excl_bp: Array = []
	for anim_n: Node3D in _animated_prop_nodes:
		excl_bp.append(anim_n)
	var sh_bp := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	NinjaMeshKit.bake_bone_static_meshes(back_prop_root, mats, mat_to_key, excl_bp, "", sh_bp)
	for anim_n2: Node3D in _animated_prop_nodes:
		if is_instance_valid(anim_n2) and anim_n2.get_child_count() > 1:
			NinjaMeshKit.bake_bone_static_meshes(anim_n2, mats, mat_to_key, [], "", sh_bp)

# ==============================================================================
# TORSO GARMENTS (8 DISTINCT SILHOUETTES)
# ==============================================================================

func _build_torso_garment(p_torso: Node3D, mats: Dictionary) -> void:
	var haori_mat: Material = mats["haori"]
	var armor_mat: Material = mats["armor"]
	var accent_mat: Material = mats["accent"]
	var gold_mat: Material = mats["gold"]
	var cloth_dark: Material = mats["cloth_dark"]
	var is_heavy: bool = skin_def.body_type == &"heavy"
	var w_sc: float = 1.15 if is_heavy else (0.86 if skin_def.body_type in [&"slender", &"mystic"] else 1.0)

	match skin_def.torso_style:
		&"oyoroi_armor":
			# Heavy 4-tier lamellar Samurai cuirass + gold cord + chest crest medallion
			var chest := MeshInstance3D.new()
			chest.mesh = NinjaMeshKit.create_curved_chestplate(true, w_sc)
			chest.position = Vector3(0.0, 0.24, 0.0)
			chest.material_override = armor_mat
			p_torso.add_child(chest)
			# Horizontal gilded armor trim ribs
			for ry: float in [0.15, 0.25, 0.35]:
				var rib := _add_taper_mesh(p_torso, Vector3(0.0, ry, 0.015), 0.245 * w_sc, 0.245 * w_sc, 0.018, gold_mat)
				rib.scale = Vector3(1.0, 1.0, 0.78)
			# Central clan crest disc
			var crest := _add_cyl_mesh(p_torso, Vector3(0.0, 0.30, 0.215 * w_sc), 0.048, 0.022, gold_mat)
			crest.rotation_degrees = Vector3(90.0, 0.0, 0.0)

		&"kimono_wrap":
			# Traditional overlapping diagonal kimono Eri collar + brocade silk chest trim
			var collar := MeshInstance3D.new()
			collar.mesh = NinjaMeshKit.create_kimono_collar()
			collar.scale = Vector3(w_sc, 1.0, w_sc)
			collar.material_override = accent_mat
			p_torso.add_child(collar)
			# Delicate secondary inner collar edge (gold or white contrast)
			var inner_col := MeshInstance3D.new()
			inner_col.mesh = NinjaMeshKit.create_kimono_collar()
			inner_col.position = Vector3(0.0, 0.018, -0.008)
			inner_col.scale = Vector3(w_sc * 0.92, 0.95, w_sc * 0.96)
			inner_col.material_override = mats["mask_white"]
			p_torso.add_child(inner_col)

		&"monk_kesa":
			# Draped Buddhist diagonal Kesa robe + giant carved wooden prayer bead necklace (Juzu)!
			var kesa := _add_taper_mesh(p_torso, Vector3(0.0, 0.24, 0.0), 0.26 * w_sc, 0.22 * w_sc, 0.30, accent_mat)
			kesa.scale = Vector3(1.0, 1.0, 0.74)
			kesa.rotation_degrees = Vector3(0.0, 0.0, 16.0)
			# Sculpted giant wooden prayer beads looping from neck down over chest
			var bead_count: int = 13
			for i in range(bead_count):
				var a: float = lerpf(-1.35, 1.35, float(i) / float(bead_count - 1))
				var bx: float = sin(a) * 0.175 * w_sc
				var by: float = 0.43 - cos(a) * 0.21
				var bz: float = 0.04 + cos(a) * 0.165 * w_sc
				var bead := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.036; sp.height = 0.072; sp.radial_segments = 10; sp.rings = 6
				bead.mesh = sp
				bead.position = Vector3(bx, by, bz)
				bead.material_override = gold_mat if (i == bead_count / 2) else mats["wood"]
				p_torso.add_child(bead)

		&"onmyoji_kariginu":
			# High noble Heian collar + central hanging embroidered stole with gold fringe
			_add_taper_mesh(p_torso, Vector3(0.0, 0.455, 0.0), 0.145, 0.165, 0.085, accent_mat)
			var stole := _add_box_mesh(p_torso, Vector3(0.0, 0.21, 0.172 * w_sc), Vector3(0.105, 0.36, 0.022), accent_mat)
			stole.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
			_add_box_mesh(p_torso, Vector3(0.0, 0.035, 0.180 * w_sc), Vector3(0.115, 0.045, 0.026), gold_mat)
			# Gold star brooch at collar
			var brooch := _add_cyl_mesh(p_torso, Vector3(0.0, 0.39, 0.165 * w_sc), 0.038, 0.022, gold_mat)
			brooch.rotation_degrees = Vector3(90.0, 0.0, 0.0)

		&"straw_mino":
			# Layered 3-tier woven rain-straw Mino cloak + braided hemp collar tie
			var mino := MeshInstance3D.new()
			mino.mesh = NinjaMeshKit.create_straw_mino_cloak()
			mino.scale = Vector3(w_sc, 1.0, w_sc)
			mino.material_override = mats["bamboo"]
			p_torso.add_child(mino)
			var rope := MeshInstance3D.new()
			var rtm := TorusMesh.new(); rtm.inner_radius = 0.145; rtm.outer_radius = 0.180; rtm.rings = 18; rtm.ring_segments = 6
			rope.mesh = rtm
			rope.position = Vector3(0.0, 0.44, 0.0)
			rope.material_override = accent_mat
			p_torso.add_child(rope)

		&"bandaged_ronin":
			# Rugged wrapped chest bandages + diagonal dark leather baldric with metal buckle
			for by: float in [0.14, 0.22, 0.30, 0.37]:
				var wrap := _add_taper_mesh(p_torso, Vector3(0.0, by, 0.012), 0.225 * w_sc, 0.215 * w_sc, 0.052, mats["bandage"])
				wrap.scale = Vector3(1.0, 1.0, 0.74)
				wrap.rotation_degrees = Vector3(0.0, 0.0, 7.0 if int(by * 100) % 2 == 0 else -6.0)
			var baldric := _add_box_mesh(p_torso, Vector3(0.0, 0.25, 0.165 * w_sc), Vector3(0.068, 0.38, 0.032), armor_mat)
			baldric.rotation_degrees = Vector3(0.0, 0.0, -34.0)
			_add_box_mesh(p_torso, Vector3(0.0, 0.26, 0.180 * w_sc), Vector3(0.075, 0.068, 0.025), gold_mat)

		&"scale_haori":
			# Scale brigandine cuirass + central metallic clan medallion + collar plates
			var chest := MeshInstance3D.new()
			chest.mesh = NinjaMeshKit.create_curved_chestplate(true, w_sc)
			chest.position = Vector3(0.0, 0.24, 0.0)
			chest.material_override = haori_mat
			p_torso.add_child(chest)
			var med := _add_cyl_mesh(p_torso, Vector3(0.0, 0.30, 0.195 * w_sc), 0.056, 0.024, gold_mat)
			med.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_add_taper_mesh(p_torso, Vector3(0.0, 0.445, 0.0), 0.165 * w_sc, 0.205 * w_sc, 0.075, armor_mat)

		_: # shinobi_vest
			# Refined sculpted shinobi cuirass + subtle dark leather harness + gold center clasp
			var chest := MeshInstance3D.new()
			chest.mesh = NinjaMeshKit.create_curved_chestplate(false, w_sc)
			chest.position = Vector3(0.0, 0.25, 0.0)
			chest.material_override = armor_mat
			p_torso.add_child(chest)
			# Subtle dark-cloth harness straps with refined gold chest emblem (NO neon blowout!)
			var sl := _add_box_mesh(p_torso, Vector3(-0.052, 0.28, 0.168 * w_sc), Vector3(0.042, 0.32, 0.022), cloth_dark)
			sl.rotation_degrees = Vector3(0.0, 0.0, -24.0)
			var sr := _add_box_mesh(p_torso, Vector3(0.052, 0.28, 0.168 * w_sc), Vector3(0.042, 0.32, 0.022), cloth_dark)
			sr.rotation_degrees = Vector3(0.0, 0.0, 24.0)
			var clasp2 := _add_cyl_mesh(p_torso, Vector3(0.0, 0.28, 0.184 * w_sc), 0.036, 0.020, gold_mat)
			clasp2.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_add_taper_mesh(p_torso, Vector3(0.0, 0.45, 0.0), 0.168, 0.195, 0.078, accent_mat)

# ==============================================================================
# LOWER GARMENTS (6 DISTINCT SILHOUETTES)
# ==============================================================================

func _build_lower_garment(p_pelvis: Node3D, mats: Dictionary, waist_r: float) -> void:
	var haori_mat: Material = mats["haori"]
	var armor_mat: Material = mats["armor"]
	var accent_mat: Material = mats["accent"]
	var gold_mat: Material = mats["gold"]

	match skin_def.lower_style:
		&"wide_hakama":
			# Wide pleated culotte waist drape (main wide legs built on articulated left_leg/right_leg!)
			var hip_drape := MeshInstance3D.new()
			hip_drape.mesh = NinjaMeshKit.create_pleated_haori_skirt(0.24, 1.08, 0.95)
			hip_drape.position = Vector3(0.0, 0.04, 0.0)
			hip_drape.material_override = mats["cloth_dark"]
			p_pelvis.add_child(hip_drape)

		&"tassets_kusazuri":
			# 6 sculpted segmented 3-tier samurai armor tassets encircling the waist!
			for i in range(6):
				var a: float = (float(i) + 0.5) / 6.0 * TAU
				var tasset := MeshInstance3D.new()
				tasset.mesh = NinjaMeshKit.create_kusazuri_tasset(0.22, 0.38)
				tasset.position = Vector3(sin(a) * (waist_r + 0.02), 0.03, cos(a) * (waist_r * 0.85 + 0.02))
				tasset.rotation.y = a
				tasset.material_override = armor_mat if (i % 2 == 0) else haori_mat
				p_pelvis.add_child(tasset)
				var trim_bar := _add_box_mesh(tasset, Vector3(0.0, -0.365, 0.088), Vector3(0.22, 0.024, 0.026), gold_mat)
				trim_bar.rotation = Vector3.ZERO

		&"furisode_skirt":
			# Longer sweeping layered kimono skirt with golden brocade lower border
			var sk := MeshInstance3D.new()
			sk.mesh = NinjaMeshKit.create_pleated_haori_skirt(0.50, 1.18, 0.65)
			sk.position = Vector3(0.0, 0.04, 0.0)
			sk.material_override = haori_mat
			p_pelvis.add_child(sk)
			var sk_inner := MeshInstance3D.new()
			sk_inner.mesh = NinjaMeshKit.create_pleated_haori_skirt(0.54, 1.06, 0.88)
			sk_inner.position = Vector3(0.0, 0.03, 0.0)
			sk_inner.material_override = accent_mat
			p_pelvis.add_child(sk_inner)

		&"tattered_hem":
			# Jagged asymmetrical battle-worn ronin coat-tails
			var tat := MeshInstance3D.new()
			tat.mesh = NinjaMeshKit.create_tattered_hem(0.46)
			tat.position = Vector3(0.0, 0.04, 0.0)
			tat.material_override = haori_mat
			p_pelvis.add_child(tat)

		&"monk_robe":
			# Flowing temple robe + hanging front ceremonial apron flap with gold trim
			var robe := MeshInstance3D.new()
			robe.mesh = NinjaMeshKit.create_pleated_haori_skirt(0.56, 1.12, 0.96)
			robe.position = Vector3(0.0, 0.04, 0.0)
			robe.material_override = haori_mat
			p_pelvis.add_child(robe)
			var apron := _add_box_mesh(p_pelvis, Vector3(0.0, -0.25, waist_r * 0.96), Vector3(0.20, 0.50, 0.025), accent_mat)
			apron.rotation_degrees = Vector3(-5.0, 0.0, 0.0)
			_add_box_mesh(apron, Vector3(0.0, -0.23, 0.008), Vector3(0.21, 0.04, 0.028), gold_mat)

		_: # shinobi_hakama
			var skirt := MeshInstance3D.new()
			skirt.mesh = NinjaMeshKit.create_pleated_haori_skirt(0.37, 1.0, 0.72)
			skirt.position = Vector3(0.0, 0.04, 0.0)
			skirt.material_override = haori_mat
			p_pelvis.add_child(skirt)

# ==============================================================================
# SHOULDERS & MANTLES (10 DISTINCT SILHOUETTES)
# ==============================================================================

func _build_skin_shoulders(p_torso: Node3D, mats: Dictionary) -> void:
	var haori_mat: Material = mats["haori"]
	var armor_mat: Material = mats["armor"]
	var accent_mat: Material = mats["accent"]
	var gold_mat: Material = mats["gold"]
	var white_mat: Material = mats["mask_white"]
	var is_heavy: bool = skin_def.body_type == &"heavy"
	var sx_off: float = 0.24 if is_heavy else (0.17 if skin_def.body_type in [&"slender", &"mystic"] else 0.20)
	var sy_off: float = 0.43 if skin_def.body_type == &"tall_robed" else 0.40

	match skin_def.shoulder_style:
		&"ronin_mantle":
			var mantle := MeshInstance3D.new()
			mantle.mesh = NinjaMeshKit.create_ronin_mantle()
			mantle.material_override = haori_mat
			p_torso.add_child(mantle)
			_add_taper_mesh(p_torso, Vector3(0.0, 0.44, 0.0), 0.21, 0.26, 0.055, accent_mat)

		&"straw_mantle":
			# Wide flared straw rain-cape shoulder mantle
			var sm := MeshInstance3D.new()
			sm.mesh = NinjaMeshKit.create_ronin_mantle()
			sm.scale = Vector3(1.10, 0.92, 1.08)
			sm.position = Vector3(0.0, 0.05, 0.0)
			sm.material_override = mats["bamboo"]
			p_torso.add_child(sm)

		&"feather_collar":
			# Layered sculpted crow/fox/wolf fur & feather ruff encircling collar!
			for idx in range(9):
				var a: float = lerpf(-2.25, 2.25, float(idx) / 8.0)
				var f := _add_taper_mesh(
					p_torso,
					Vector3(sin(a) * (sx_off + 0.04), sy_off + 0.02, -cos(a) * 0.18),
					0.022, 0.068, 0.19,
					white_mat if (skin_def.skin_id == NinjaSkinDefinition.SKIN_SNOW_KITSUNE and idx % 2 == 0) else mats.get("fur", mats["hair"])
				)
				f.rotation_degrees = Vector3(-26.0 * cos(a), 0.0, -34.0 * sin(a))

		&"jagged_oni":
			# Aggressive curved double-tier spiked demon pauldrons
			for sx: float in [-1.0, 1.0]:
				var s1 := MeshInstance3D.new()
				s1.mesh = NinjaMeshKit.create_curved_sode_plate(0.28, 0.24, true)
				s1.position = Vector3(sx * sx_off, sy_off + 0.01, 0.0)
				s1.scale = Vector3(sx, 1.0, 1.0)
				s1.material_override = armor_mat
				p_torso.add_child(s1)
				var s2 := MeshInstance3D.new()
				s2.mesh = NinjaMeshKit.create_curved_sode_plate(0.22, 0.18, true)
				s2.position = Vector3(sx * (sx_off + 0.02), sy_off + 0.045, 0.0)
				s2.scale = Vector3(sx, 1.0, 1.0)
				s2.material_override = accent_mat
				p_torso.add_child(s2)

		&"asym_pauldron":
			# Striking asymmetric warrior silhouette: massive armored left shoulder + sleek cloth right!
			var s1 := MeshInstance3D.new()
			s1.mesh = NinjaMeshKit.create_curved_sode_plate(0.30, 0.25, false)
			s1.position = Vector3(-sx_off, sy_off + 0.02, 0.0)
			s1.scale = Vector3(-1.0, 1.0, 1.0)
			s1.material_override = armor_mat
			p_torso.add_child(s1)
			var s2 := MeshInstance3D.new()
			s2.mesh = NinjaMeshKit.create_curved_sode_plate(0.24, 0.19, false)
			s2.position = Vector3(-(sx_off + 0.02), sy_off + 0.055, 0.0)
			s2.scale = Vector3(-1.0, 1.0, 1.0)
			s2.material_override = gold_mat
			p_torso.add_child(s2)

		&"bead_shawl":
			# Giant carved monk prayer beads looping dramatically over both shoulders!
			var count: int = 16
			for i in range(count):
				var a: float = float(i) / float(count) * TAU
				var bead := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.044; sp.height = 0.088; sp.radial_segments = 10; sp.rings = 6
				bead.mesh = sp
				bead.position = Vector3(sin(a) * (sx_off + 0.08), sy_off + 0.02 + cos(a * 2.0) * 0.04, cos(a) * 0.21)
				bead.material_override = gold_mat if (i % 4 == 0) else mats["wood"]
				p_torso.add_child(bead)

		&"wing_mantle":
			# Sweeping sculpted crow-feather / butterfly wing-fins crowning each shoulder!
			for sx: float in [-1.0, 1.0]:
				var wf := MeshInstance3D.new()
				wf.mesh = NinjaMeshKit.create_shoulder_wing_fin()
				wf.position = Vector3(sx * sx_off, sy_off + 0.02, 0.0)
				wf.scale = Vector3(sx, 1.0, 1.0)
				wf.material_override = haori_mat
				p_torso.add_child(wf)
				var wf2 := MeshInstance3D.new()
				wf2.mesh = NinjaMeshKit.create_shoulder_wing_fin()
				wf2.position = Vector3(sx * (sx_off + 0.01), sy_off + 0.045, 0.02)
				wf2.scale = Vector3(sx * 0.72, 0.72, 0.72)
				wf2.material_override = accent_mat
				p_torso.add_child(wf2)

		&"wide_sleeves":
			# Graceful draped shoulder caps (full hanging kimono sleeves mounted on articulated arms!)
			for sx: float in [-1.0, 1.0]:
				var cap := MeshInstance3D.new()
				cap.mesh = NinjaMeshKit.create_curved_sode_plate(0.22, 0.14, false)
				cap.position = Vector3(sx * sx_off, sy_off + 0.01, 0.0)
				cap.scale = Vector3(sx, 1.0, 1.0)
				cap.material_override = haori_mat
				p_torso.add_child(cap)

		&"light_guards":
			for sx: float in [-1.0, 1.0]:
				var lg := MeshInstance3D.new()
				lg.mesh = NinjaMeshKit.create_curved_sode_plate(0.18, 0.13, false)
				lg.position = Vector3(sx * sx_off, sy_off, 0.0)
				lg.scale = Vector3(sx, 1.0, 1.0)
				lg.material_override = armor_mat
				p_torso.add_child(lg)

		_: # layered_sode
			for sx: float in [-1.0, 1.0]:
				var s1 := MeshInstance3D.new()
				s1.mesh = NinjaMeshKit.create_curved_sode_plate(0.26, 0.21, false)
				s1.position = Vector3(sx * sx_off, sy_off, 0.0)
				s1.scale = Vector3(sx, 1.0, 1.0)
				s1.material_override = armor_mat
				p_torso.add_child(s1)
				var s2 := MeshInstance3D.new()
				s2.mesh = NinjaMeshKit.create_curved_sode_plate(0.21, 0.15, false)
				s2.position = Vector3(sx * (sx_off + 0.01), sy_off + 0.035, 0.0)
				s2.scale = Vector3(sx, 1.0, 1.0)
				s2.material_override = gold_mat
				p_torso.add_child(s2)

# ==============================================================================
# 20 COMPLETELY UNIQUE BESPOKE HEADGEAR, HELMET, HAIR & MASK DESIGNS!
# ==============================================================================

func _build_skin_head(p_head: Node3D, mats: Dictionary) -> void:
	var cloth_dark: Material = mats["cloth_dark"]
	var haori_mat: Material = mats["haori"]
	var accent_mat: Material = mats["accent"]
	var armor_mat: Material = mats["armor"]
	var gold_mat: Material = mats["gold"]
	var white_mat: Material = mats["mask_white"]
	var bamboo_mat: Material = mats["bamboo"]
	var hair_mat: Material = mats["hair"]
	var hair_fine: Material = mats.get("hair_fine", hair_mat)
	var fur_mat: Material = mats.get("fur", hair_mat)
	var face_mat: Material = mats.get("face", mats["skin"])
	var eye_glow: Material = mats["eye_glow"]

	var style: StringName = skin_def.headgear_style
	var head_arch: StringName = &"standard"
	if style in [&"kunoichi_sakura", &"bamboo_veil", &"butterfly_phantom", &"kitsune_mask", &"lotus_shrine", &"hannya_witch"]:
		head_arch = &"slender"
	elif style in [&"shogun_kabuto", &"wolf_fang", &"oni_horns", &"raijin_drummer", &"monk_vajra", &"yaksha_iron"]:
		head_arch = &"heavy"
	elif style in [&"komuso_flute", &"plague_crow", &"tengu_karasu"]:
		head_arch = &"masked"

	# Sculpted anatomical head mesh with front-centered UV painted with each character's bespoke 512x512 Sumi-e face/mask!
	var skull := MeshInstance3D.new()
	skull.mesh = NinjaMeshKit.create_sculpted_head(head_arch)
	skull.material_override = face_mat
	p_head.add_child(skull)

	# --- 20 Individual Sculpted Character Headgear, Volumetric Hair & Mask Assemblies ---
	match style:
		&"crescent_cowl":
			# 1. 无名·残月: Sculpted shinobi cowl + armored forehead plate + bold Golden Crescent Maedate + swept hood tail!
			_add_taper_mesh(p_head, Vector3(0.0, 0.228, 0.0), 0.156, 0.156, 0.044, accent_mat)
			_add_box_mesh(p_head, Vector3(0.0, 0.232, 0.156), Vector3(0.132, 0.050, 0.026), armor_mat)
			var cr := MeshInstance3D.new()
			cr.mesh = NinjaMeshKit.create_crescent_crest()
			cr.position = Vector3(0.0, 0.268, 0.152)
			cr.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
			cr.scale = Vector3(1.12, 1.12, 1.12)
			cr.material_override = gold_mat
			p_head.add_child(cr)
			var cowl := _add_taper_mesh(p_head, Vector3(0.0, 0.115, -0.172), 0.068, 0.138, 0.27, haori_mat)
			cowl.rotation_degrees = Vector3(42.0, 0.0, 0.0)

		&"kunoichi_sakura":
			# 2. 绯樱·双髻: Volumetric hair shell + asymmetric swept bangs + twin cheek sidelocks + Odango buns + gold Kanzashi pins!
			_add_hair_shell(p_head, hair_mat, hair_fine, 0.97, &"swept", true, 0.26)
			for sx: float in [-1.0, 1.0]:
				var bun := MeshInstance3D.new()
				var bsp := SphereMesh.new(); bsp.radius = 0.092; bsp.height = 0.176; bsp.radial_segments = 16; bsp.rings = 10
				bun.mesh = bsp
				bun.position = Vector3(sx * 0.148, 0.278, -0.036)
				bun.material_override = hair_mat
				p_head.add_child(bun)
				var br := MeshInstance3D.new()
				var btm := TorusMesh.new(); btm.inner_radius = 0.074; btm.outer_radius = 0.094; btm.rings = 16; btm.ring_segments = 6
				br.mesh = btm
				br.position = Vector3(sx * 0.128, 0.266, -0.028)
				br.rotation_degrees = Vector3(0.0, 0.0, sx * 52.0)
				br.material_override = accent_mat
				p_head.add_child(br)
				var pin := _add_cyl_mesh(p_head, Vector3(sx * 0.170, 0.308, -0.028), 0.011, 0.30, gold_mat)
				pin.rotation_degrees = Vector3(12.0, 0.0, -sx * 38.0)
				var fl := MeshInstance3D.new()
				var fsp := SphereMesh.new(); fsp.radius = 0.032; fsp.height = 0.064
				fl.mesh = fsp
				fl.position = Vector3(sx * 0.252, 0.415, -0.002)
				fl.material_override = accent_mat
				p_head.add_child(fl)

		&"bamboo_veil":
			# 3. 烟雨·垂纱: Volumetric dark hair + teal lacquered woven Ichimegasa hat + translucent cascading silk veil!
			_add_hair_shell(p_head, hair_mat, hair_fine, 0.96, &"parted", true, 0.24)
			var kasa := MeshInstance3D.new()
			kasa.mesh = NinjaMeshKit.create_bamboo_kasa(0.46, 0.24)
			kasa.position = Vector3(0.0, 0.252, 0.0)
			kasa.material_override = haori_mat
			p_head.add_child(kasa)
			var brim := MeshInstance3D.new()
			var btm := TorusMesh.new(); btm.inner_radius = 0.44; btm.outer_radius = 0.47; btm.rings = 28; btm.ring_segments = 6
			brim.mesh = btm; brim.position = Vector3(0.0, 0.252, 0.0); brim.scale = Vector3(1.0, 0.25, 1.0)
			brim.material_override = gold_mat
			p_head.add_child(brim)
			var veil := MeshInstance3D.new()
			veil.mesh = NinjaMeshKit.create_hat_silk_veil(0.44, 0.36)
			veil.position = Vector3(0.0, 0.246, 0.0)
			veil.material_override = mats["veil"]
			p_head.add_child(veil)
			_add_taper_mesh(p_head, Vector3(0.0, 0.475, 0.0), 0.040, 0.090, 0.06, gold_mat)

		&"plague_crow":
			# 4. 鸦医·白喙: Sculpted bone-white curved crow beak mask + brass emerald goggles + dark wide-brim alchemy hat!
			var beak := MeshInstance3D.new()
			beak.mesh = NinjaMeshKit.create_crow_beak_mask()
			beak.position = Vector3(0.0, 0.132, 0.128)
			beak.material_override = white_mat
			p_head.add_child(beak)
			for sx: float in [-1.0, 1.0]:
				var rim := _add_cyl_mesh(p_head, Vector3(sx * 0.056, 0.184, 0.156), 0.036, 0.030, gold_mat)
				rim.rotation_degrees = Vector3(90.0, sx * 16.0, 0.0)
				var lens := _add_cyl_mesh(p_head, Vector3(sx * 0.058, 0.184, 0.170), 0.025, 0.012, eye_glow)
				lens.rotation_degrees = Vector3(90.0, sx * 16.0, 0.0)
			var brim := _add_cyl_mesh(p_head, Vector3(0.0, 0.248, 0.0), 0.39, 0.024, cloth_dark)
			brim.rotation_degrees = Vector3(6.0, 0.0, 0.0)
			var crown := _add_taper_mesh(p_head, Vector3(0.0, 0.340, -0.01), 0.118, 0.168, 0.19, cloth_dark)
			crown.rotation_degrees = Vector3(6.0, 0.0, 0.0)
			_add_taper_mesh(p_head, Vector3(0.0, 0.272, -0.004), 0.164, 0.170, 0.038, accent_mat)

		&"butterfly_phantom":
			# 5. 幽蝶·幻影: Sculpted indigo hair + swept bangs + silver-violet butterfly half-mask + soaring twin butterfly hair crests!
			_add_hair_shell(p_head, hair_mat, hair_fine, 0.97, &"swept", true, 0.27)
			for sx: float in [-1.0, 1.0]:
				var em := MeshInstance3D.new()
				em.mesh = NinjaMeshKit.create_butterfly_wing(0.68)
				em.position = Vector3(sx * 0.012, 0.174, 0.165)
				em.scale = Vector3(sx, 1.0, 1.0)
				em.material_override = accent_mat
				p_head.add_child(em)
				var em_in := MeshInstance3D.new()
				em_in.mesh = NinjaMeshKit.create_butterfly_wing(0.50)
				em_in.position = Vector3(sx * 0.014, 0.174, 0.171)
				em_in.scale = Vector3(sx, 1.0, 1.0)
				em_in.material_override = white_mat
				p_head.add_child(em_in)
				var bw := MeshInstance3D.new()
				bw.mesh = NinjaMeshKit.create_butterfly_wing(1.62)
				bw.position = Vector3(sx * 0.056, 0.305, -0.008)
				bw.rotation_degrees = Vector3(-18.0, sx * -22.0, sx * 18.0)
				bw.scale = Vector3(sx, 1.0, 1.0)
				bw.material_override = accent_mat
				p_head.add_child(bw)
				var bw_trim := MeshInstance3D.new()
				bw_trim.mesh = NinjaMeshKit.create_butterfly_wing(1.18)
				bw_trim.position = Vector3(sx * 0.056, 0.305, 0.010)
				bw_trim.rotation_degrees = Vector3(-18.0, sx * -22.0, sx * 18.0)
				bw_trim.scale = Vector3(sx, 1.0, 1.0)
				bw_trim.material_override = gold_mat
				p_head.add_child(bw_trim)

		&"ronin_kasa":
			# 6. 孤笠·浪人: Broad sculpted herringbone-bamboo Ronin Kasa + gold lacquer brim + tousled back hair!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.00, &"", false, 0.0)
			var kasa := MeshInstance3D.new()
			kasa.mesh = NinjaMeshKit.create_bamboo_kasa(0.52, 0.225)
			kasa.position = Vector3(0.0, 0.225, 0.0)
			kasa.rotation_degrees = Vector3(6.0, 0.0, 0.0)
			kasa.material_override = bamboo_mat
			p_head.add_child(kasa)
			var brim := MeshInstance3D.new()
			var btm := TorusMesh.new(); btm.inner_radius = 0.495; btm.outer_radius = 0.528; btm.rings = 28; btm.ring_segments = 6
			brim.mesh = btm; brim.position = Vector3(0.0, 0.228, 0.0); brim.rotation_degrees = Vector3(6.0, 0.0, 0.0); brim.scale = Vector3(1.0, 0.26, 1.0)
			brim.material_override = gold_mat
			p_head.add_child(brim)
			_add_taper_mesh(p_head, Vector3(0.0, 0.440, 0.016), 0.044, 0.095, 0.054, gold_mat)

		&"shogun_kabuto":
			# 7. 赤备·鹿角: Multi-ridged lacquer Suji-Kabuto + flared Shikoro + gilded Fukigaeshi ear-flaps + towering Golden Stag Antlers!
			var kabuto := MeshInstance3D.new()
			kabuto.mesh = NinjaMeshKit.create_samurai_kabuto()
			kabuto.scale = Vector3(1.06, 1.04, 1.06)
			kabuto.material_override = armor_mat
			p_head.add_child(kabuto)
			_add_box_mesh(p_head, Vector3(0.0, 0.222, 0.172), Vector3(0.195, 0.038, 0.072), gold_mat).rotation_degrees = Vector3(24.0, 0.0, 0.0)
			var disc := _add_cyl_mesh(p_head, Vector3(0.0, 0.272, 0.190), 0.048, 0.022, gold_mat)
			disc.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			for sx: float in [-1.0, 1.0]:
				var ant := MeshInstance3D.new()
				ant.mesh = NinjaMeshKit.create_stag_antler(sx)
				ant.position = Vector3(sx * 0.048, 0.280, 0.140)
				ant.scale = Vector3(1.06, 1.06, 1.06)
				ant.material_override = gold_mat
				p_head.add_child(ant)
				# Curved samurai Fukigaeshi cheek-flaps flanking the helmet!
				var fuki := _add_box_mesh(p_head, Vector3(sx * 0.195, 0.155, 0.068), Vector3(0.022, 0.115, 0.088), gold_mat)
				fuki.rotation_degrees = Vector3(0.0, sx * -28.0, sx * 12.0)

		&"blind_swordsaint":
			# 8. 盲剑·白绫: Flowing silver-white sculpted hair + parted wispy bangs + cheek sidelocks + crisp bordered white blindfold + samurai topknot!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.02, &"parted", true, 0.27)
			var bf := _add_taper_mesh(p_head, Vector3(0.0, 0.172, 0.008), 0.149, 0.149, 0.048, white_mat)
			bf.scale = Vector3(1.0, 1.0, 1.08)
			# Crisp dark ink-indigo borders framing the white silk blindfold so it pops at every distance!
			for by_o: float in [-0.025, 0.025]:
				var btrim := _add_taper_mesh(p_head, Vector3(0.0, 0.172 + by_o, 0.008), 0.151, 0.151, 0.007, cloth_dark)
				btrim.scale = Vector3(1.0, 1.0, 1.08)
			_add_box_mesh(p_head, Vector3(0.0, 0.172, -0.160), Vector3(0.068, 0.056, 0.046), white_mat)
			_add_taper_mesh(p_head, Vector3(0.0, 0.312, -0.055), 0.050, 0.060, 0.046, gold_mat)
			var plume := MeshInstance3D.new()
			plume.mesh = NinjaMeshKit.create_ponytail_plume(0.38)
			plume.position = Vector3(0.0, 0.328, -0.060)
			plume.material_override = hair_mat
			p_head.add_child(plume)

		&"wolf_fang":
			# 9. 苍狼·孤牙: Fur-textured sculpted wolf-pelt hood + tall wolf ears + forged iron fang jaw-guard!
			var whood := MeshInstance3D.new()
			whood.mesh = NinjaMeshKit.create_wolf_hood()
			whood.scale = Vector3(1.05, 1.04, 1.05)
			whood.material_override = fur_mat
			p_head.add_child(whood)
			for sx: float in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				ear.mesh = NinjaMeshKit.create_fox_ear(0.20, 0.110)
				ear.position = Vector3(sx * 0.120, 0.292, 0.018)
				ear.rotation_degrees = Vector3(12.0, 0.0, -sx * 24.0)
				ear.material_override = fur_mat
				p_head.add_child(ear)
				var iear := MeshInstance3D.new()
				iear.mesh = NinjaMeshKit.create_fox_ear(0.125, 0.058)
				iear.position = Vector3(sx * 0.120, 0.298, 0.042)
				iear.rotation_degrees = Vector3(12.0, 0.0, -sx * 24.0)
				iear.material_override = accent_mat
				p_head.add_child(iear)
			for fx: float in [-0.054, 0.054]:
				var fang := _add_taper_mesh(p_head, Vector3(fx, 0.118, 0.168), 0.004, 0.017, 0.054, white_mat)
				fang.rotation_degrees = Vector3(-12.0, 0.0, 0.0)

		&"bamboo_bandit":
			# 10. 青竹·疾风: Messy volumetric hair + wild spiky bangs + white knotted Hachimaki + bamboo-leaf sprig + high wild ponytail!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.01, &"spiky", false, 0.0)
			var hachi := _add_taper_mesh(p_head, Vector3(0.0, 0.232, 0.004), 0.156, 0.156, 0.042, white_mat)
			hachi.scale = Vector3(1.0, 1.0, 1.07)
			var plume := MeshInstance3D.new()
			plume.mesh = NinjaMeshKit.create_ponytail_plume(0.44)
			plume.position = Vector3(0.0, 0.322, -0.052)
			plume.rotation_degrees = Vector3(24.0, 0.0, 0.0)
			plume.material_override = hair_mat
			p_head.add_child(plume)
			var leaf := MeshInstance3D.new()
			leaf.mesh = NinjaMeshKit.create_lotus_petal(0.19, 0.042)
			leaf.position = Vector3(0.142, 0.242, 0.044)
			leaf.rotation_degrees = Vector3(14.0, 35.0, -48.0)
			leaf.material_override = accent_mat
			p_head.add_child(leaf)

		&"oni_horns":
			# 11. 赤牙·修罗: Armored brow plate + twin curved glowing crimson Oni horns + golden horn rings + swept dark Oni mane + gold tusks!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.04, &"", false, 0.0)
			_add_box_mesh(p_head, Vector3(0.0, 0.222, 0.164), Vector3(0.165, 0.050, 0.028), armor_mat)
			for sx: float in [-1.0, 1.0]:
				var horn := MeshInstance3D.new()
				horn.mesh = NinjaMeshKit.create_curved_horn(0.044, 0.29, sx * 0.092, -0.068)
				horn.position = Vector3(sx * 0.098, 0.258, 0.078)
				horn.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
				horn.material_override = accent_mat
				p_head.add_child(horn)
				var hring := _add_taper_mesh(p_head, Vector3(sx * 0.098, 0.275, 0.078), 0.048, 0.052, 0.036, gold_mat)
				hring.rotation_degrees = Vector3(-16.0, 0.0, -sx * 14.0)
			# Swept back demon mane spikes for dramatic top-down & 3/4 silhouette
			for i in range(5):
				var ma: float = lerpf(-0.9, 0.9, float(i) / 4.0)
				var ms := MeshInstance3D.new()
				ms.mesh = NinjaMeshKit.create_curved_hair_spike(0.22, 0.036, -0.10)
				ms.position = Vector3(sin(ma) * 0.10, 0.28, -0.06 - absf(sin(ma)) * 0.03)
				ms.rotation_degrees = Vector3(-42.0, 0.0, -sin(ma) * 32.0)
				ms.material_override = hair_mat
				p_head.add_child(ms)
			for fx: float in [-0.056, 0.056]:
				_add_taper_mesh(p_head, Vector3(fx, 0.118, 0.168), 0.004, 0.018, 0.060, gold_mat)

		&"kitsune_mask":
			# 12. 雪狐·幽冥: Silky snow-white hair + cheek sidelocks + UV-painted sculpted Porcelain Kitsune Mask + tall vermilion-lined Fox Ears!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.00, &"parted", true, 0.28)
			var fmask := MeshInstance3D.new()
			fmask.mesh = NinjaMeshKit.create_kitsune_mask()
			fmask.position = Vector3(0.0, 0.154, 0.134)
			fmask.material_override = mats.get("mask_kitsune", white_mat)
			p_head.add_child(fmask)
			for sx: float in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				ear.mesh = NinjaMeshKit.create_fox_ear(0.25, 0.110)
				ear.position = Vector3(sx * 0.104, 0.272, 0.025)
				ear.rotation_degrees = Vector3(6.0, 0.0, -sx * 16.0)
				ear.material_override = white_mat
				p_head.add_child(ear)
				var iear := MeshInstance3D.new()
				iear.mesh = NinjaMeshKit.create_fox_ear(0.165, 0.058)
				iear.position = Vector3(sx * 0.104, 0.278, 0.048)
				iear.rotation_degrees = Vector3(6.0, 0.0, -sx * 16.0)
				iear.material_override = gold_mat # Vermilion inner ear!
				p_head.add_child(iear)

		&"tengu_karasu":
			# 13. 鸦天狗·墨羽: Wild feather-black hair + UV-painted crimson Tengu mask + long curved Tengu nose + black-and-gold Tokin cap!
			_add_hair_shell(p_head, fur_mat, fur_mat, 1.03, &"", false, 0.0)
			var tmask := MeshInstance3D.new()
			tmask.mesh = NinjaMeshKit.create_hannya_mask()
			tmask.position = Vector3(0.0, 0.154, 0.118)
			tmask.material_override = mats.get("mask_tengu", mats["crimson"])
			p_head.add_child(tmask)
			var nose := MeshInstance3D.new()
			nose.mesh = NinjaMeshKit.create_tengu_nose(0.23)
			nose.position = Vector3(0.0, 0.154, 0.218)
			nose.material_override = mats["crimson"]
			p_head.add_child(nose)
			var tokin := _add_cyl_mesh(p_head, Vector3(0.0, 0.292, 0.128), 0.060, 0.076, cloth_dark)
			tokin.rotation_degrees = Vector3(36.0, 0.0, 0.0)
			var tokin_band := _add_cyl_mesh(p_head, Vector3(0.0, 0.274, 0.136), 0.064, 0.018, gold_mat)
			tokin_band.rotation_degrees = Vector3(36.0, 0.0, 0.0)

		&"raijin_drummer":
			# 14. 雷鸣·太鼓: Sculpted volumetric hair + spiky bangs + 9 curved sweeping silver thunder-hair spikes + twin golden lightning horns!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.04, &"spiky", false, 0.0)
			for i in range(9):
				var a: float = lerpf(-1.75, 1.75, float(i) / 8.0)
				var spk := MeshInstance3D.new()
				spk.mesh = NinjaMeshKit.create_curved_hair_spike(0.24 + (0.04 if i % 2 == 0 else 0.0), 0.048, -0.09)
				spk.position = Vector3(sin(a) * 0.115, 0.275 + cos(a) * 0.025, -0.015 - absf(sin(a)) * 0.045)
				spk.rotation_degrees = Vector3(-16.0, 0.0, -sin(a) * 38.0)
				spk.material_override = hair_mat
				p_head.add_child(spk)
			for sx: float in [-1.0, 1.0]:
				var lhorn := MeshInstance3D.new()
				lhorn.mesh = NinjaMeshKit.create_curved_horn(0.030, 0.22, sx * 0.058, 0.045)
				lhorn.position = Vector3(sx * 0.082, 0.262, 0.102)
				lhorn.material_override = gold_mat
				p_head.add_child(lhorn)

		&"hannya_witch":
			# 15. 般若·鬼面: Silky jet-black hair + curving cheek sidelocks + UV-painted ivory Noh Hannya mask + twin curved golden horns!
			_add_hair_shell(p_head, hair_mat, hair_fine, 1.00, &"parted", true, 0.30)
			var hmask := MeshInstance3D.new()
			hmask.mesh = NinjaMeshKit.create_hannya_mask()
			hmask.position = Vector3(0.0, 0.156, 0.120)
			hmask.material_override = mats.get("mask_hannya", white_mat)
			p_head.add_child(hmask)
			for sx: float in [-1.0, 1.0]:
				var hh := MeshInstance3D.new()
				hh.mesh = NinjaMeshKit.create_curved_horn(0.034, 0.21, sx * 0.040, 0.028)
				hh.position = Vector3(sx * 0.080, 0.262, 0.118)
				hh.material_override = gold_mat
				p_head.add_child(hh)

		&"komuso_flute":
			# 16. 虚无僧·竹笼: Textured herringbone woven reed Tengai basket helmet + dark lacquer weave bands + front eye-peek lattice!
			var tengai := MeshInstance3D.new()
			tengai.mesh = NinjaMeshKit.create_komuso_tengai()
			tengai.material_override = bamboo_mat
			p_head.add_child(tengai)
			for ry: float in [0.06, 0.22, 0.37]:
				_add_taper_mesh(p_head, Vector3(0.0, ry, 0.0), 0.246, 0.246, 0.026, mats["wood"])
			_add_box_mesh(p_head, Vector3(0.0, 0.175, 0.232), Vector3(0.148, 0.058, 0.024), cloth_dark)
			for gx: float in [-0.048, -0.016, 0.016, 0.048]:
				_add_box_mesh(p_head, Vector3(gx, 0.175, 0.244), Vector3(0.008, 0.058, 0.008), bamboo_mat)

		&"onmyoji_eboshi":
			# 17. 晴明·乌帽: Noble parted hair & sidelocks + towering lacquered black Tate-Eboshi + golden star seal + white silk chin cord!
			_add_hair_shell(p_head, hair_mat, hair_fine, 0.98, &"parted", true, 0.22)
			var eboshi := MeshInstance3D.new()
			eboshi.mesh = NinjaMeshKit.create_tate_eboshi()
			eboshi.material_override = cloth_dark
			p_head.add_child(eboshi)
			_add_taper_mesh(p_head, Vector3(0.0, 0.226, 0.0), 0.150, 0.154, 0.028, gold_mat)
			var seal := _add_cyl_mesh(p_head, Vector3(0.0, 0.345, 0.144), 0.044, 0.022, gold_mat)
			seal.rotation_degrees = Vector3(84.0, 0.0, 0.0)
			var cord := MeshInstance3D.new()
			var ctm := TorusMesh.new(); ctm.inner_radius = 0.128; ctm.outer_radius = 0.138; ctm.rings = 18; ctm.ring_segments = 6
			cord.mesh = ctm; cord.position = Vector3(0.0, 0.112, 0.022); cord.rotation_degrees = Vector3(72.0, 0.0, 0.0)
			cord.material_override = white_mat
			p_head.add_child(cord)

		&"monk_vajra":
			# 18. 金刚·苦行: Heavy ascetic head with painted fierce brows/incense marks/beard + engraved golden Vajra headband + crimson jewel!
			var circlet := MeshInstance3D.new()
			var ctm2 := TorusMesh.new(); ctm2.inner_radius = 0.146; ctm2.outer_radius = 0.166; ctm2.rings = 24; ctm2.ring_segments = 8
			circlet.mesh = ctm2; circlet.position = Vector3(0.0, 0.232, 0.005)
			circlet.material_override = gold_mat
			p_head.add_child(circlet)
			var jewel := _add_cyl_mesh(p_head, Vector3(0.0, 0.224, 0.164), 0.024, 0.020, mats["crimson"])
			jewel.rotation_degrees = Vector3(90.0, 0.0, 0.0)

		&"lotus_shrine":
			# 19. 白莲·巫女: Iconic silky jet-black hime-cut bangs + long cheek sidelocks + ornate 7-petal Golden Lotus Crown + crimson bow!
			_add_hair_shell(p_head, hair_mat, hair_fine, 0.99, &"hime", true, 0.29)
			for i in range(7):
				var a: float = lerpf(-1.18, 1.18, float(i) / 6.0)
				var pet := MeshInstance3D.new()
				pet.mesh = NinjaMeshKit.create_lotus_petal(0.165 if i == 3 else 0.132, 0.044)
				pet.position = Vector3(sin(a) * 0.120, 0.252, cos(a) * 0.128 + 0.012)
				pet.rotation_degrees = Vector3(-16.0, rad_to_deg(a), 0.0)
				pet.material_override = gold_mat if (i % 2 == 1) else white_mat
				p_head.add_child(pet)
			_add_box_mesh(p_head, Vector3(0.0, 0.205, -0.166), Vector3(0.165, 0.062, 0.044), mats["crimson"])

		&"yaksha_iron":
			# 20. 夜叉·铁枷: Forged hammered-iron cage helmet + glowing jade horizontal visor slit + bronze-riveted bars + asymmetric shattered horns!
			var visor := _add_taper_mesh(p_head, Vector3(0.0, 0.155, 0.02), 0.166, 0.150, 0.220, armor_mat)
			visor.scale = Vector3(1.0, 1.0, 1.07)
			_add_box_mesh(p_head, Vector3(0.0, 0.174, 0.170), Vector3(0.162, 0.026, 0.022), eye_glow)
			for bx: float in [-0.068, 0.0, 0.068]:
				_add_box_mesh(p_head, Vector3(bx, 0.148, 0.180), Vector3(0.020, 0.172, 0.020), gold_mat)
			var hl := MeshInstance3D.new()
			hl.mesh = NinjaMeshKit.create_curved_horn(0.042, 0.26, -0.078, -0.032)
			hl.position = Vector3(-0.100, 0.260, 0.058)
			hl.material_override = armor_mat
			p_head.add_child(hl)
			var hr := MeshInstance3D.new()
			hr.mesh = NinjaMeshKit.create_curved_horn(0.042, 0.115, 0.038, -0.012)
			hr.position = Vector3(0.100, 0.260, 0.058)
			hr.material_override = armor_mat
			p_head.add_child(hr)

## Adds sculpted volumetric hair crown shell + optional layered bangs + optional cheek-framing sidelocks.
func _add_hair_shell(
	p_head: Node3D,
	hair_mat: Material,
	fine_mat: Material,
	volume: float,
	bangs_style: StringName,
	add_sidelocks: bool,
	sidelock_len: float
) -> void:
	var crown := MeshInstance3D.new()
	crown.mesh = NinjaMeshKit.create_hair_crown_cap(volume)
	crown.material_override = hair_mat
	p_head.add_child(crown)
	if bangs_style != &"":
		var bangs := MeshInstance3D.new()
		bangs.mesh = NinjaMeshKit.create_layered_bangs(bangs_style)
		bangs.scale = Vector3(volume, 1.0, volume)
		bangs.material_override = fine_mat
		p_head.add_child(bangs)
	if add_sidelocks and sidelock_len > 0.05:
		for sx: float in [-1.0, 1.0]:
			var sl := MeshInstance3D.new()
			sl.mesh = NinjaMeshKit.create_sidelock_strand(sx, sidelock_len)
			sl.position = Vector3(sx * 0.128 * volume, 0.225, 0.042)
			sl.material_override = fine_mat
			p_head.add_child(sl)

# ==============================================================================
# 14 SIGNATURE BACK PROPS (UNMISTAKABLE TOP-DOWN & 3/4 CHARACTER IDENTITIES!)
# ==============================================================================

func _build_back_prop(p_root: Node3D, mats: Dictionary) -> void:
	var accent_mat: Material = mats["accent"]
	var gold_mat: Material = mats["gold"]
	var armor_mat: Material = mats["armor"]
	var wood_mat: Material = mats["wood"]
	var white_mat: Material = mats["mask_white"]
	var crimson_mat: Material = mats["crimson"]

	match skin_def.back_prop_style:
		&"raijin_drums":
			# Iconic circular halo of 6 miniature Tomoe taiko drums behind shoulders!
			var ring_node := Node3D.new()
			ring_node.position = Vector3(0.0, 0.26, -0.10)
			p_root.add_child(ring_node)
			var halo := MeshInstance3D.new()
			var htm := TorusMesh.new(); htm.inner_radius = 0.43; htm.outer_radius = 0.455; htm.rings = 28; htm.ring_segments = 6
			halo.mesh = htm; halo.rotation_degrees = Vector3(90.0, 0.0, 0.0); halo.material_override = gold_mat
			ring_node.add_child(halo)
			for i in range(6):
				var a: float = float(i) / 6.0 * TAU - PI * 0.5
				var dpos := Vector3(cos(a) * 0.45, sin(a) * 0.45, 0.0)
				var drum := _add_cyl_mesh(ring_node, dpos, 0.095, 0.078, armor_mat)
				drum.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				var face := _add_cyl_mesh(ring_node, dpos + Vector3(0.0, 0.0, 0.040), 0.078, 0.012, white_mat)
				face.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				var tomoe := _add_cyl_mesh(ring_node, dpos + Vector3(0.0, 0.0, 0.048), 0.028, 0.008, accent_mat)
				tomoe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_animated_prop_nodes.append(ring_node)

		&"wine_gourd":
			# Large lacquered double-bulb Hyotan wine gourd strapped diagonally across back!
			var g_piv := Node3D.new()
			g_piv.position = Vector3(-0.04, 0.02, -0.14)
			g_piv.rotation_degrees = Vector3(12.0, 0.0, -32.0)
			p_root.add_child(g_piv)
			var gourd := MeshInstance3D.new()
			gourd.mesh = NinjaMeshKit.create_wine_gourd()
			gourd.material_override = crimson_mat if skin_def.skin_id == NinjaSkinDefinition.SKIN_BAMBOO_BANDIT else gold_mat
			g_piv.add_child(gourd)
			# Braided waist cord + cork stopper
			var waist_cord := MeshInstance3D.new()
			var wtm := TorusMesh.new(); wtm.inner_radius = 0.068; wtm.outer_radius = 0.088; wtm.rings = 16; wtm.ring_segments = 6
			waist_cord.mesh = wtm; waist_cord.position = Vector3(0.0, 0.02, 0.0); waist_cord.material_override = crimson_mat
			g_piv.add_child(waist_cord)
			_add_cyl_mesh(g_piv, Vector3(0.0, 0.30, 0.0), 0.025, 0.055, wood_mat)

		&"oil_parasol":
			# Traditional Japanese Wagasa oil-paper umbrella tilted gracefully across back!
			var u_piv := Node3D.new()
			u_piv.position = Vector3(-0.08, 0.14, -0.14)
			u_piv.rotation_degrees = Vector3(-24.0, 14.0, -34.0)
			p_root.add_child(u_piv)
			_add_cyl_mesh(u_piv, Vector3(0.0, 0.0, 0.0), 0.018, 0.96, wood_mat)
			var canopy := MeshInstance3D.new()
			canopy.mesh = NinjaMeshKit.create_oil_parasol_canopy(0.42, 0.16)
			canopy.position = Vector3(0.0, 0.28, 0.0)
			canopy.material_override = accent_mat
			u_piv.add_child(canopy)
			# Gold rim & hub finial
			var hub := _add_taper_mesh(u_piv, Vector3(0.0, 0.455, 0.0), 0.022, 0.065, 0.045, gold_mat)
			hub.name = "ParasolHub"

		&"war_banner":
			# Towering Samurai Sashimono back war-banner pole + billowing crested flag!
			var b_piv := Node3D.new()
			b_piv.position = Vector3(-0.10, -0.05, -0.08)
			b_piv.rotation_degrees = Vector3(-8.0, 0.0, 4.0)
			p_root.add_child(b_piv)
			_add_cyl_mesh(b_piv, Vector3(0.0, 0.56, 0.0), 0.018, 1.32, wood_mat)
			_add_cyl_mesh(b_piv, Vector3(0.0, 1.18, -0.15), 0.014, 0.34, wood_mat).rotation_degrees = Vector3(90.0, 0.0, 0.0)
			var cloth := MeshInstance3D.new()
			cloth.mesh = NinjaMeshKit.create_war_banner_cloth(0.32, 0.78)
			cloth.position = Vector3(0.0, 0.38, -0.01)
			cloth.material_override = crimson_mat
			b_piv.add_child(cloth)
			# Gold clan mon emblem on both sides of banner
			var mon := _add_cyl_mesh(b_piv, Vector3(0.015, 0.86, -0.16), 0.085, 0.018, gold_mat)
			mon.rotation_degrees = Vector3(0.0, 0.0, 90.0)

		&"tengu_wings":
			# Pair of sweeping sculpted dark feathered Karasu-Tengu wings!
			for sx: float in [-1.0, 1.0]:
				var w_piv := Node3D.new()
				w_piv.position = Vector3(sx * 0.06, 0.08, -0.04)
				p_root.add_child(w_piv)
				var wing := MeshInstance3D.new()
				wing.mesh = NinjaMeshKit.create_tengu_wing(sx)
				wing.material_override = mats.get("fur", mats["hair"])
				w_piv.add_child(wing)
				_animated_prop_nodes.append(w_piv)

		&"spirit_orbs":
			# 5 gently orbiting luminous fox-fire / phantom spirit spheres!
			var orb_ring := Node3D.new()
			orb_ring.position = Vector3(0.0, 0.24, -0.10)
			p_root.add_child(orb_ring)
			for i in range(5):
				var a: float = lerpf(-1.9, 1.9, float(i) / 4.0)
				var sp_mi := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.062; sp.height = 0.124; sp.radial_segments = 12; sp.rings = 8
				sp_mi.mesh = sp
				sp_mi.position = Vector3(sin(a) * 0.42, cos(a) * 0.36 + 0.05, -0.06 * absf(sin(a)))
				sp_mi.material_override = mats["orb"]
				orb_ring.add_child(sp_mi)
			_animated_prop_nodes.append(orb_ring)

		&"talisman_halo":
			# Floating arc of 6 curved Ofuda paper talisman seals hovering behind Onmyoji / Shrine Maiden!
			var tal_ring := Node3D.new()
			tal_ring.position = Vector3(0.0, 0.25, -0.12)
			p_root.add_child(tal_ring)
			for i in range(6):
				var a: float = lerpf(-1.75, 1.75, float(i) / 5.0)
				var tal := MeshInstance3D.new()
				tal.mesh = NinjaMeshKit.create_paper_talisman()
				tal.position = Vector3(sin(a) * 0.40, cos(a) * 0.34 + 0.06, 0.0)
				tal.rotation_degrees = Vector3(0.0, 0.0, -rad_to_deg(a) * 0.65)
				tal.material_override = white_mat
				tal_ring.add_child(tal)
				# Crimson/gold rune stripe painted on each talisman
				_add_box_mesh(tal, Vector3(0.0, 0.01, 0.016), Vector3(0.022, 0.15, 0.008), crimson_mat)
			_animated_prop_nodes.append(tal_ring)

		&"giant_beads":
			# Oversized carved wooden prayer-bead halo ring slung behind monk!
			var b_ring := Node3D.new()
			b_ring.position = Vector3(0.0, 0.18, -0.12)
			p_root.add_child(b_ring)
			var n_beads: int = 12
			for i in range(n_beads):
				var a: float = float(i) / float(n_beads) * TAU
				var bead := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.072; sp.height = 0.144; sp.radial_segments = 10; sp.rings = 6
				bead.mesh = sp
				bead.position = Vector3(cos(a) * 0.34, sin(a) * 0.34, 0.0)
				bead.material_override = gold_mat if (i % 3 == 0) else wood_mat
				b_ring.add_child(bead)

		&"scroll_pack":
			# Twin lacquered ninja scrolls strapped diagonally in an X across back!
			for sx: float in [-1.0, 1.0]:
				var sc := Node3D.new()
				sc.position = Vector3(0.0, 0.04, -0.06 - (0.04 if sx > 0 else 0.0))
				sc.rotation_degrees = Vector3(0.0, 0.0, sx * 36.0)
				p_root.add_child(sc)
				_add_cyl_mesh(sc, Vector3.ZERO, 0.056, 0.64, mats["haori"])
				_add_cyl_mesh(sc, Vector3(0.0, 0.33, 0.0), 0.064, 0.045, gold_mat)
				_add_cyl_mesh(sc, Vector3(0.0, -0.33, 0.0), 0.064, 0.045, gold_mat)

		&"lantern_staff":
			# Curved iron lantern pole arching over shoulder with glowing Chochin paper lantern!
			var l_piv := Node3D.new()
			l_piv.position = Vector3(-0.14, 0.0, -0.08)
			p_root.add_child(l_piv)
			_add_cyl_mesh(l_piv, Vector3(0.0, 0.42, 0.0), 0.016, 1.05, armor_mat)
			_add_cyl_mesh(l_piv, Vector3(-0.11, 0.90, 0.04), 0.014, 0.24, armor_mat).rotation_degrees = Vector3(0.0, 0.0, 74.0)
			var lantern := MeshInstance3D.new()
			lantern.mesh = NinjaMeshKit.create_paper_lantern()
			lantern.position = Vector3(-0.22, 0.72, 0.05)
			lantern.material_override = mats["lantern"]
			l_piv.add_child(lantern)
			_add_cyl_mesh(lantern, Vector3(0.0, 0.135, 0.0), 0.056, 0.025, armor_mat)
			_add_cyl_mesh(lantern, Vector3(0.0, -0.135, 0.0), 0.056, 0.025, armor_mat)
			_animated_prop_nodes.append(lantern)

		&"twin_blades":
			# Crossed twin wakizashi / ninjato hilts protruding cleanly above shoulders!
			for sx: float in [-1.0, 1.0]:
				var tb := Node3D.new()
				tb.position = Vector3(sx * 0.02, 0.05, -0.06)
				tb.rotation_degrees = Vector3(4.0, 0.0, sx * 28.0)
				p_root.add_child(tb)
				_add_cyl_mesh(tb, Vector3(0.0, -0.06, 0.0), 0.022, 0.68, armor_mat)
				_add_cyl_mesh(tb, Vector3(0.0, 0.28, 0.0), 0.056, 0.020, gold_mat)
				_add_cyl_mesh(tb, Vector3(0.0, 0.40, 0.0), 0.020, 0.22, mats["cloth_dark"])

		&"bamboo_basket":
			# Woven mountain herbalist / Komuso bamboo backpack + protruding bamboo flute / herb sprig!
			var bsk := MeshInstance3D.new()
			bsk.mesh = NinjaMeshKit.create_bamboo_basket()
			bsk.position = Vector3(0.0, 0.02, -0.12)
			bsk.material_override = mats["bamboo"]
			p_root.add_child(bsk)
			# Dark lid rim & protruding shakuhachi bamboo flute
			_add_taper_mesh(p_root, Vector3(0.0, 0.24, -0.12), 0.192, 0.192, 0.032, wood_mat)
			var flute := _add_cyl_mesh(p_root, Vector3(0.10, 0.34, -0.10), 0.022, 0.42, gold_mat)
			flute.rotation_degrees = Vector3(8.0, 0.0, -18.0)

		&"iron_halo":
			# Forged shattered bronze/iron crescent war-halo floating behind neck!
			var ih := Node3D.new()
			ih.position = Vector3(0.0, 0.28, -0.10)
			p_root.add_child(ih)
			var ring := MeshInstance3D.new()
			var rtm := TorusMesh.new(); rtm.inner_radius = 0.36; rtm.outer_radius = 0.40; rtm.rings = 24; rtm.ring_segments = 6
			ring.mesh = rtm; ring.rotation_degrees = Vector3(90.0, 0.0, 0.0); ring.material_override = armor_mat
			ih.add_child(ring)
			for i in range(6):
				var a: float = float(i) / 6.0 * TAU
				var spk := _add_taper_mesh(ih, Vector3(cos(a) * 0.44, sin(a) * 0.44, 0.0), 0.005, 0.024, 0.12, gold_mat)
				spk.rotation_degrees = Vector3(0.0, 0.0, rad_to_deg(a) - 90.0)
			_animated_prop_nodes.append(ih)

		_: # &"none"
			pass

# ==============================================================================
# ARTICULATED SCULPTED LIMBS & MULTI-STRAND FLOWING CLOTH/HAIR/TAIL PHYSICS
# ==============================================================================

func _build_leg(offset: Vector3, mats: Dictionary, is_heavy: bool, is_slender: bool, wide_hakama: bool) -> Node3D:
	var leg := Node3D.new()
	leg.position = offset
	var r_sc: float = 1.15 if is_heavy else (0.86 if is_slender else 1.0)
	if wide_hakama:
		# Broad pleated samurai / miko / onmyoji culotte trouser leg!
		var hleg := MeshInstance3D.new()
		hleg.mesh = NinjaMeshKit.create_wide_hakama_leg(0.62)
		hleg.material_override = mats["cloth_dark"]
		leg.add_child(hleg)
	else:
		# Sculpted anatomical thigh + knee guard + armored shin greave (suneate)
		var thigh := MeshInstance3D.new()
		thigh.mesh = NinjaMeshKit.create_sculpted_limb(0.088 * r_sc, 0.095 * r_sc, 0.068 * r_sc, 0.40)
		thigh.material_override = mats["cloth_dark"]
		leg.add_child(thigh)
		var knee := MeshInstance3D.new()
		var ksp := SphereMesh.new(); ksp.radius = 0.062 * r_sc; ksp.height = 0.115 * r_sc; ksp.radial_segments = 10; ksp.rings = 6
		knee.mesh = ksp; knee.position = Vector3(0.0, -0.39, 0.018); knee.material_override = mats["armor"]
		leg.add_child(knee)
		var calf := MeshInstance3D.new()
		calf.mesh = NinjaMeshKit.create_sculpted_limb(0.066 * r_sc, 0.072 * r_sc, 0.048 * r_sc, 0.34)
		calf.position = Vector3(0.0, -0.39, 0.0)
		calf.material_override = mats["armor"]
		leg.add_child(calf)
		# Crisp shin wrap band
		_add_taper_mesh(leg, Vector3(0.0, -0.52, 0.0), 0.068 * r_sc, 0.064 * r_sc, 0.044, mats["accent"])

	# Sculpted split-toe Japanese Tabi boot (no more rectangular cube feet!)
	var boot := MeshInstance3D.new()
	boot.mesh = NinjaMeshKit.create_sculpted_tabi_boot()
	boot.position = Vector3(0.0, -0.80, 0.0)
	boot.scale = Vector3(r_sc, 1.0, r_sc)
	boot.material_override = mats["cloth_dark"]
	leg.add_child(boot)
	return leg

func _build_arm(offset: Vector3, mats: Dictionary, is_heavy: bool, is_slender: bool, wide_sleeves: bool) -> Node3D:
	var arm := Node3D.new()
	arm.position = offset
	var r_sc: float = 1.18 if is_heavy else (0.84 if is_slender else 1.0)
	if wide_sleeves:
		# Graceful hanging kimono Furisode / Kariginu sleeve moving dynamically with arm!
		var slv := MeshInstance3D.new()
		slv.mesh = NinjaMeshKit.create_wide_kimono_sleeve()
		slv.material_override = mats["haori"]
		arm.add_child(slv)
		# Forearm wrist peeking cleanly out of wide sleeve
		var wrist := MeshInstance3D.new()
		wrist.mesh = NinjaMeshKit.create_sculpted_limb(0.048 * r_sc, 0.046 * r_sc, 0.038 * r_sc, 0.22)
		wrist.position = Vector3(0.0, -0.24, 0.04)
		wrist.material_override = mats["cloth_dark"]
		arm.add_child(wrist)
	else:
		# Sculpted upper arm + armored bracer forearm + cuff trim
		var uarm := MeshInstance3D.new()
		uarm.mesh = NinjaMeshKit.create_sculpted_limb(0.068 * r_sc, 0.072 * r_sc, 0.056 * r_sc, 0.26)
		uarm.material_override = mats["cloth_dark"]
		arm.add_child(uarm)
		var farm := MeshInstance3D.new()
		farm.mesh = NinjaMeshKit.create_sculpted_limb(0.058 * r_sc, 0.060 * r_sc, 0.044 * r_sc, 0.23)
		farm.position = Vector3(0.0, -0.24, 0.03)
		farm.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		farm.material_override = mats["armor"]
		arm.add_child(farm)
		_add_taper_mesh(arm, Vector3(0.0, -0.26, 0.022), 0.062 * r_sc, 0.058 * r_sc, 0.038, mats["accent"])

	# Sculpted gloved hand
	var hand := MeshInstance3D.new()
	hand.mesh = NinjaMeshKit.create_sculpted_hand()
	hand.position = Vector3(0.0, -0.44, 0.06)
	hand.scale = Vector3(r_sc, r_sc, r_sc)
	hand.material_override = mats["cloth_dark"]
	arm.add_child(hand)
	return arm

func _setup_scarf_anchors(p_torso: Node3D, p_pelvis: Node3D, p_head: Node3D) -> void:
	scarf_anchors.clear()
	_scarf_chains.clear()
	_scarf_widths.clear()
	match skin_def.scarf_style:
		&"twin_ribbon":
			for off_x: float in [-0.085, 0.085]:
				var anc := Node3D.new()
				anc.position = Vector3(off_x, 0.44, -0.17)
				p_torso.add_child(anc)
				scarf_anchors.append(anc)
				_scarf_chains.append([])
				_scarf_widths.append(Vector2(0.072, 0.014))
		&"spirit_tails":
			# 3 lush swaying spirit-fox tails anchored at lower back/pelvis!
			for off_x: float in [-0.11, 0.0, 0.11]:
				var anc := Node3D.new()
				anc.position = Vector3(off_x, 0.04, -0.18)
				p_pelvis.add_child(anc)
				scarf_anchors.append(anc)
				_scarf_chains.append([])
				_scarf_widths.append(Vector2(0.095, 0.022))
		&"long_hair":
			# Flowing thick silk hair stream anchored to back of head!
			var ah := Node3D.new()
			ah.position = Vector3(0.0, 0.18, -0.14)
			p_head.add_child(ah)
			scarf_anchors.append(ah)
			_scarf_chains.append([])
			_scarf_widths.append(Vector2(0.125, 0.032))
		&"talisman_ribbons":
			# 3 slender floating ritual streamers from shoulders & back
			for off_x: float in [-0.14, 0.0, 0.14]:
				var anc := Node3D.new()
				anc.position = Vector3(off_x, 0.42, -0.18)
				p_torso.add_child(anc)
				scarf_anchors.append(anc)
				_scarf_chains.append([])
				_scarf_widths.append(Vector2(0.044, 0.012))
		&"swallowtail":
			# Dual wide split kimono/haori swallowtail sashes flowing from waist
			for off_x: float in [-0.10, 0.10]:
				var anc := Node3D.new()
				anc.position = Vector3(off_x, 0.06, -0.19)
				p_pelvis.add_child(anc)
				scarf_anchors.append(anc)
				_scarf_chains.append([])
				_scarf_widths.append(Vector2(0.096, 0.028))
		&"tattered_cape":
			var a1 := Node3D.new(); a1.position = Vector3(0.0, 0.42, -0.20); p_torso.add_child(a1)
			var a2 := Node3D.new(); a2.position = Vector3(0.11, 0.44, -0.17); p_torso.add_child(a2)
			scarf_anchors.append(a1); scarf_anchors.append(a2)
			_scarf_chains.append([]); _scarf_chains.append([])
			_scarf_widths.append(Vector2(0.155, 0.048))
			_scarf_widths.append(Vector2(0.050, 0.012))
		&"smoke_wisps":
			for off_x: float in [-0.09, 0.09]:
				var anc := Node3D.new()
				anc.position = Vector3(off_x, 0.36, -0.19)
				p_torso.add_child(anc)
				scarf_anchors.append(anc)
				_scarf_chains.append([])
				_scarf_widths.append(Vector2(0.056, 0.008))
		_: # wide_scarf
			var a0 := Node3D.new(); a0.position = Vector3(0.0, 0.44, -0.18); p_torso.add_child(a0)
			scarf_anchors.append(a0)
			_scarf_chains.append([])
			_scarf_widths.append(Vector2(0.125, 0.022))

func _build_straw_dummy_rig() -> void:
	rig_root = Node3D.new()
	rig_root.name = "NinjaRig"
	add_child(rig_root)

	pelvis = Node3D.new()
	pelvis.position = Vector3(0.0, 0.78, 0.0)
	rig_root.add_child(pelvis)
	_base_pelvis_y = 0.78

	torso = Node3D.new()
	torso.position = Vector3(0.0, 0.10, 0.0)
	pelvis.add_child(torso)

	head = Node3D.new()
	head.position = Vector3(0.0, 0.62, 0.0)
	torso.add_child(head)

	left_arm = Node3D.new(); left_arm.position = Vector3(-0.32, 0.34, 0.0); torso.add_child(left_arm)
	right_arm = Node3D.new(); right_arm.position = Vector3(0.32, 0.34, 0.0); torso.add_child(right_arm)
	left_leg = Node3D.new(); left_leg.position = Vector3(-0.12, -0.05, 0.0); pelvis.add_child(left_leg)
	right_leg = Node3D.new(); right_leg.position = Vector3(0.12, -0.05, 0.0); pelvis.add_child(right_leg)
	katana_pivot = Node3D.new(); right_arm.add_child(katana_pivot)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.28, 0.18, 0.11, 1.0)
	wood_mat.roughness = 0.82
	var straw_mat := StandardMaterial3D.new()
	straw_mat.albedo_color = Color(0.76, 0.63, 0.34, 1.0)
	straw_mat.roughness = 0.90
	var rope_mat := StandardMaterial3D.new()
	rope_mat.albedo_color = Color(0.36, 0.25, 0.14, 1.0)
	rope_mat.roughness = 0.88
	var bullseye_red := StandardMaterial3D.new()
	bullseye_red.albedo_color = Color(0.84, 0.18, 0.14, 1.0)
	bullseye_red.emission_enabled = true
	bullseye_red.emission = Color(0.85, 0.20, 0.14)
	bullseye_red.emission_energy_multiplier = 0.45
	bullseye_red.roughness = 0.45
	var bullseye_white := StandardMaterial3D.new()
	bullseye_white.albedo_color = Color(0.92, 0.88, 0.78, 1.0)
	bullseye_white.roughness = 0.60

	# Wooden cross-base stand & central pole
	var b1 := MeshInstance3D.new(); var bm1 := BoxMesh.new(); bm1.size = Vector3(0.68, 0.08, 0.14); b1.mesh = bm1; b1.position = Vector3(0.0, 0.04, 0.0); b1.material_override = wood_mat; rig_root.add_child(b1)
	var b2 := MeshInstance3D.new(); var bm2 := BoxMesh.new(); bm2.size = Vector3(0.14, 0.08, 0.68); b2.mesh = bm2; b2.position = Vector3(0.0, 0.04, 0.0); b2.material_override = wood_mat; rig_root.add_child(b2)
	var pole := MeshInstance3D.new(); var pm := CylinderMesh.new(); pm.top_radius = 0.055; pm.bottom_radius = 0.065; pm.height = 1.65; pole.mesh = pm; pole.position = Vector3(0.0, 0.82, 0.0); pole.material_override = wood_mat; rig_root.add_child(pole)

	# Woven golden straw torso bundle + braided rope bands
	var body := MeshInstance3D.new(); var cym := CylinderMesh.new(); cym.top_radius = 0.23; cym.bottom_radius = 0.26; cym.height = 0.72; cym.radial_segments = 14; body.mesh = cym; body.position = Vector3(0.0, 0.18, 0.0); body.material_override = straw_mat; torso.add_child(body)
	for ry: float in [-0.04, 0.18, 0.40]:
		var rope := MeshInstance3D.new(); var rm := TorusMesh.new(); rm.inner_radius = 0.22; rm.outer_radius = 0.265; rope.mesh = rm; rope.position = Vector3(0.0, ry, 0.0); rope.material_override = rope_mat; torso.add_child(rope)

	# Bamboo crossbar arms
	var crossbar := MeshInstance3D.new(); var cbm := CylinderMesh.new(); cbm.top_radius = 0.045; cbm.bottom_radius = 0.045; cbm.height = 0.92; crossbar.mesh = cbm; crossbar.position = Vector3(0.0, 0.34, 0.0); crossbar.rotation_degrees.z = 90.0; crossbar.material_override = wood_mat; torso.add_child(crossbar)

	# Front & Back crimson bullseye target rings on chest!
	for z_s: float in [-1.0, 1.0]:
		var w_disc := MeshInstance3D.new(); var wdm := CylinderMesh.new(); wdm.top_radius = 0.16; wdm.bottom_radius = 0.16; wdm.height = 0.025; w_disc.mesh = wdm; w_disc.position = Vector3(0.0, 0.22, z_s * 0.245); w_disc.rotation_degrees.x = 90.0; w_disc.material_override = bullseye_white; torso.add_child(w_disc)
		var r_disc := MeshInstance3D.new(); var rdm := CylinderMesh.new(); rdm.top_radius = 0.085; rdm.bottom_radius = 0.085; rdm.height = 0.032; r_disc.mesh = rdm; r_disc.position = Vector3(0.0, 0.22, z_s * 0.25); r_disc.rotation_degrees.x = 90.0; r_disc.material_override = bullseye_red; torso.add_child(r_disc)

	# Straw wrapped head + crimson training headband
	var hd := MeshInstance3D.new(); var hdm := SphereMesh.new(); hdm.radius = 0.16; hdm.height = 0.34; hd.mesh = hdm; hd.position = Vector3(0.0, 0.12, 0.0); hd.material_override = straw_mat; head.add_child(hd)
	var hb := MeshInstance3D.new(); var hbm := TorusMesh.new(); hbm.inner_radius = 0.145; hbm.outer_radius = 0.175; hb.mesh = hbm; hb.position = Vector3(0.0, 0.16, 0.0); hb.material_override = bullseye_red; head.add_child(hb)

func _build_combat_indicators() -> void:
	# 1. Stylized Dark Sumi-e Faction Contact Shadow Blob (deep ink center + faction-colored feathered ink aura!)
	shadow_blob_mesh = null
	shadow_blob_mat = null
	if not is_dummy_visual and ResourceLoader.exists("res://shaders/sumie_shadow_blob.gdshader"):
		shadow_blob_mesh = MeshInstance3D.new()
		shadow_blob_mesh.name = "FactionInkShadow"
		var pm := PlaneMesh.new()
		var blob_sz: float = 1.72 if faction_visuals_enabled else 1.24
		pm.size = Vector2(blob_sz, blob_sz)
		shadow_blob_mesh.mesh = pm
		shadow_blob_mesh.position = Vector3(0.0, 0.014, 0.0)
		shadow_blob_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow_blob_mat = ShaderMaterial.new()
		shadow_blob_mat.shader = load("res://shaders/sumie_shadow_blob.gdshader")
		var sh_col: Color = _resolved_faction_colors.get("shadow_tint", accent_color)
		if _team_ring_override.a > 0.01:
			sh_col = _team_ring_override
		var sh_str: float = float(_resolved_faction_colors.get("shadow_tint_strength", 0.35))
		if _team_ring_override.a > 0.01:
			sh_str = 0.80
		shadow_blob_mat.set_shader_parameter("faction_tint_color", sh_col)
		shadow_blob_mat.set_shader_parameter("tint_strength", sh_str)
		shadow_blob_mat.set_shader_parameter("overall_alpha", 0.88 if faction_visuals_enabled else 0.62)
		shadow_blob_mat.set_shader_parameter("is_player_glow", 1.0 if (is_local_player and faction_visuals_enabled) else 0.0)
		shadow_blob_mesh.material_override = shadow_blob_mat
		add_child(shadow_blob_mesh)

	ground_ring = MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.405; rt.outer_radius = 0.456 if faction_visuals_enabled else 0.448; rt.rings = 32; rt.ring_segments = 8
	ground_ring.mesh = rt
	ground_ring.position = Vector3(0.0, 0.028, 0.0)
	ground_ring.scale = Vector3(1.0, 0.22, 1.0)
	var ring_mat := StandardMaterial3D.new()
	var r_col: Color = _team_ring_override if _team_ring_override.a > 0.01 else accent_color
	ring_mat.albedo_color = Color(r_col.r, r_col.g, r_col.b, 0.90 if faction_visuals_enabled else 0.84)
	ring_mat.emission_enabled = true
	ring_mat.emission = r_col
	ring_mat.emission_energy_multiplier = 1.45 if (faction_visuals_enabled or _team_ring_override.a > 0.01) else 0.72
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground_ring.material_override = ring_mat
	ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_ring)

	# 2. Local Player P1 Golden Outer Anchor Ring (instant self-location in 6-ninja chaos!)
	player_crown_ring = null
	if is_local_player and faction_visuals_enabled and not is_dummy_visual:
		player_crown_ring = MeshInstance3D.new()
		player_crown_ring.name = "PlayerCrownRing"
		var prt := TorusMesh.new()
		prt.inner_radius = 0.505; prt.outer_radius = 0.545; prt.rings = 36; prt.ring_segments = 8
		player_crown_ring.mesh = prt
		player_crown_ring.position = Vector3(0.0, 0.032, 0.0)
		player_crown_ring.scale = Vector3(1.0, 0.22, 1.0)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(1.0, 0.92, 0.58, 0.92)
		pmat.emission_enabled = true
		pmat.emission = Color(1.0, 0.88, 0.45)
		pmat.emission_energy_multiplier = 1.85
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		player_crown_ring.material_override = pmat
		player_crown_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(player_crown_ring)

	# 3. Shape-coded Enemy Cardinal Spike Markers (colorblind-friendly distinction vs smooth ally rings!)
	enemy_spike_ring = null
	var is_hostile_marker: bool = faction_visuals_enabled and not is_local_player and not is_dummy_visual and (team_id == 0 or team_id != _player_team_id_ref)
	if is_hostile_marker:
		enemy_spike_ring = Node3D.new()
		enemy_spike_ring.name = "EnemySpikeMarkers"
		enemy_spike_ring.position = Vector3(0.0, 0.030, 0.0)
		for k in range(4):
			var ang: float = float(k) * (PI * 0.5) + PI * 0.25
			var barb := _add_taper_mesh(enemy_spike_ring, Vector3(sin(ang) * 0.54, 0.0, cos(ang) * 0.54), 0.008, 0.078, 0.16, ring_mat)
			barb.rotation = Vector3(PI * 0.5, ang, 0.0)
			barb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(enemy_spike_ring)

	speaking_ring = MeshInstance3D.new()
	var spt := TorusMesh.new()
	spt.inner_radius = 0.64; spt.outer_radius = 0.74; spt.rings = 36; spt.ring_segments = 8
	speaking_ring.mesh = spt
	speaking_ring.position = Vector3(0.0, 0.042, 0.0)
	speaking_ring.scale = Vector3(1.0, 0.22, 1.0)
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(1.0, 0.90, 0.48, 0.88)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(1.0, 0.86, 0.38)
	sp_mat.emission_energy_multiplier = 2.6
	sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	speaking_ring.material_override = sp_mat
	speaking_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	speaking_ring.visible = false
	add_child(speaking_ring)

	_item_cfg = ArenaItemConfig.load_default()
	buff_aura_ring = MeshInstance3D.new()
	var brt := TorusMesh.new()
	brt.inner_radius = 0.62; brt.outer_radius = 0.70; brt.rings = 32; brt.ring_segments = 8
	buff_aura_ring.mesh = brt
	buff_aura_ring.position = Vector3(0.0, 0.07, 0.0)
	buff_aura_ring.scale = Vector3(1.0, 0.22, 1.0)
	buff_aura_mat = StandardMaterial3D.new()
	buff_aura_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.82)
	buff_aura_mat.emission_enabled = true
	buff_aura_mat.emission = Color(1.0, 0.85, 0.35)
	buff_aura_mat.emission_energy_multiplier = 2.4
	buff_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	buff_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	buff_aura_ring.material_override = buff_aura_mat
	buff_aura_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	buff_aura_ring.visible = false
	add_child(buff_aura_ring)

	charge_ring = MeshInstance3D.new()
	var crt := TorusMesh.new()
	crt.inner_radius = 0.50; crt.outer_radius = 0.60; crt.rings = 32; crt.ring_segments = 8
	charge_ring.mesh = crt
	charge_ring.position = Vector3(0.0, 0.05, 0.0)
	charge_ring.scale = Vector3(0.4, 0.22, 0.4)
	charge_ring_mat = StandardMaterial3D.new()
	charge_ring_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.85)
	charge_ring_mat.emission_enabled = true
	charge_ring_mat.emission = Color(1.0, 0.85, 0.36)
	charge_ring_mat.emission_energy_multiplier = 2.4
	charge_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	charge_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	charge_ring.material_override = charge_ring_mat
	charge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	charge_ring.visible = false
	add_child(charge_ring)

	facing_chevron = _add_taper_mesh(self, Vector3(0.0, 0.036, 0.54), 0.01, 0.11, 0.19, ring_mat)
	facing_chevron.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	facing_chevron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	guard_arc_mesh = MeshInstance3D.new()
	if not _shared_ind_meshes.has("guard_90"):
		_shared_ind_meshes["guard_90"] = _create_sector_arc_mesh(0.58, 0.80, 90.0, 20)
		_shared_ind_meshes["guard_130"] = _create_sector_arc_mesh(0.58, 0.86, 130.0, 28)
		_shared_ind_meshes["guard_45"] = _create_sector_arc_mesh(0.62, 0.92, 45.0, 14)
		_shared_ind_meshes["guard_150"] = _create_sector_arc_mesh(0.58, 0.84, 150.0, 32)
		_shared_ind_meshes["slash_100"] = _create_sector_arc_mesh(0.45, 1.90, 100.0, 28)
		_shared_ind_meshes["slash_155"] = _create_sector_arc_mesh(0.42, 1.75, 155.0, 36)
		_shared_ind_meshes["slash_thrust"] = _create_thrust_spear_mesh(0.35, 2.65, 0.70)
		_shared_ind_meshes["slash_360"] = _create_sector_arc_mesh(0.45, 2.20, 360.0, 48)
	_guard_arc_mesh_90 = _shared_ind_meshes["guard_90"] as ArrayMesh
	_guard_arc_mesh_130 = _shared_ind_meshes["guard_130"] as ArrayMesh
	guard_arc_mesh.mesh = _guard_arc_mesh_90
	guard_arc_mesh.position = Vector3(0.0, 0.95, 0.0)
	guard_arc_mat = StandardMaterial3D.new()
	guard_arc_mat.albedo_color = Color(0.95, 0.88, 0.62, 0.72)
	guard_arc_mat.emission_enabled = true
	guard_arc_mat.emission = Color(0.98, 0.85, 0.48)
	guard_arc_mat.emission_energy_multiplier = 1.8
	guard_arc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guard_arc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	guard_arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guard_arc_mesh.material_override = guard_arc_mat
	guard_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	guard_arc_mesh.visible = false
	add_child(guard_arc_mesh)

	slash_arc_mesh = MeshInstance3D.new()
	slash_arc_mesh.mesh = _shared_ind_meshes["slash_100"] as ArrayMesh
	slash_arc_mesh.position = Vector3(0.0, 1.0, 0.0)
	if _cached_slash_shader != null and ResourceLoader.exists("res://assets/textures/ink_slash_tex.png"):
		var s_mat2 := ShaderMaterial.new()
		s_mat2.shader = _cached_slash_shader
		s_mat2.set_shader_parameter("slash_tex", _load_char_tex("res://assets/textures/ink_slash_tex.png"))
		s_mat2.set_shader_parameter("core_color", Color(0.98, 0.96, 0.90, 1.0))
		s_mat2.set_shader_parameter("edge_color", Color(accent_color.r, accent_color.g, accent_color.b, 1.0))
		s_mat2.set_shader_parameter("sweep_progress", 0.5)
		slash_arc_mat = s_mat2
	else:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.95, 0.94, 0.88, 0.90)
		fallback.emission_enabled = true
		fallback.emission = accent_color
		fallback.emission_energy_multiplier = 2.4
		fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
		fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		slash_arc_mat = fallback
	slash_arc_mesh.material_override = slash_arc_mat
	slash_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash_arc_mesh.visible = false
	add_child(slash_arc_mesh)

	var bar_root := Node3D.new()
	bar_root.name = "StaminaBarWorld"
	bar_root.position = Vector3(0.0, 0.055, 0.72)
	add_child(bar_root)

	stamina_bar_bg = MeshInstance3D.new()
	var bgm := BoxMesh.new(); bgm.size = Vector3(0.90, 0.02, 0.10)
	stamina_bar_bg.mesh = bgm
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.08, 0.10, 0.82)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stamina_bar_bg.material_override = bg_mat
	stamina_bar_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(stamina_bar_bg)

	stamina_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.84, 0.03, 0.068)
	stamina_bar_fill.mesh = fm
	stamina_fill_mat = StandardMaterial3D.new()
	stamina_fill_mat.albedo_color = Color(0.88, 0.80, 0.50, 0.95)
	stamina_fill_mat.emission_enabled = true
	stamina_fill_mat.emission = Color(0.78, 0.68, 0.38)
	stamina_fill_mat.emission_energy_multiplier = 0.65
	stamina_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stamina_bar_fill.material_override = stamina_fill_mat
	stamina_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar_root.add_child(stamina_bar_fill)

func _rebuild_equipped_weapon_prop() -> void:
	if weapon_prop_root == null:
		return
	for c in weapon_prop_root.get_children():
		c.queue_free()
	if hand_shuriken_root != null:
		for c2 in hand_shuriken_root.get_children():
			c2.queue_free()

	var wdef: WeaponDefinition = WeaponDefinition.create_default(equipped_weapon_id)
	var wcol: Color = wdef.accent_color

	var has_prop: bool = (skin_def != null and skin_def.back_prop_style != &"none")
	var back_sc: float = (0.72 if has_prop else 1.02) if equipped_weapon_id == &"heavy" else (0.68 if has_prop else 0.86)
	var back_model: Node3D = ShurikenMeshKit.build_weapon_node(equipped_weapon_id, wcol, false, false, back_sc)
	back_model.rotation_degrees = Vector3(90.0, 0.0, 22.0)
	weapon_prop_root.add_child(back_model)

	if hand_shuriken_root != null:
		var hand_model: Node3D = ShurikenMeshKit.build_weapon_node(equipped_weapon_id, wcol, false, false, 0.72)
		hand_shuriken_root.add_child(hand_model)

func _process(delta: float) -> void:
	if not is_inside_tree():
		return
	_animate_back_props(delta)
	var was_synced: bool = _synced_this_frame
	_synced_this_frame = false
	if not was_synced:
		if not _using_custom_rig and pelvis != null and torso != null:
			# Alive subtle breathing pose on Menu / Prep Stage Diorama!
			_walk_phase += delta * 2.1
			var breath: float = sin(_walk_phase + float(actor_id) * 1.1) * 0.018
			pelvis.position.y = _base_pelvis_y + breath
			torso.rotation = Vector3(0.06, -0.10, 0.0)
			left_arm.rotation = Vector3(-0.36, 0.18, 0.18)
			right_arm.rotation = Vector3(-0.30, -0.22, -0.14)
			katana_pivot.rotation = Vector3(-0.18, -0.25, 0.18)
		if not scarf_anchors.is_empty() and _scarf_mesh != null:
			_update_dynamic_scarf(delta, 0.85)

func _animate_back_props(_delta: float) -> void:
	if _animated_prop_nodes.is_empty() or skin_def == null:
		return
	var t: float = Time.get_ticks_msec() * 0.001 + float(actor_id) * 0.7
	match skin_def.back_prop_style:
		&"spirit_orbs", &"talisman_halo":
			var n: Node3D = _animated_prop_nodes[0]
			if is_instance_valid(n):
				n.position.y = 0.24 + sin(t * 2.2) * 0.032
				n.rotation.z = sin(t * 1.1) * 0.12
		&"raijin_drums", &"iron_halo":
			var n2: Node3D = _animated_prop_nodes[0]
			if is_instance_valid(n2):
				n2.rotation.z = t * 0.35 if skin_def.back_prop_style == &"raijin_drums" else sin(t * 1.6) * 0.08
		&"tengu_wings":
			if _animated_prop_nodes.size() >= 2:
				var flap: float = sin(t * 2.4) * 0.08
				if is_instance_valid(_animated_prop_nodes[0]):
					_animated_prop_nodes[0].rotation.y = flap
				if is_instance_valid(_animated_prop_nodes[1]):
					_animated_prop_nodes[1].rotation.y = -flap
		&"lantern_staff":
			var ln: Node3D = _animated_prop_nodes[0]
			if is_instance_valid(ln):
				ln.rotation.z = sin(t * 2.6) * 0.14
				ln.rotation.x = cos(t * 1.9) * 0.08

func trigger_emote(emote_id: StringName, duration: float = 1.25) -> void:
	_emote_kind = emote_id
	_emote_total = maxf(0.25, duration)
	_emote_timer = _emote_total

func trigger_guard_impact(is_parry: bool) -> void:
	_guard_impact_is_parry = is_parry
	_guard_impact_timer = 0.19 if is_parry else 0.14

func set_speaking_highlight(active: bool) -> void:
	if speaking_ring != null:
		speaking_ring.visible = active
		if active:
			var p: float = 0.96 + 0.09 * sin(Time.get_ticks_msec() * 0.008)
			speaking_ring.scale = Vector3(p, 0.22, p)

func sync_from_controller(ctrl: NinjaController, current_tick: int, delta: float, interp_alpha: float = 1.0) -> void:
	if ctrl == null or rig_root == null:
		return
	_synced_this_frame = true

	var a_i: float = clampf(interp_alpha, 0.0, 1.0)
	var vpos: Vector2 = ctrl.prev_pos.lerp(ctrl.pos, a_i)
	var vpos_y: float = lerpf(ctrl.prev_pos_y, ctrl.pos_y, a_i)
	position = Vector3(vpos.x, vpos_y, vpos.y)
	if ctrl.ranged_weapon != null and ctrl.ranged_weapon.weapon_id != equipped_weapon_id:
		set_equipped_weapon(ctrl.ranged_weapon.weapon_id)
	set_gear_visuals(ctrl.has_guard_bracer, ctrl.has_dash_boots, ctrl.has_charge_seal)

	var yaw: float = atan2(ctrl.facing_dir.x, ctrl.facing_dir.y)
	rig_root.rotation.y = yaw
	facing_chevron.rotation.y = yaw
	facing_chevron.position = Vector3(ctrl.facing_dir.x * 0.56, 0.036, ctrl.facing_dir.y * 0.56)
	guard_arc_mesh.rotation.y = yaw
	slash_arc_mesh.rotation.y = atan2(ctrl.locked_attack_dir.x, ctrl.locked_attack_dir.y)

	var stam_ratio: float = clampf(ctrl.stamina / maxf(ctrl.tuning.max_stamina, 1.0), 0.0, 1.0)
	stamina_bar_fill.scale.x = maxf(0.001, stam_ratio)
	stamina_bar_fill.position.x = -0.42 * (1.0 - stam_ratio)
	stamina_bar_fill.visible = ctrl.is_alive() and stam_ratio > 0.005
	stamina_bar_bg.visible = ctrl.is_alive()
	if stam_ratio < 0.22:
		stamina_fill_mat.albedo_color = Color(0.92, 0.28, 0.22, 0.95)
	elif stam_ratio < 0.36:
		stamina_fill_mat.albedo_color = Color(0.94, 0.62, 0.24, 0.95)
	else:
		stamina_fill_mat.albedo_color = Color(0.88, 0.80, 0.50, 0.95)

	var def_mode: CombatTypes.MeleeDeflectMode = ctrl.get_active_melee_deflect_mode(current_tick)
	var in_melee_parry: bool = (def_mode == CombatTypes.MeleeDeflectMode.PARRY or def_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY)
	var in_melee_deflect_drop: bool = (def_mode == CombatTypes.MeleeDeflectMode.DEFLECT_DROP)
	var in_throw_block: bool = ctrl.is_in_throw_block_window(current_tick)
	var show_def_arc: bool = in_melee_parry or in_melee_deflect_drop or in_throw_block or ctrl.state == CombatTypes.ActionState.GUARD
	guard_arc_mesh.visible = show_def_arc
	if show_def_arc:
		var target_arc_mesh: ArrayMesh = _guard_arc_mesh_90
		if def_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY:
			target_arc_mesh = _shared_ind_meshes.get("guard_45", _guard_arc_mesh_90) as ArrayMesh
		elif in_melee_deflect_drop:
			target_arc_mesh = _shared_ind_meshes.get("guard_150", _guard_arc_mesh_130) as ArrayMesh
		elif ctrl.get_effective_guard_arc_deg() > 105.0:
			target_arc_mesh = _guard_arc_mesh_130
		if target_arc_mesh != null and guard_arc_mesh.mesh != target_arc_mesh:
			guard_arc_mesh.mesh = target_arc_mesh
		if _guard_impact_timer > 0.0 and _guard_impact_is_parry:
			guard_arc_mat.albedo_color = Color(1.0, 0.98, 0.86, 0.96)
			guard_arc_mat.emission = Color(1.0, 0.95, 0.68)
			guard_arc_mat.emission_energy_multiplier = 4.6
		elif def_mode == CombatTypes.MeleeDeflectMode.PRECISE_PARRY:
			guard_arc_mat.albedo_color = Color(1.0, 0.96, 0.58, 0.92)
			guard_arc_mat.emission = Color(1.0, 0.88, 0.32)
			guard_arc_mat.emission_energy_multiplier = 4.2
		elif in_melee_parry:
			guard_arc_mat.albedo_color = Color(1.0, 0.95, 0.72, 0.88)
			guard_arc_mat.emission = Color(1.0, 0.90, 0.52)
			guard_arc_mat.emission_energy_multiplier = 3.4
		elif in_melee_deflect_drop:
			guard_arc_mat.albedo_color = Color(0.68, 0.92, 0.98, 0.65)
			guard_arc_mat.emission = Color(0.48, 0.86, 0.96)
			guard_arc_mat.emission_energy_multiplier = 2.0
		else:
			guard_arc_mat.albedo_color = Color(0.75, 0.82, 0.86, 0.45)
			guard_arc_mat.emission = accent_color
			guard_arc_mat.emission_energy_multiplier = 1.0

	var is_melee_active: bool = (
		ctrl.state == CombatTypes.ActionState.ATTACK_ACTIVE
		and ctrl.attack_kind == CombatTypes.AttackKind.MELEE
	)
	slash_arc_mesh.visible = is_melee_active
	if is_melee_active:
		var m_step: MeleeComboStep = ctrl.get_current_melee_step()
		var desired_slash_key: String = "slash_100"
		if m_step.shape == CombatTypes.MeleeShape.THRUST:
			desired_slash_key = "slash_thrust"
		elif m_step.shape == CombatTypes.MeleeShape.RING:
			desired_slash_key = "slash_360"
		elif m_step.arc_deg > 130.0:
			desired_slash_key = "slash_155"
		var desired_slash_mesh: ArrayMesh = _shared_ind_meshes.get(desired_slash_key, null) as ArrayMesh
		if desired_slash_mesh != null and slash_arc_mesh.mesh != desired_slash_mesh:
			slash_arc_mesh.mesh = desired_slash_mesh
		slash_arc_mesh.rotation.z = deg_to_rad(m_step.slash_tilt_deg)
		slash_arc_mesh.position.y = 0.96 if m_step.shape == CombatTypes.MeleeShape.THRUST else 1.02

	if hand_shuriken_root != null:
		var show_hand: bool = ctrl.is_alive() and (ctrl.is_actively_charging() or ctrl.state == CombatTypes.ActionState.ATTACK_WINDUP)
		hand_shuriken_root.visible = show_hand
		if show_hand:
			hand_shuriken_root.rotation.y += delta * 12.0

	if buff_aura_ring != null:
		var has_buff: bool = ctrl.is_alive() and ctrl.active_buff_id != &""
		buff_aura_ring.visible = has_buff
		if has_buff:
			var cfg_i: ArenaItemConfig = _item_cfg if _item_cfg != null else ArenaItemConfig.load_default()
			var bcol: Color = cfg_i.get_item_meta(ctrl.active_buff_id).get("color", Color(1.0, 0.86, 0.35, 1.0))
			var pulse_b: float = 0.94 + 0.10 * sin(Time.get_ticks_msec() * 0.012)
			buff_aura_ring.scale = Vector3(pulse_b, 0.22, pulse_b)
			buff_aura_ring.rotation.y += delta * 2.2
			buff_aura_mat.albedo_color = Color(bcol.r, bcol.g, bcol.b, 0.82)
			buff_aura_mat.emission = bcol
			buff_aura_mat.emission_energy_multiplier = 2.4

	if charge_ring != null:
		var ratio: float = ctrl.get_charge_ratio()
		var show_c: bool = ctrl.is_alive() and (ctrl.is_actively_charging() or ctrl.is_wire_holding) and ratio > 0.05
		charge_ring.visible = show_c
		if show_c:
			var full: bool = ratio >= 0.999
			var ov: float = ctrl.get_charge_overload_ratio() if ctrl.is_charging else 0.0
			if not full:
				var sc: float = lerpf(0.55, 1.32, ratio)
				charge_ring.scale = Vector3(sc, 0.22, sc)
				charge_ring_mat.albedo_color = Color(0.55, 0.88, 0.96, 0.68)
				charge_ring_mat.emission = Color(0.45, 0.86, 0.98)
				charge_ring_mat.emission_energy_multiplier = 1.8
			else:
				var pulse_hz: float = lerpf(0.025, 0.068, ov)
				var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * pulse_hz)
				var sc_full: float = 1.34 + (0.08 + 0.10 * ov) * pulse
				charge_ring.scale = Vector3(sc_full, 0.22, sc_full)
				var base_gold := Color(1.0, 0.94, 0.56, 0.95)
				var hot_red := Color(1.0, 0.26, 0.14, 0.98)
				var mix_t: float = clampf(ov * (0.55 + 0.45 * pulse), 0.0, 1.0)
				var c_now: Color = base_gold.lerp(hot_red, mix_t)
				charge_ring_mat.albedo_color = c_now
				charge_ring_mat.emission = Color(c_now.r, c_now.g, c_now.b)
				charge_ring_mat.emission_energy_multiplier = lerpf(3.4, 5.2, mix_t)

	if is_melee_active and slash_arc_mat is ShaderMaterial:
		var m_step_sh: MeleeComboStep = ctrl.get_current_melee_step()
		var span: float = maxf(1.0, float(ctrl.state_end_tick - ctrl.state_start_tick))
		var prog: float = clampf(float(current_tick - ctrl.state_start_tick) / span, 0.0, 1.0)
		var eff_prog: float = (1.0 - prog) if m_step_sh.slash_reverse_sweep else prog
		var sm := slash_arc_mat as ShaderMaterial
		sm.set_shader_parameter("sweep_progress", eff_prog)
		sm.set_shader_parameter("core_color", m_step_sh.slash_tint)
		var edge_c: Color = Color(0.95, 0.16, 0.12, 1.0) if ctrl.melee_combo_step == 3 else Color(accent_color.r, accent_color.g, accent_color.b, 1.0)
		sm.set_shader_parameter("edge_color", edge_c)

	if ctrl.state == CombatTypes.ActionState.DEAD:
		if _last_state != CombatTypes.ActionState.DEAD:
			_death_progress = 0.0
		_death_progress = minf(1.0, _death_progress + delta * 4.5)
	else:
		_death_progress = 0.0
	_last_state = ctrl.state

	var alive_vis: bool = ctrl.is_alive()
	var fp_hide: bool = _first_person_hidden
	if ground_ring != null:
		ground_ring.visible = alive_vis and not fp_hide
	if facing_chevron != null:
		facing_chevron.visible = alive_vis and not fp_hide and stamina_bar_bg != null and stamina_bar_bg.visible
	if player_crown_ring != null:
		player_crown_ring.visible = alive_vis and not fp_hide
	if enemy_spike_ring != null:
		enemy_spike_ring.visible = alive_vis and not fp_hide
		if alive_vis and not fp_hide:
			enemy_spike_ring.rotation.y += delta * 0.45
	if fp_hide:
		if stamina_bar_bg != null: stamina_bar_bg.visible = false
		if stamina_bar_fill != null: stamina_bar_fill.visible = false
		if charge_ring != null: charge_ring.visible = false
		if guard_arc_mesh != null: guard_arc_mesh.visible = false
		if buff_aura_ring != null: buff_aura_ring.visible = false
	if shadow_blob_mat != null:
		var alive_i: int = 1 if alive_vis else 0
		if alive_i != _last_shadow_alive:
			_last_shadow_alive = alive_i
			shadow_blob_mat.set_shader_parameter("overall_alpha", (0.88 if faction_visuals_enabled else 0.62) if alive_vis else 0.24)

	if not _using_custom_rig:
		_animate_pose(ctrl, current_tick, delta)
	if is_local_player and not _first_person_hidden:
		var in_melee_swing: bool = (ctrl.attack_kind == CombatTypes.AttackKind.MELEE and ctrl.state in [CombatTypes.ActionState.ATTACK_WINDUP, CombatTypes.ActionState.ATTACK_ACTIVE])
		var show_katana_ready: bool = holding_katana_stance or in_melee_swing or ctrl.is_melee_charging
		if hand_shuriken_root != null:
			hand_shuriken_root.visible = (not show_katana_ready) and ctrl.ammo > 0 and ctrl.is_alive()
		if katana_pivot != null and not in_melee_swing and not ctrl.is_melee_charging:
			katana_pivot.visible = show_katana_ready
	_update_dynamic_scarf(delta, ctrl.velocity.length())

func _animate_pose(ctrl: NinjaController, current_tick: int, delta: float) -> void:
	if pelvis == null or torso == null:
		return
	var speed: float = ctrl.velocity.length()
	if speed > 0.2 and ctrl.is_alive():
		_walk_phase += delta * (speed * 2.1)
	else:
		_walk_phase += delta * 2.2

	rig_root.position = Vector3.ZERO
	rig_root.rotation.x = 0.0
	rig_root.rotation.z = 0.0
	pelvis.position = Vector3(0.0, _base_pelvis_y, 0.0)
	pelvis.rotation = Vector3.ZERO
	torso.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	left_arm.rotation = Vector3(0.22, 0.0, 0.14)
	right_arm.rotation = Vector3(0.28, -0.15, -0.14)
	left_leg.rotation = Vector3.ZERO
	right_leg.rotation = Vector3.ZERO
	katana_pivot.rotation = Vector3.ZERO

	var state_span: float = maxf(1.0, float(ctrl.state_end_tick - ctrl.state_start_tick))
	var state_t: float = clampf(float(current_tick - ctrl.state_start_tick) / state_span, 0.0, 1.0)

	if _guard_impact_timer > 0.0:
		_guard_impact_timer = maxf(0.0, _guard_impact_timer - delta)

	match ctrl.state:
		CombatTypes.ActionState.FREE:
			if ctrl.is_actively_charging():
				var cr: float = ctrl.get_charge_ratio()
				var ov_t: float = ctrl.get_charge_overload_ratio()
				var tremor: float = sin(Time.get_ticks_msec() * 0.08) * 0.08 * ov_t
				pelvis.position.y = _base_pelvis_y - 0.06
				torso.rotation = Vector3(0.14, lerpf(-0.15, -0.78, cr) + tremor, 0.0)
				right_arm.rotation = Vector3(lerpf(-0.4, -1.55, cr) + tremor, lerpf(-0.2, -0.95, cr), -0.55)
				left_arm.rotation = Vector3(-0.95, 0.35, 0.2)
			elif speed > 0.25:
				var stride: float = sin(_walk_phase) * (0.72 if ctrl.is_sprinting else 0.48)
				var strafe_lean: float = clampf(-ctrl.move_dir_local.x * 0.14, -0.18, 0.18)
				var fwd_lean: float = 0.36 if ctrl.is_sprinting else clampf(ctrl.move_dir_local.y * 0.15, -0.12, 0.20)
				pelvis.position.y = (_base_pelvis_y - 0.10 if ctrl.is_sprinting else _base_pelvis_y - 0.02) + absf(cos(_walk_phase)) * 0.05
				torso.rotation = Vector3(fwd_lean, sin(_walk_phase) * 0.08, strafe_lean)
				left_leg.rotation.x = stride
				right_leg.rotation.x = -stride
				left_arm.rotation = Vector3(-stride * 0.65 + (0.5 if ctrl.is_sprinting else 0.15), 0.0, 0.18)
				right_arm.rotation = Vector3((0.85 if ctrl.is_sprinting else stride * 0.45 + 0.25), -0.1, -0.22)
			else:
				var breath: float = sin(_walk_phase) * 0.02
				pelvis.position.y = _base_pelvis_y - 0.02 + breath
				torso.rotation = Vector3(0.08, -0.12, 0.0)
				left_leg.rotation = Vector3(-0.12, 0.0, -0.06)
				right_leg.rotation = Vector3(0.14, 0.0, 0.06)
				left_arm.rotation = Vector3(-0.45, 0.2, 0.2)
				right_arm.rotation = Vector3(-0.35, -0.25, -0.15)
				katana_pivot.rotation = Vector3(-0.2, -0.3, 0.2)
				# Expressive story dialogue emotes (purely presentation-only during idle FREE state!)
				if _emote_timer > 0.0:
					_emote_timer = maxf(0.0, _emote_timer - delta)
					var et: float = 1.0 - (_emote_timer / maxf(0.01, _emote_total))
					var w_env: float = sin(clampf(et, 0.0, 1.0) * PI)
					match _emote_kind:
						&"bow":
							torso.rotation.x += 0.44 * w_env
							head.rotation.x += 0.22 * w_env
							left_arm.rotation = left_arm.rotation.lerp(Vector3(-0.85, 0.55, 0.35), w_env)
							right_arm.rotation = right_arm.rotation.lerp(Vector3(-0.85, -0.55, -0.35), w_env)
						&"point":
							torso.rotation.y += 0.28 * w_env
							right_arm.rotation = right_arm.rotation.lerp(Vector3(-1.35, -0.12, -0.10), w_env)
							head.rotation.y -= 0.14 * w_env
						&"laugh":
							var bob_l: float = sin(et * TAU * 3.5) * 0.14 * w_env
							pelvis.position.y += absf(bob_l) * 0.35
							torso.rotation.x -= 0.18 * w_env + bob_l * 0.5
							head.rotation.x -= 0.26 * w_env
							left_arm.rotation.z += 0.25 * w_env
							right_arm.rotation.z -= 0.25 * w_env
						&"ready":
							pelvis.position.y -= 0.09 * w_env
							torso.rotation = torso.rotation.lerp(Vector3(0.22, -0.38, 0.0), w_env)
							right_arm.rotation = right_arm.rotation.lerp(Vector3(-1.05, -0.55, -0.35), w_env)
							left_arm.rotation = left_arm.rotation.lerp(Vector3(-0.78, 0.42, 0.28), w_env)

		CombatTypes.ActionState.ATTACK_WINDUP:
			if ctrl.attack_kind == CombatTypes.AttackKind.MELEE:
				match ctrl.melee_combo_step:
					0: # Step 1: 拔刀斜斩 — 右肩高举蓄势
						pelvis.position.y = _base_pelvis_y - 0.05 * state_t
						torso.rotation = Vector3(0.12, lerpf(0.0, -0.72, state_t), 0.10)
						right_arm.rotation = Vector3(lerpf(-0.4, -2.25, state_t), -0.35, -0.52)
						left_arm.rotation = Vector3(-0.75, 0.45, 0.25)
						katana_pivot.rotation = Vector3(-0.55, 0.0, -0.35)
					1: # Step 2: 反手横薙 — 左低位反手拉弓蓄势
						pelvis.position.y = _base_pelvis_y - 0.09 * state_t
						torso.rotation = Vector3(0.18, lerpf(0.55, 0.98, state_t), -0.14)
						right_arm.rotation = Vector3(-1.05, lerpf(0.45, 1.15, state_t), 0.55)
						left_arm.rotation = Vector3(-0.55, -0.65, 0.45)
						katana_pivot.rotation = Vector3(0.25, 0.35, -1.15)
						left_leg.rotation = Vector3(0.26, 0.0, -0.10)
						right_leg.rotation = Vector3(-0.22, 0.0, 0.10)
					2: # Step 3: 疾风突刺 — 压低重心双手收腰蓄刺
						pelvis.position.y = _base_pelvis_y - 0.16 * state_t
						torso.rotation = Vector3(lerpf(0.15, 0.44, state_t), -0.38 * state_t, 0.0)
						right_arm.rotation = Vector3(lerpf(-0.4, 0.55, state_t), -0.25, -0.18)
						left_arm.rotation = Vector3(-0.85, 0.55, 0.15)
						katana_pivot.rotation = Vector3(1.15, 0.0, 0.0)
						left_leg.rotation = Vector3(-0.45 * state_t, 0.0, 0.0)
						right_leg.rotation = Vector3(0.48 * state_t, 0.0, 0.0)
					_: # Step 4: 残月回旋斩 — 明显深蹲收刀蓄劲（清晰破绽预告）
						pelvis.position.y = _base_pelvis_y - 0.22 * state_t
						torso.rotation = Vector3(0.32 * state_t, lerpf(0.0, -1.25, state_t), 0.16 * state_t)
						right_arm.rotation = Vector3(-1.65, -0.95 * state_t, -0.85)
						left_arm.rotation = Vector3(-1.10, 0.70, 0.40)
						katana_pivot.rotation = Vector3(-0.25, 0.0, -0.90)
						left_leg.rotation = Vector3(-0.32 * state_t, 0.0, -0.14)
						right_leg.rotation = Vector3(0.35 * state_t, 0.0, 0.14)
			else:
				torso.rotation = Vector3(0.10, lerpf(0.0, -0.75, state_t), 0.0)
				right_arm.rotation = Vector3(-1.35, -0.85, -0.55)
				left_arm.rotation = Vector3(-0.95, 0.35, 0.2)

		CombatTypes.ActionState.ATTACK_ACTIVE:
			if ctrl.attack_kind == CombatTypes.AttackKind.MELEE:
				match ctrl.melee_combo_step:
					0: # Step 1: 右上→左下斜斩
						var sweep0: float = lerpf(-0.85, 0.95, state_t)
						pelvis.position.y = _base_pelvis_y - 0.08
						torso.rotation = Vector3(0.24, sweep0, -0.10)
						right_arm.rotation = Vector3(lerpf(-1.85, -0.65, state_t), sweep0 * 0.9, -0.65)
						katana_pivot.rotation = Vector3(0.15, 0.0, 1.25)
						left_arm.rotation = Vector3(0.35, 0.2, 0.4)
					1: # Step 2: 左下→右上反手大横扫
						var sweep1: float = lerpf(1.12, -1.15, state_t)
						pelvis.position.y = _base_pelvis_y - 0.11
						torso.rotation = Vector3(0.20, sweep1, 0.12)
						right_arm.rotation = Vector3(lerpf(-0.85, -1.55, state_t), sweep1 * 0.95, 0.72)
						katana_pivot.rotation = Vector3(0.10, 0.0, -1.35)
						left_arm.rotation = Vector3(0.45, -0.35, 0.55)
						left_leg.rotation = Vector3(-0.30, 0.0, -0.12)
						right_leg.rotation = Vector3(0.32, 0.0, 0.12)
					2: # Step 3: 疾风突刺 — 身体前扑笔直穿刺
						var thrust_ext: float = sin(minf(1.0, state_t * 1.4) * PI * 0.5)
						pelvis.position.y = _base_pelvis_y - 0.19
						torso.rotation = Vector3(0.52, 0.18 * thrust_ext, 0.0)
						right_arm.rotation = Vector3(lerpf(-0.2, -1.58, thrust_ext), 0.08, -0.05)
						left_arm.rotation = Vector3(0.75 * thrust_ext, -0.25, 0.45)
						katana_pivot.rotation = Vector3(1.52, 0.0, 0.0)
						left_leg.rotation = Vector3(-0.62, 0.0, 0.0)
						right_leg.rotation = Vector3(0.68, 0.0, 0.0)
					_: # Step 4: 残月回旋斩 — 全身 360° 旋身大回环！
						pelvis.position.y = _base_pelvis_y - 0.14
						rig_root.rotation.y += state_t * TAU
						torso.rotation = Vector3(0.28, 0.45, -0.18)
						right_arm.rotation = Vector3(-1.35, 0.65, -1.15)
						left_arm.rotation = Vector3(-0.65, -0.85, 0.85)
						katana_pivot.rotation = Vector3(0.05, 0.0, 1.48)
						left_leg.rotation = Vector3(0.35, 0.0, -0.18)
						right_leg.rotation = Vector3(-0.35, 0.0, 0.18)
			else:
				torso.rotation = Vector3(0.22, 0.55, 0.0)
				right_arm.rotation = Vector3(-1.45, 0.55, -0.15)
				left_arm.rotation = Vector3(0.45, -0.2, 0.35)

		CombatTypes.ActionState.ATTACK_RECOVERY:
			var rec: float = 1.0 - state_t
			if ctrl.attack_kind == CombatTypes.AttackKind.MELEE:
				match ctrl.melee_combo_step:
					0:
						torso.rotation = Vector3(0.18 * rec, 0.78 * rec, 0.0)
						right_arm.rotation = Vector3(lerpf(-0.35, -1.1, rec), 0.7 * rec, -0.35 * rec)
						katana_pivot.rotation = Vector3(0.1, 0.0, 0.9 * rec)
					1:
						torso.rotation = Vector3(0.16 * rec, -0.88 * rec, 0.08 * rec)
						right_arm.rotation = Vector3(lerpf(-0.35, -1.35, rec), -0.82 * rec, 0.45 * rec)
						katana_pivot.rotation = Vector3(0.08, 0.0, -0.95 * rec)
					2:
						pelvis.position.y = _base_pelvis_y - 0.14 * rec
						torso.rotation = Vector3(0.38 * rec, 0.15 * rec, 0.0)
						right_arm.rotation = Vector3(lerpf(-0.35, -1.45, rec), 0.10 * rec, -0.08 * rec)
						katana_pivot.rotation = Vector3(1.20 * rec, 0.0, 0.0)
					_:
						pelvis.position.y = _base_pelvis_y - 0.18 * rec
						torso.rotation = Vector3(0.26 * rec, 0.55 * rec, -0.10 * rec)
						right_arm.rotation = Vector3(lerpf(-0.35, -1.15, rec), 0.55 * rec, -0.75 * rec)
						katana_pivot.rotation = Vector3(0.1, 0.0, 1.15 * rec)
			else:
				torso.rotation = Vector3(0.15 * rec, 0.45 * rec, 0.0)
				right_arm.rotation = Vector3(lerpf(-0.3, -1.2, rec), 0.4 * rec, -0.15)

		CombatTypes.ActionState.GUARD:
			pelvis.position.y = _base_pelvis_y - 0.08
			torso.rotation = Vector3(0.14, -0.25, 0.0)
			left_leg.rotation = Vector3(-0.22, 0.0, -0.08)
			right_leg.rotation = Vector3(0.24, 0.0, 0.08)
			right_arm.rotation = Vector3(-1.15, 0.62, -0.32)
			left_arm.rotation = Vector3(-1.05, -0.45, 0.30)
			katana_pivot.rotation = Vector3(-0.35, 0.25, 0.85)
			if _guard_impact_timer > 0.0:
				if _guard_impact_is_parry:
					var p_env: float = sin(clampf(_guard_impact_timer / 0.19, 0.0, 1.0) * PI)
					torso.rotation.y += 0.72 * p_env
					torso.rotation.x += 0.12 * p_env
					right_arm.rotation = right_arm.rotation.lerp(Vector3(-1.38, -0.58, -0.78), p_env)
					katana_pivot.rotation = katana_pivot.rotation.lerp(Vector3(0.22, -0.35, 1.45), p_env)
				else:
					var b_env: float = sin(clampf(_guard_impact_timer / 0.14, 0.0, 1.0) * PI)
					pelvis.position.y -= 0.05 * b_env
					torso.rotation.x -= 0.22 * b_env
					right_arm.rotation.x -= 0.20 * b_env

		CombatTypes.ActionState.DODGE:
			pelvis.position.y = _base_pelvis_y - 0.26
			torso.rotation = Vector3(0.62, 0.0, 0.0)
			left_leg.rotation = Vector3(0.65, 0.0, 0.0)
			right_leg.rotation = Vector3(-0.55, 0.0, 0.0)
			left_arm.rotation = Vector3(0.85, 0.0, 0.35)
			right_arm.rotation = Vector3(0.95, 0.0, -0.35)

		CombatTypes.ActionState.DODGE_RECOVERY:
			pelvis.position.y = lerpf(_base_pelvis_y - 0.22, _base_pelvis_y - 0.02, state_t)
			torso.rotation = Vector3(lerpf(0.45, 0.10, state_t), 0.0, 0.0)

		CombatTypes.ActionState.STAGGER:
			var recoil: float = sin(state_t * PI)
			pelvis.position.y = _base_pelvis_y - 0.06
			torso.rotation = Vector3(-0.38 * recoil, -0.45 * recoil, 0.22 * recoil)
			head.rotation = Vector3(-0.25 * recoil, 0.0, 0.0)
			right_arm.rotation = Vector3(-0.5, -1.1 * recoil, -0.95 * recoil)
			left_arm.rotation = Vector3(-0.4, 0.7 * recoil, 0.75 * recoil)

		CombatTypes.ActionState.DEAD:
			var d: float = _death_progress
			rig_root.position = Vector3(0.0, lerpf(0.0, 0.16, d), 0.0)
			rig_root.rotation.x = lerpf(0.0, -1.48, d)
			torso.rotation = Vector3(-0.15 * d, 0.25 * d, 0.15 * d)
			left_arm.rotation = Vector3(-0.2, 0.4, 0.9 * d)
			right_arm.rotation = Vector3(-0.2, -0.4, -0.9 * d)

## Updates all dynamic ribbon strands (scarves, capes, long hair, 3 fox tails, ritual ribbons).
func _update_dynamic_scarf(delta: float, move_speed: float) -> void:
	if scarf_anchors.is_empty() or _scarf_mesh == null:
		return
	if crowd_lod_active and _scarf_mesh.get_surface_count() > 0:
		_scarf_dt_accum += delta
		if ((Engine.get_process_frames() + actor_id) & 1) != 0:
			return
		delta = _scarf_dt_accum
		_scarf_dt_accum = 0.0
	var back_dir: Vector3 = (-rig_root.global_transform.basis.z).normalized()
	if back_dir.length_squared() < 0.001:
		back_dir = Vector3(0.0, 0.0, -1.0)
	var right_dir := Vector3(-back_dir.z, 0.0, back_dir.x).normalized()

	var dt_clamped: float = clampf(delta, 0.004, 0.05)
	_scarf_mesh.clear_surfaces()

	var is_hair: bool = (skin_def != null and skin_def.scarf_style == &"long_hair")
	var is_tails: bool = (skin_def != null and skin_def.scarf_style == &"spirit_tails")
	var seg_len: float = 0.115 if is_hair else (0.140 if is_tails else SCARF_SEG_LEN)
	var count: int = scarf_anchors.size()

	for s_idx in range(count):
		var anc: Node3D = scarf_anchors[s_idx]
		if not is_instance_valid(anc):
			continue
		var anchor_w: Vector3 = anc.global_position
		var chain: Array = _scarf_chains[s_idx]
		var w_spec: Vector2 = _scarf_widths[s_idx]

		var spread_sign: float = 0.0
		if count == 2:
			spread_sign = -1.0 if s_idx == 0 else 1.0
		elif count == 3:
			spread_sign = float(s_idx - 1) * 1.15

		if chain.size() != SCARF_NODES or (chain[0] as Vector3).distance_to(anchor_w) > 3.5:
			chain.clear()
			for i in range(SCARF_NODES):
				var off_side: Vector3 = right_dir * (spread_sign * 0.055 * float(i))
				var drop_y: float = -float(i) * (0.075 if is_hair else (0.012 if is_tails else 0.026))
				chain.append(anchor_w + back_dir * (float(i) * seg_len) + off_side + Vector3(0.0, drop_y, 0.0))

		chain[0] = anchor_w
		var phase_off: float = float(s_idx) * 1.7 + float(actor_id) * 1.3
		var t_ms: float = Time.get_ticks_msec() * 0.0054 + phase_off
		var gravity_y: float = -0.58 if is_hair else (0.08 if is_tails else -0.18)
		var wind_dir := (back_dir * (1.20 + move_speed * 0.36) + right_dir * (spread_sign * 0.30) + Vector3(0.42, gravity_y, 0.22)).normalized()
		var side_vec := Vector3(-wind_dir.z, 0.0, wind_dir.x).normalized()

		for i in range(1, SCARF_NODES):
			var frac: float = float(i) / float(SCARF_NODES - 1)
			var flutter_amp: float = 0.032 if is_hair else 0.045
			var flutter: float = sin(t_ms * 1.45 - float(i) * 0.85) * (flutter_amp + frac * 0.115)
			var lift: float = cos(t_ms * 1.10 - float(i) * 0.65) * (0.018 + frac * 0.040)
			var prev_p: Vector3 = chain[i - 1]
			var target_pt: Vector3 = prev_p + wind_dir * seg_len + side_vec * flutter + Vector3(0.0, lift - (0.032 if is_hair else 0.015), 0.0)
			var pt: Vector3 = (chain[i] as Vector3).lerp(target_pt, clampf(dt_clamped * 16.0, 0.0, 0.85))
			var diff: Vector3 = pt - prev_p
			if diff.length_squared() > 0.0001:
				pt = prev_p + diff.normalized() * seg_len
			pt.y = maxf(pt.y, 0.14)
			chain[i] = pt

		_scarf_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(SCARF_NODES):
			var frac: float = float(i) / float(SCARF_NODES - 1)
			var p_local: Vector3 = to_local(chain[i])
			var tangent: Vector3
			if i < SCARF_NODES - 1:
				tangent = (to_local(chain[i + 1]) - p_local).normalized()
			else:
				tangent = (p_local - to_local(chain[i - 1])).normalized()
			var side: Vector3 = tangent.cross(Vector3.UP)
			side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
			var half_w: float
			if is_tails:
				# Plump bushy fox-tail silhouette (swells in middle, tapers to pointed tip!)
				half_w = w_spec.x * (0.55 + 0.78 * sin(frac * PI)) * (1.0 - 0.35 * frac)
			else:
				half_w = lerpf(w_spec.x, w_spec.y, pow(frac, 1.25))
			_scarf_mesh.surface_set_normal(Vector3.UP)
			_scarf_mesh.surface_set_uv(Vector2(frac, 0.0))
			_scarf_mesh.surface_add_vertex(p_local - side * half_w)
			_scarf_mesh.surface_set_normal(Vector3.UP)
			_scarf_mesh.surface_set_uv(Vector2(frac, 1.0))
			_scarf_mesh.surface_add_vertex(p_local + side * half_w)
		_scarf_mesh.surface_end()

func _add_box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.position = pos; mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_cyl_mesh(parent: Node3D, pos: Vector3, r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 12
	mi.mesh = cm; mi.position = pos; mi.material_override = mat
	parent.add_child(mi)
	return mi

func _add_taper_mesh(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r; cm.bottom_radius = bot_r; cm.height = h; cm.radial_segments = 14
	mi.mesh = cm; mi.position = pos; mi.material_override = mat
	parent.add_child(mi)
	return mi

func _make_sumie_mat(
	shader: Shader,
	cloth_tex: Texture2D,
	base_col: Color,
	rim_col: Color,
	rim_str: float,
	rough: float,
	metal: float,
	emiss: float,
	use_tex: bool,
	use_outline: bool = false,
	normal_tex: Texture2D = null,
	uv_sc: Vector2 = Vector2(4.0, 4.0),
	tex_str: float = 0.80,
	norm_sc: float = 0.72,
	face_mode: bool = false
) -> Material:
	if shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("base_color", base_col)
		sm.set_shader_parameter("rim_color", rim_col)
		sm.set_shader_parameter("rim_strength", rim_str)
		sm.set_shader_parameter("rim_power", 4.2)
		sm.set_shader_parameter("roughness_val", rough)
		sm.set_shader_parameter("metallic_val", metal)
		sm.set_shader_parameter("emission_boost", emiss)
		sm.set_shader_parameter("use_cloth_tex", use_tex and cloth_tex != null)
		sm.set_shader_parameter("uv_scale", uv_sc)
		sm.set_shader_parameter("tex_strength", tex_str)
		sm.set_shader_parameter("face_tex_mode", face_mode)
		if cloth_tex != null:
			sm.set_shader_parameter("cloth_tex", cloth_tex)
		sm.set_shader_parameter("use_normal_tex", normal_tex != null and norm_sc > 0.01)
		sm.set_shader_parameter("normal_scale", norm_sc)
		if normal_tex != null:
			sm.set_shader_parameter("normal_tex", normal_tex)
		if use_outline and _outline_pass_mat != null:
			sm.next_pass = _outline_pass_mat
		return sm
	var std := StandardMaterial3D.new()
	std.albedo_color = base_col
	std.roughness = rough
	std.metallic = metal
	return std

func _create_sector_arc_mesh(inner_r: float, outer_r: float, total_deg: float, segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad: float = deg_to_rad(total_deg * 0.5)
	for i in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = lerpf(-half_rad, half_rad, u0)
		var a1: float = lerpf(-half_rad, half_rad, u1)
		var p0_in := Vector3(sin(a0) * inner_r, 0.0, cos(a0) * inner_r)
		var p0_out := Vector3(sin(a0) * outer_r, 0.0, cos(a0) * outer_r)
		var p1_in := Vector3(sin(a1) * inner_r, 0.0, cos(a1) * inner_r)
		var p1_out := Vector3(sin(a1) * outer_r, 0.0, cos(a1) * outer_r)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0_in)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p0_out)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1_out)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p0_in)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p1_out)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p1_in)
	return st.commit()

func _create_thrust_spear_mesh(start_z: float, end_z: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var mid_z: float = lerpf(start_z, end_z, 0.62)
	var p_bl := Vector3(-hw * 0.55, 0.0, start_z)
	var p_br := Vector3(hw * 0.55, 0.0, start_z)
	var p_ml := Vector3(-hw, 0.0, mid_z)
	var p_mr := Vector3(hw, 0.0, mid_z)
	var p_tip := Vector3(0.0, 0.0, end_z)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_bl)
	st.set_uv(Vector2(0.0, 0.65)); st.add_vertex(p_ml)
	st.set_uv(Vector2(1.0, 0.65)); st.add_vertex(p_mr)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_bl)
	st.set_uv(Vector2(1.0, 0.65)); st.add_vertex(p_mr)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_br)
	st.set_uv(Vector2(0.0, 0.65)); st.add_vertex(p_ml)
	st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
	st.set_uv(Vector2(1.0, 0.65)); st.add_vertex(p_mr)
	return st.commit()
