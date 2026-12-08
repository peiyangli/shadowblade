class_name CombatPresentation
extends Node3D

## Presentation layer: renders projectiles, pickups, combat VFX, ink afterimages,
## ground aim reticle, camera shake, presentation-only kill hitstop, SFX/Ambience, and F3 debug overlay.
## Never alters rules, hitboxes, or simulation ticks.

var projectile_nodes: Dictionary = {} # attack_id -> Node3D
var pickup_nodes: Dictionary = {}     # pickup_id -> Node3D
var smoke_nodes: Dictionary = {}      # smoke_id -> Node3D
var item_nodes: Dictionary = {}       # item_uid -> Node3D
var _item_cfg: ArenaItemConfig = null
var _last_arena_ref: ArenaGeometry = null
var transient_vfx: Array[Dictionary] = [] # { "node": Node3D, "life": float, "max_life": float, "type": StringName, "pool_key": StringName }

# A2 VFX Object Pool & shared primitive meshes (zero per-burst Mesh/Node churn)
const VFX_POOL_MAX_PER_TYPE: int = 32
const PROJ_POOL_MAX_PER_KEY: int = 16
const SMOKE_POOL_MAX: int = 6
var _vfx_pools: Dictionary = {} # StringName -> Array[Dictionary]
var _proj_pools: Dictionary = {} # String -> Array[Node3D]
var _smoke_pool: Array[Node3D] = []
var _vfx_pool_created: int = 0
var _vfx_pool_reused: int = 0
var _vfx_pool_released: int = 0
var _shared_spark_mesh: BoxMesh = null
var _shared_parry_ring_mesh: TorusMesh = null
var _shared_ghost_body_mesh: CylinderMesh = null
var _shared_ghost_head_mesh: SphereMesh = null
var _shared_ghost_ring_mesh: TorusMesh = null
var _shared_meteor_wave_mesh: TorusMesh = null
var _shared_meteor_crater_mesh: CylinderMesh = null
var _shared_splat_mesh: PlaneMesh = null
var _shared_splat_tex: Texture2D = null
var _shared_slash_mesh: BoxMesh = null
var _shared_proj_shadow_mesh: CylinderMesh = null
var _shared_proj_shadow_mat: StandardMaterial3D = null
var _shared_proj_trail_mat: StandardMaterial3D = null
var _shared_unblockable_mesh: TorusMesh = null
var _shared_unblockable_mat: StandardMaterial3D = null
var _shared_smoke_pool_mesh: CylinderMesh = null
var _shared_smoke_rim_mesh: TorusMesh = null
var _shared_smoke_wisp0_mesh: CylinderMesh = null
var _shared_smoke_wisp1_mesh: CylinderMesh = null
var _shared_pickup_ring_mesh: TorusMesh = null
var _shared_pickup_beacon_mesh: PrismMesh = null
var _shared_pickup_beacon_mat: StandardMaterial3D = null

# Ground reticle + short aim line + curve/pincer arc hint + dynamic wire/telegraph beams
var reticle_root: Node3D
var aim_line_mesh: ImmediateMesh
var aim_line_inst: MeshInstance3D
var beam_mesh: ImmediateMesh
var beam_inst: MeshInstance3D
var debug_mesh: ImmediateMesh
var debug_inst: MeshInstance3D

# Audio players (3D spatialized SFX pool for stereo directional clarity + 2D Ambience/BGM + VoiceDirector)
var sfx_streams: Dictionary = {}
var sfx_pool: Array[AudioStreamPlayer3D] = []
var ambience_player: AudioStreamPlayer
var bgm_player: AudioStreamPlayer
var voice_director: CombatVoiceDirector = null
var _mood_streams: Dictionary = {}
var _current_audio_mood: StringName = &""
var _sfx_last_play_ms: Dictionary = {}
var _was_sprinting: Dictionary = {}
var _sprint_voice_ms: Dictionary = {}

# Camera & diegetic presentation effects (never alter aim projection or 60Hz rules!)
var shake_trauma: float = 0.0
var kill_hitstop_timer: float = 0.0
var parry_hitstop_timer: float = 0.0
var cam_zoom_kick: float = 0.0
var final_kill_slowmo_timer: float = 0.0
var final_kill_focus_pos: Vector2 = Vector2.ZERO
var last_lethal_callout: Dictionary = {} # { "pos": Vector2, "text": String, "color": Color, "timer": float }
var last_rumble_event: Dictionary = {} # { "weak": float, "strong": float, "duration": float, "tag": StringName }
var quest_parry_assist_enabled: bool = false
var quest_pickup_beacons_enabled: bool = false
var pickup_beacon_weapon_id: StringName = &""
var _parry_assist_ring: MeshInstance3D = null
var _parry_assist_mat: StandardMaterial3D = null
var _step_timer: Dictionary = {1: 0.0, 2: 0.0}
var actor_team_map: Dictionary = {} # actor_id -> team_id (0 in FFA)
var local_player_team_id: int = 1
var friendly_fire_enabled: bool = false
var multi_faction_mode: bool = false
var split_trigger_optimal: bool = false # True when player's active split shuriken is aligned laterally with an enemy!

func _ready() -> void:
	_item_cfg = ArenaItemConfig.load_default()
	_init_shared_vfx_meshes()
	_build_reticle_and_debug()
	_setup_audio()

func _exit_tree() -> void:
	# All pooled nodes are children of self and freed automatically by Godot scene tree.
	# Clear references so zero stale Object references remain.
	transient_vfx.clear()
	_vfx_pools.clear()
	_proj_pools.clear()
	_smoke_pool.clear()
	projectile_nodes.clear()
	pickup_nodes.clear()
	smoke_nodes.clear()
	item_nodes.clear()

func _init_shared_vfx_meshes() -> void:
	_shared_spark_mesh = BoxMesh.new()
	_shared_spark_mesh.size = Vector3(0.05, 0.05, 0.36)

	_shared_parry_ring_mesh = TorusMesh.new()
	_shared_parry_ring_mesh.inner_radius = 0.42
	_shared_parry_ring_mesh.outer_radius = 0.54
	_shared_parry_ring_mesh.rings = 28
	_shared_parry_ring_mesh.ring_segments = 8

	_shared_ghost_body_mesh = CylinderMesh.new()
	_shared_ghost_body_mesh.top_radius = 0.16
	_shared_ghost_body_mesh.bottom_radius = 0.28
	_shared_ghost_body_mesh.height = 0.98
	_shared_ghost_body_mesh.radial_segments = 10

	_shared_ghost_head_mesh = SphereMesh.new()
	_shared_ghost_head_mesh.radius = 0.15
	_shared_ghost_head_mesh.height = 0.30
	_shared_ghost_head_mesh.radial_segments = 10
	_shared_ghost_head_mesh.rings = 6

	_shared_ghost_ring_mesh = TorusMesh.new()
	_shared_ghost_ring_mesh.inner_radius = 0.26
	_shared_ghost_ring_mesh.outer_radius = 0.36
	_shared_ghost_ring_mesh.rings = 16
	_shared_ghost_ring_mesh.ring_segments = 6

	_shared_meteor_wave_mesh = TorusMesh.new()
	_shared_meteor_wave_mesh.inner_radius = 0.84
	_shared_meteor_wave_mesh.outer_radius = 1.00
	_shared_meteor_wave_mesh.rings = 32
	_shared_meteor_wave_mesh.ring_segments = 8

	_shared_meteor_crater_mesh = CylinderMesh.new()
	_shared_meteor_crater_mesh.top_radius = 0.95
	_shared_meteor_crater_mesh.bottom_radius = 0.98
	_shared_meteor_crater_mesh.height = 0.03
	_shared_meteor_crater_mesh.radial_segments = 28

	_shared_splat_mesh = PlaneMesh.new()
	_shared_splat_mesh.size = Vector2(2.6, 2.6)
	if ResourceLoader.exists("res://assets/textures/ink_splatter.png"):
		_shared_splat_tex = load("res://assets/textures/ink_splatter.png")

	_shared_slash_mesh = BoxMesh.new()
	_shared_slash_mesh.size = Vector3(1.0, 0.05, 0.13)

	_shared_proj_shadow_mesh = CylinderMesh.new()
	_shared_proj_shadow_mesh.top_radius = 0.24
	_shared_proj_shadow_mesh.bottom_radius = 0.24
	_shared_proj_shadow_mesh.height = 0.012
	_shared_proj_shadow_mesh.radial_segments = 14
	_shared_proj_shadow_mat = StandardMaterial3D.new()
	_shared_proj_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_proj_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_proj_shadow_mat.albedo_color = Color(0.03, 0.04, 0.06, 0.52)
	_shared_proj_trail_mat = StandardMaterial3D.new()
	_shared_proj_trail_mat.vertex_color_use_as_albedo = true
	_shared_proj_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_proj_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_proj_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shared_proj_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	_shared_unblockable_mesh = TorusMesh.new()
	_shared_unblockable_mesh.inner_radius = 0.42
	_shared_unblockable_mesh.outer_radius = 0.54
	_shared_unblockable_mesh.rings = 16
	_shared_unblockable_mesh.ring_segments = 8
	_shared_unblockable_mat = StandardMaterial3D.new()
	_shared_unblockable_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_unblockable_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shared_unblockable_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shared_unblockable_mat.albedo_color = Color(1.0, 0.12, 0.08, 0.88)
	_shared_unblockable_mat.emission_enabled = true
	_shared_unblockable_mat.emission = Color(1.0, 0.16, 0.10)
	_shared_unblockable_mat.emission_energy_multiplier = 3.2

	_shared_smoke_pool_mesh = CylinderMesh.new()
	_shared_smoke_pool_mesh.top_radius = 0.98
	_shared_smoke_pool_mesh.bottom_radius = 1.0
	_shared_smoke_pool_mesh.height = 0.03
	_shared_smoke_pool_mesh.radial_segments = 32
	_shared_smoke_rim_mesh = TorusMesh.new()
	_shared_smoke_rim_mesh.inner_radius = 0.92
	_shared_smoke_rim_mesh.outer_radius = 1.03
	_shared_smoke_rim_mesh.rings = 28
	_shared_smoke_rim_mesh.ring_segments = 6
	_shared_smoke_wisp0_mesh = CylinderMesh.new()
	_shared_smoke_wisp0_mesh.top_radius = 0.55
	_shared_smoke_wisp0_mesh.bottom_radius = 0.76
	_shared_smoke_wisp0_mesh.height = 0.14
	_shared_smoke_wisp0_mesh.radial_segments = 9
	_shared_smoke_wisp1_mesh = CylinderMesh.new()
	_shared_smoke_wisp1_mesh.top_radius = 0.40
	_shared_smoke_wisp1_mesh.bottom_radius = 0.54
	_shared_smoke_wisp1_mesh.height = 0.14
	_shared_smoke_wisp1_mesh.radial_segments = 9

	_shared_pickup_ring_mesh = TorusMesh.new()
	_shared_pickup_ring_mesh.inner_radius = 0.28
	_shared_pickup_ring_mesh.outer_radius = 0.35
	_shared_pickup_beacon_mesh = PrismMesh.new()
	_shared_pickup_beacon_mesh.size = Vector3(0.24, 0.28, 0.06)
	_shared_pickup_beacon_mat = StandardMaterial3D.new()
	_shared_pickup_beacon_mat.albedo_color = Color(1.0, 0.90, 0.46, 0.92)
	_shared_pickup_beacon_mat.emission_enabled = true
	_shared_pickup_beacon_mat.emission = Color(1.0, 0.86, 0.38)
	_shared_pickup_beacon_mat.emission_energy_multiplier = 2.4
	_shared_pickup_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shared_pickup_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func get_vfx_pool_stats() -> Dictionary:
	var pooled_total: int = 0
	for k in _vfx_pools.keys():
		pooled_total += (_vfx_pools[k] as Array).size()
	return {
		"created": _vfx_pool_created,
		"reused": _vfx_pool_reused,
		"released": _vfx_pool_released,
		"active": transient_vfx.size(),
		"pooled": pooled_total,
	}

func _pool_pop(pool_key: StringName) -> Dictionary:
	if not _vfx_pools.has(pool_key):
		return {}
	var bucket: Array = _vfx_pools[pool_key]
	while not bucket.is_empty():
		var entry: Dictionary = bucket.pop_back()
		var n: Node3D = entry.get("node", null)
		if is_instance_valid(n):
			n.visible = true
			_vfx_pool_reused += 1
			return entry
	return {}

func _pool_release(item: Dictionary) -> void:
	var node: Node3D = item.get("node", null)
	if not is_instance_valid(node):
		return
	var pool_key: StringName = item.get("pool_key", &"")
	if pool_key == &"":
		node.queue_free()
		return
	if not _vfx_pools.has(pool_key):
		_vfx_pools[pool_key] = []
	var bucket: Array = _vfx_pools[pool_key]
	if bucket.size() >= VFX_POOL_MAX_PER_TYPE:
		node.queue_free()
		return
	if pool_key == &"lethal_trail":
		var im: ImmediateMesh = item.get("im", null)
		if im != null:
			im.clear_surfaces()
	node.visible = false
	var clean_entry: Dictionary = {
		"node": node,
		"mat": item.get("mat", null),
		"pool_key": pool_key,
	}
	if item.has("sparks"):
		clean_entry["sparks"] = item["sparks"]
	if item.has("im"):
		clean_entry["im"] = item["im"]
	bucket.append(clean_entry)
	_vfx_pool_released += 1

func _build_reticle_and_debug() -> void:
	# Ground cursor reticle
	reticle_root = Node3D.new()
	reticle_root.name = "GroundReticle"
	add_child(reticle_root)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.30
	tm.rings = 24
	tm.ring_segments = 8
	ring.mesh = tm
	ring.scale = Vector3(1.0, 0.2, 1.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.92, 0.90, 0.82, 0.90)
	rmat.emission_enabled = true
	rmat.emission = Color(0.75, 0.90, 0.95)
	rmat.emission_energy_multiplier = 1.4
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reticle_root.add_child(ring)

	var dot := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 0.06
	dm.height = 0.12
	dot.mesh = dm
	dot.material_override = rmat
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reticle_root.add_child(dot)

	# Short aim line + curve direction hint
	aim_line_mesh = ImmediateMesh.new()
	aim_line_inst = MeshInstance3D.new()
	aim_line_inst.mesh = aim_line_mesh
	var al_mat := StandardMaterial3D.new()
	al_mat.vertex_color_use_as_albedo = true
	al_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	al_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aim_line_inst.material_override = al_mat
	aim_line_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aim_line_inst)

	# Dynamic 3D beams for Wire silver tether & Delay lock-on laser telegraph
	beam_mesh = ImmediateMesh.new()
	beam_inst = MeshInstance3D.new()
	beam_inst.mesh = beam_mesh
	var bm_mat := StandardMaterial3D.new()
	bm_mat.vertex_color_use_as_albedo = true
	bm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_inst.material_override = bm_mat
	beam_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam_inst)

	# Debug overlay mesh (F3, default OFF)
	debug_mesh = ImmediateMesh.new()
	debug_inst = MeshInstance3D.new()
	debug_inst.mesh = debug_mesh
	var dbg_mat := StandardMaterial3D.new()
	dbg_mat.vertex_color_use_as_albedo = true
	dbg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	debug_inst.material_override = dbg_mat
	debug_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	debug_inst.visible = false
	add_child(debug_inst)

func _setup_audio() -> void:
	for i in range(20):
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		p.panning_strength = 0.72
		add_child(p)
		sfx_pool.append(p)

	ambience_player = AudioStreamPlayer.new()
	ambience_player.bus = &"Ambience"
	add_child(ambience_player)

	bgm_player = AudioStreamPlayer.new()
	bgm_player.bus = &"Ambience"
	bgm_player.volume_db = -8.0
	add_child(bgm_player)

	voice_director = CombatVoiceDirector.new()
	voice_director.name = "CombatVoiceDirector"
	add_child(voice_director)

	# Tutorial-only diegetic parry timing ring (purely visual, only active in Ch1 Step 3!)
	_parry_assist_ring = MeshInstance3D.new()
	var ptm := TorusMesh.new()
	ptm.inner_radius = 0.88; ptm.outer_radius = 1.02; ptm.rings = 32; ptm.ring_segments = 8
	_parry_assist_ring.mesh = ptm
	_parry_assist_ring.scale = Vector3(1.0, 0.20, 1.0)
	_parry_assist_mat = StandardMaterial3D.new()
	_parry_assist_mat.albedo_color = Color(1.0, 0.94, 0.56, 0.85)
	_parry_assist_mat.emission_enabled = true
	_parry_assist_mat.emission = Color(1.0, 0.88, 0.42)
	_parry_assist_mat.emission_energy_multiplier = 3.2
	_parry_assist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_parry_assist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_parry_assist_ring.material_override = _parry_assist_mat
	_parry_assist_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parry_assist_ring.visible = false
	add_child(_parry_assist_ring)

	reload_audio_assets()

func reload_audio_assets() -> void:
	var names: Array[StringName] = [
		&"step", &"sprint_step", &"melee", &"throw", &"wall_hit", &"ricochet",
		&"block", &"parry", &"dodge", &"stagger", &"death", &"pickup",
		&"ui_click", &"round_start", &"round_end", &"low_stamina",
		&"sfx_chapter_stamp", &"sfx_dialogue_tick", &"sfx_kill_slowmo",
	]
	for n: StringName in names:
		var path := "res://assets/audio/%s.wav" % String(n)
		if ResourceLoader.exists(path):
			sfx_streams[n] = load(path)
	if ResourceLoader.exists("res://assets/audio/weapons/impact_meteor.wav"):
		sfx_streams[&"impact_meteor"] = load("res://assets/audio/weapons/impact_meteor.wav")

	var loop_map := {
		&"shrine": "res://assets/audio/ambience_shrine.wav",
		&"dojo": "res://assets/audio/ambience_dojo.wav",
		&"skirmish": "res://assets/audio/bgm_skirmish.wav",
		&"boss": "res://assets/audio/bgm_boss.wav",
	}
	for mk: StringName in loop_map.keys():
		var lp: String = loop_map[mk]
		if ResourceLoader.exists(lp):
			var st := load(lp)
			if st is AudioStreamWAV:
				var wav: AudioStreamWAV = st
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = wav.data.size() / 2
			if st != null:
				_mood_streams[mk] = st

	if _mood_streams.has(&"shrine") and ambience_player != null:
		ambience_player.stream = _mood_streams[&"shrine"]
		if DisplayServer.get_name() != "headless" and not ambience_player.playing:
			ambience_player.play()
	set_audio_mood(&"shrine")

func set_audio_mood(mood: StringName) -> void:
	if _current_audio_mood == mood:
		return
	_current_audio_mood = mood
	if DisplayServer.get_name() == "headless":
		return
	if ambience_player != null:
		var amb_key: StringName = &"dojo" if mood == &"dojo" else &"shrine"
		if _mood_streams.has(amb_key) and ambience_player.stream != _mood_streams[amb_key]:
			ambience_player.stream = _mood_streams[amb_key]
			ambience_player.volume_db = -3.0 if amb_key == &"dojo" else -1.5
			ambience_player.play()
	if bgm_player != null:
		if mood == &"skirmish" or mood == &"boss":
			if _mood_streams.has(mood):
				bgm_player.stream = _mood_streams[mood]
				bgm_player.volume_db = -7.5 if mood == &"skirmish" else -5.5
				bgm_player.play()
		else:
			if bgm_player.playing:
				bgm_player.stop()

func play_sfx_at(sfx_name: StringName, world_pos: Vector2, volume_db: float = 0.0, pitch_scale: float = 1.0, min_gap_ms: int = 25) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not sfx_streams.has(sfx_name):
		return
	var now: int = Time.get_ticks_msec()
	var prev: int = int(_sfx_last_play_ms.get(sfx_name, 0))
	if now - prev < min_gap_ms:
		return
	_sfx_last_play_ms[sfx_name] = now
	for p: AudioStreamPlayer3D in sfx_pool:
		if not p.playing:
			p.position = Vector3(world_pos.x, 1.0, world_pos.y)
			p.stream = sfx_streams[sfx_name]
			p.volume_db = volume_db
			p.pitch_scale = clampf(pitch_scale + randf_range(-0.04, 0.04), 0.5, 2.0)
			p.play()
			return

func play_sfx_pitched(sfx_name: StringName, volume_db: float = 0.0, pitch_scale: float = 1.0, min_gap_ms: int = 25) -> void:
	play_sfx_at(sfx_name, Vector2.ZERO, volume_db, pitch_scale, min_gap_ms)

func trigger_final_kill_slowmo(world_pos: Vector2, duration: float = 0.42) -> void:
	final_kill_slowmo_timer = maxf(0.20, duration)
	final_kill_focus_pos = world_pos
	var pt3 := Vector3(world_pos.x, 1.0, world_pos.y)
	_spawn_parry_ring(pt3, Color(1.0, 0.88, 0.48))
	_spawn_spark_burst(pt3, Color(1.0, 0.35, 0.22), 2.5, 0.52)
	play_sfx_at(&"sfx_kill_slowmo", world_pos, 1.5, 1.0, 50)
	_add_shake(0.65)

func spawn_smoke_poof(world_pos: Vector2, col: Color = Color(0.55, 0.88, 0.82)) -> void:
	var pt3 := Vector3(world_pos.x, 0.75, world_pos.y)
	_spawn_parry_ring(pt3, col)
	_spawn_spark_burst(pt3, col, 1.1, 0.30)

func play_sfx(sfx_name: StringName, volume_db: float = 0.0, min_gap_ms: int = 35) -> void:
	play_sfx_at(sfx_name, Vector2.ZERO, volume_db, 1.0, min_gap_ms)

## Renders presentation-only replay projectile diamonds & velocity streaks using shared beam_mesh (zero allocations).
func render_replay_projectiles(projs: Array) -> void:
	if beam_mesh == null:
		return
	beam_mesh.clear_surfaces()
	if projs.is_empty():
		return
	var surface_started: bool = false
	for p_d in projs:
		if not (p_d is Dictionary):
			continue
		if not surface_started:
			beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			surface_started = true
		var p2: Vector2 = p_d.get("pos", Vector2.ZERO)
		var py: float = float(p_d.get("pos_y", 1.0))
		var vel: Vector2 = p_d.get("vel", Vector2.ZERO)
		var parried: bool = bool(p_d.get("parried", false))
		var col: Color = Color(1.0, 0.92, 0.45, 0.98) if parried else Color(0.98, 0.34, 0.24, 0.95)
		var c3 := Vector3(p2.x, py, p2.y)
		var r: float = 0.22
		for pair: Array in [
			[Vector3(-r, 0, 0), Vector3(0, 0, -r)],
			[Vector3(0, 0, -r), Vector3(r, 0, 0)],
			[Vector3(r, 0, 0), Vector3(0, 0, r)],
			[Vector3(0, 0, r), Vector3(-r, 0, 0)],
		]:
			beam_mesh.surface_set_color(col)
			beam_mesh.surface_add_vertex(c3 + pair[0])
			beam_mesh.surface_set_color(col)
			beam_mesh.surface_add_vertex(c3 + pair[1])
		if vel.length_squared() > 0.1:
			var vn: Vector2 = vel.normalized()
			var tail3 := Vector3(p2.x - vn.x * 1.15, py, p2.y - vn.y * 1.15)
			beam_mesh.surface_set_color(col)
			beam_mesh.surface_add_vertex(c3)
			beam_mesh.surface_set_color(Color(col.r, col.g, col.b, 0.08))
			beam_mesh.surface_add_vertex(tail3)
	if surface_started:
		beam_mesh.surface_end()

func clear_round_fx() -> void:
	for k in projectile_nodes.keys():
		if is_instance_valid(projectile_nodes[k]):
			_release_projectile_visual(projectile_nodes[k])
	projectile_nodes.clear()
	for k in pickup_nodes.keys():
		if is_instance_valid(pickup_nodes[k]):
			pickup_nodes[k].queue_free()
	pickup_nodes.clear()
	for k in smoke_nodes.keys():
		if is_instance_valid(smoke_nodes[k]):
			_release_smoke_visual(smoke_nodes[k])
	smoke_nodes.clear()
	for k in item_nodes.keys():
		if is_instance_valid(item_nodes[k]):
			item_nodes[k].queue_free()
	item_nodes.clear()
	if beam_mesh != null:
		beam_mesh.clear_surfaces()
	for item: Dictionary in transient_vfx:
		_pool_release(item)
	transient_vfx.clear()
	shake_trauma = 0.0
	kill_hitstop_timer = 0.0
	parry_hitstop_timer = 0.0
	cam_zoom_kick = 0.0
	last_lethal_callout.clear()

func trigger_gamepad_rumble(weak: float, strong: float, duration: float, tag: StringName = &"") -> void:
	if not AppSettings.gamepad_rumble_enabled:
		return
	var w_clamped: float = clampf(weak, 0.0, 1.0)
	var s_clamped: float = clampf(strong, 0.0, 1.0)
	var d_clamped: float = clampf(duration, 0.02, 0.6)
	last_rumble_event = {"weak": w_clamped, "strong": s_clamped, "duration": d_clamped, "tag": tag}
	if DisplayServer.get_name() == "headless":
		return
	for pad_id: int in Input.get_connected_joypads():
		Input.start_joy_vibration(pad_id, w_clamped, s_clamped, d_clamped)

func on_combat_event(ev: CombatEvent) -> void:
	var pt3 := Vector3(ev.contact_point.x, 1.0, ev.contact_point.y)
	match ev.outcome:
		CombatTypes.HitOutcome.TERRAIN:
			if ev.extra_tag == &"bounce":
				_spawn_spark_burst(pt3, Color(0.95, 0.78, 0.35), 1.25, 0.24)
				var b_pitch: float = 1.0 + float(mini(ev.bounce_count, 5)) * 0.09
				play_sfx_at(&"ricochet", ev.contact_point, -2.0, b_pitch, 25)
			else:
				_spawn_spark_burst(pt3, Color(0.75, 0.76, 0.78), 0.75, 0.18)
				play_sfx_at(&"wall_hit", ev.contact_point, -3.0, 1.0, 30)

		CombatTypes.HitOutcome.BLOCKED:
			if ev.extra_tag == &"bare_blade_deflect":
				# High-skill bare-blade narrow-window deflect (no guard bracer!): distinct crimson-gold sparks + brief hitstop + callout!
				_spawn_spark_burst(pt3, Color(1.0, 0.86, 0.34), 1.65, 0.30)
				_spawn_parry_ring(pt3, Color(1.0, 0.72, 0.28))
				play_sfx_at(&"parry", ev.contact_point, 0.8, 1.38, 20)
				play_sfx_at(&"block", ev.contact_point, 0.5, 1.18, 25)
				if voice_director != null:
					voice_director.play_actor_voice(ev.target_id, &"parry", ev.contact_point, 0.5)
				_add_shake(0.28)
				parry_hitstop_timer = maxf(parry_hitstop_timer, 0.032)
				if ev.source_id == 1 or ev.target_id == 1:
					trigger_gamepad_rumble(0.55, 0.35, 0.13, &"parry")
				if last_lethal_callout.is_empty() or not bool(last_lethal_callout.get("is_lethal", false)):
					last_lethal_callout = {
						"pos": ev.contact_point,
						"text": "险招格落！",
						"stamp": "险格",
						"color": Color(1.0, 0.82, 0.32, 1.0),
						"timer": 0.95,
						"is_lethal": false,
					}
			else:
				_spawn_spark_burst(pt3, Color(0.96, 0.88, 0.68), 1.15, 0.22)
				play_sfx_at(&"block", ev.contact_point, 0.0, 1.0, 25)
				if voice_director != null:
					voice_director.play_actor_voice(ev.target_id, &"guard", ev.contact_point, -1.0)
				_add_shake(0.18)
				if ev.source_id == 1 or ev.target_id == 1:
					trigger_gamepad_rumble(0.25, 0.15, 0.09, &"block")

		CombatTypes.HitOutcome.PARRIED:
			_spawn_parry_ring(pt3, Color(1.0, 0.94, 0.58))
			_spawn_spark_burst(pt3, Color(1.0, 0.96, 0.74), 1.75, 0.32)
			# Escalating harmonic parry chime on chain reflections (tennis duel thrill!)
			var parry_pitch: float = 1.0 + float(mini(maxi(ev.parry_count - 1, 0), 4)) * 0.13
			play_sfx_at(&"parry", ev.contact_point, 1.8, parry_pitch, 20)
			if voice_director != null:
				voice_director.play_actor_voice(ev.target_id, &"parry", ev.contact_point, 1.2)
			_add_shake(0.36)
			parry_hitstop_timer = 0.042
			if AppSettings.screen_shake_enabled:
				cam_zoom_kick = minf(cam_zoom_kick + 0.85, 1.45)
			if ev.source_id == 1 or ev.target_id == 1:
				trigger_gamepad_rumble(0.65, 0.45, 0.16, &"parry")

		CombatTypes.HitOutcome.LETHAL:
			_spawn_death_ink_burst(pt3)
			_spawn_parry_ring(Vector3(ev.contact_point.x, 0.08, ev.contact_point.y), Color(1.0, 0.24, 0.18))
			if ev.lethal_trail.size() >= 2:
				_spawn_lethal_trajectory_ghost(ev.lethal_trail)
			_record_lethal_callout(ev)
			play_sfx_at(&"death", ev.contact_point, 2.0, 1.0, 20)
			if voice_director != null:
				voice_director.play_actor_voice(ev.target_id, &"death", ev.contact_point, 1.5)
				voice_director.on_lethal_event(ev)
			_add_shake(0.55)
			# Presentation-only kill hitstop (75ms, never modifies sim tick or same-tick resolution!)
			kill_hitstop_timer = 0.075
			if ev.source_id == 1 or ev.target_id == 1:
				trigger_gamepad_rumble(0.80, 1.0, 0.28, &"lethal")

func _record_lethal_callout(ev: CombatEvent) -> void:
	var tag_txt: String = ""
	var stamp_txt: String = "斩"
	var col := Color(0.98, 0.36, 0.28, 1.0)
	if ev.extra_tag == &"unblockable_bypass":
		tag_txt = "不可格挡 · 须闪避！"
		stamp_txt = "破御"
		col = Color(1.0, 0.34, 0.22, 1.0)
	elif ev.extra_tag == &"guard_angle_bypass":
		tag_txt = "侧背破防（偏角 +%.0f°）" % maxf(1.0, ev.guard_angle_error_deg)
		stamp_txt = "背袭"
		col = Color(1.0, 0.62, 0.26, 1.0)
	elif ev.extra_tag == &"block_stamina_fail" or ev.extra_tag == &"parry_stamina_fail":
		tag_txt = "体力不足破防（%.0f / %.0f）" % [ev.stamina_before, maxf(ev.required_stamina, 5.0)]
		stamp_txt = "破防"
		col = Color(1.0, 0.45, 0.24, 1.0)
	elif ev.parry_count > 0:
		tag_txt = "完美弹反击杀 ×%d" % ev.parry_count
		stamp_txt = "反杀"
		col = Color(1.0, 0.90, 0.44, 1.0)
	elif ev.bounce_count > 0:
		tag_txt = "石面折射击杀 ×%d" % ev.bounce_count
		stamp_txt = "折射"
		col = Color(0.98, 0.80, 0.38, 1.0)
	elif ev.weapon_id == &"katana":
		tag_txt = "忍刀 · 一闪毙命"
		stamp_txt = "一闪"
		col = Color(1.0, 0.86, 0.62, 1.0)
	elif ev.extra_tag == &"aoe_blast":
		tag_txt = "%s · 范围震杀" % CombatTypes.weapon_display_name(ev.weapon_id)
		stamp_txt = "震杀"
		col = Color(1.0, 0.56, 0.24, 1.0)
	else:
		tag_txt = "%s · 一击毙命" % CombatTypes.weapon_display_name(ev.weapon_id)
		stamp_txt = "绝杀"
	last_lethal_callout = {
		"pos": ev.contact_point,
		"text": tag_txt,
		"stamp": stamp_txt,
		"color": col,
		"timer": 1.85,
		"is_lethal": true,
	}

func on_feedback_event(fb: Dictionary) -> void:
	var ftype: StringName = fb.get("type", &"")
	var pos2: Vector2 = fb.get("pos", Vector2.ZERO)
	match ftype:
		&"melee_active":
			var c_step: int = int(fb.get("combo_step", 0))
			var m_pitches: Array[float] = [1.05, 0.94, 1.28, 0.78]
			var m_vols: Array[float] = [-0.5, 0.0, 0.5, 1.5]
			var idx_s: int = clampi(c_step, 0, 3)
			play_sfx_at(&"melee", pos2, m_vols[idx_s], m_pitches[idx_s], 35)
			if c_step == 2:
				# Step 3 Thrust: sharp golden air-pierce ring ahead of attacker
				var d2: Vector2 = fb.get("dir", Vector2(0.0, 1.0))
				var tip_p := Vector3(pos2.x + d2.x * 1.45, 0.96, pos2.y + d2.y * 1.45)
				_spawn_spark_burst(tip_p, Color(1.0, 0.90, 0.55), 1.05, 0.22)
			elif c_step == 3:
				# Step 4 Crimson Moon 360 Finisher: deep ring shockwave + extra steel resonance
				play_sfx_at(&"parry", pos2, -3.5, 0.68, 50)
				_spawn_parry_ring(Vector3(pos2.x, 0.95, pos2.y), Color(1.0, 0.32, 0.22))
				_spawn_spark_burst(Vector3(pos2.x, 0.95, pos2.y), Color(1.0, 0.36, 0.24), 1.45, 0.28)
			if voice_director != null and (c_step == 0 or c_step == 3):
				voice_director.play_actor_voice(int(fb.get("actor_id", 1)), &"charge", pos2, 0.4 if c_step == 3 else 0.0)
		&"throw_release":
			var wid_t: StringName = fb.get("weapon_id", &"straight")
			var is_ch: bool = bool(fb.get("is_charged", false))
			var shooter_aid: int = int(fb.get("actor_id", 1))
			var t_vol: float = 0.5 if wid_t == &"heavy" else (-2.0 if wid_t == &"smoke" else -1.0)
			var played_custom_w: bool = (
				voice_director != null
				and voice_director.play_weapon_sfx(wid_t, is_ch, pos2, t_vol)
			)
			if not played_custom_w:
				play_sfx_at(&"throw", pos2, t_vol, 1.12 if is_ch else 1.0, 35)
			if wid_t == &"heavy":
				# Distinct unmistakable low-resonance danger warning chime for unblockable heavy shuriken!
				play_sfx_at(&"stagger", pos2, -3.2, 0.72, 60)
			if voice_director != null:
				voice_director.play_actor_voice(
					shooter_aid,
					&"charge" if is_ch else &"throw",
					pos2,
					0.8 if is_ch else -1.2
				)
		&"dodge":
			var aid: int = int(fb.get("actor_id", 1))
			var tid: int = int(actor_team_map.get(aid, 1 if aid == 1 else 2))
			var base_c: Color = FactionPalette.get_team_color(tid, aid) if multi_faction_mode else (Color(0.30, 0.72, 0.80, 1.0) if aid == 1 else Color(0.76, 0.24, 0.20, 1.0))
			var col := Color(base_c.r, base_c.g, base_c.b, 0.68)
			var dir2: Vector2 = fb.get("dir", Vector2(0.0, 1.0))
			for idx in range(3):
				var ghost_pos := pos2 + dir2 * (float(idx) * 0.48)
				_spawn_dodge_afterimage(Vector3(ghost_pos.x, 0.0, ghost_pos.y), dir2, col, 0.22 + float(idx) * 0.06)
			play_sfx_at(&"dodge", pos2, -1.0, 1.0, 45)
			if voice_director != null:
				voice_director.play_actor_voice(aid, &"move", pos2, -1.2)
		&"wire_grapple":
			_spawn_parry_ring(Vector3(pos2.x, 0.95, pos2.y), Color(0.75, 0.94, 1.0))
			_spawn_spark_burst(Vector3(pos2.x, 1.0, pos2.y), Color(0.82, 0.96, 1.0), 1.2, 0.24)
			play_sfx_at(&"throw", pos2, 0.5, 1.48, 35)
			if voice_director != null:
				voice_director.play_actor_voice(int(fb.get("actor_id", 1)), &"move", pos2, 0.2)
		&"guard_enter":
			if voice_director != null:
				voice_director.play_actor_voice(int(fb.get("actor_id", 1)), &"guard", pos2, -4.5)
		&"stagger":
			_spawn_spark_burst(Vector3(pos2.x, 1.35, pos2.y), Color(1.0, 0.80, 0.35), 1.1, 0.25)
			play_sfx_at(&"stagger", pos2, -1.0, 1.0, 45)
			if int(fb.get("actor_id", 0)) == 1:
				trigger_gamepad_rumble(0.35, 0.72, 0.20, &"stagger")
		&"pickup":
			_spawn_spark_burst(Vector3(pos2.x, 0.45, pos2.y), Color(0.70, 0.92, 0.86), 0.7, 0.20)
			play_sfx_at(&"pickup", pos2, -2.5, 1.05, 40)
		&"weapon_switched":
			var sw_aid: int = int(fb.get("actor_id", 1))
			if sw_aid == 1:
				var sw_wid: StringName = fb.get("weapon_id", &"straight")
				var sw_def: WeaponDefinition = WeaponDefinition.create_default(sw_wid)
				var sw_col: Color = sw_def.accent_color if sw_def != null else Color(0.75, 0.92, 1.0)
				var sw_y: float = _last_arena_ref.get_ground_height(pos2) if _last_arena_ref != null else 0.0
				_spawn_parry_ring(Vector3(pos2.x, sw_y + 0.85, pos2.y), sw_col)
				_spawn_spark_burst(Vector3(pos2.x, sw_y + 0.95, pos2.y), sw_col.lightened(0.25), 0.55, 0.16)
				play_sfx_at(&"pickup", pos2, -2.2, 1.36, 40)
				trigger_gamepad_rumble(0.14, 0.0, 0.045, &"weapon_switch")
		&"wire_reel":
			_spawn_spark_burst(Vector3(pos2.x, 1.0, pos2.y), Color(0.84, 0.92, 1.0), 0.9, 0.18)
			play_sfx_at(&"throw", pos2, -1.0, 1.32, 35)
		&"split_burst":
			_spawn_parry_ring(Vector3(pos2.x, 1.0, pos2.y), Color(0.88, 0.56, 0.98))
			_spawn_spark_burst(Vector3(pos2.x, 1.0, pos2.y), Color(0.92, 0.65, 1.0), 1.35, 0.24)
			play_sfx_at(&"ricochet", pos2, -1.0, 1.18, 25)
		&"delay_dash":
			_spawn_spark_burst(Vector3(pos2.x, 1.0, pos2.y), Color(1.0, 0.88, 0.36), 1.25, 0.22)
			play_sfx_at(&"melee", pos2, -1.5, 1.35, 30)
		&"heavy_crush":
			_spawn_spark_burst(Vector3(pos2.x, 1.0, pos2.y), Color(1.0, 0.42, 0.24), 1.55, 0.28)
			play_sfx_at(&"block", pos2, 0.8, 0.74, 30)
			_add_shake(0.18)
			cam_zoom_kick = minf(cam_zoom_kick + 0.35, 1.2)
			trigger_gamepad_rumble(0.35, 0.72, 0.18, &"heavy_crush")
		&"charge_ready":
			_spawn_parry_ring(Vector3(pos2.x, 0.95, pos2.y), Color(1.0, 0.92, 0.50))
			play_sfx_at(&"pickup", pos2, 0.5, 1.42, 60)
		&"item_telegraph":
			var iid_t: StringName = fb.get("item_id", &"")
			var col_t: Color = _get_item_color(iid_t)
			_spawn_parry_ring(Vector3(pos2.x, 0.12, pos2.y), col_t)
			play_sfx_at(&"round_start", pos2, -7.0, 1.15, 120)
		&"item_ready":
			var iid_r: StringName = fb.get("item_id", &"")
			var col_r: Color = _get_item_color(iid_r)
			_spawn_parry_ring(Vector3(pos2.x, 0.95, pos2.y), col_r)
			_spawn_spark_burst(Vector3(pos2.x, 0.95, pos2.y), col_r, 1.1, 0.25)
			play_sfx_at(&"pickup", pos2, 0.5, 1.18, 80)
		&"item_picked":
			var iid_p: StringName = fb.get("item_id", &"")
			var col_p: Color = _get_item_color(iid_p)
			_spawn_parry_ring(Vector3(pos2.x, 0.95, pos2.y), col_p)
			_spawn_spark_burst(Vector3(pos2.x, 0.95, pos2.y), col_p, 1.45, 0.30)
			play_sfx_at(&"parry", pos2, -2.0, 1.12, 50)
			_add_shake(0.14)
		&"low_stamina", &"no_ammo":
			if int(fb.get("actor_id", 1)) == 1:
				play_sfx(&"low_stamina", -5.0, 220)
		&"shoji_break":
			_spawn_spark_burst(Vector3(pos2.x, 1.15, pos2.y), Color(0.98, 0.92, 0.78), 2.1, 0.36)
			_spawn_parry_ring(Vector3(pos2.x, 1.05, pos2.y), Color(0.98, 0.86, 0.60))
			play_sfx_at(&"melee", pos2, 0.5, 1.32, 35)
			_add_shake(0.14)
		&"water_splash":
			_spawn_parry_ring(Vector3(pos2.x, 0.05, pos2.y), Color(0.45, 0.84, 0.90))
			_spawn_spark_burst(Vector3(pos2.x, 0.25, pos2.y), Color(0.60, 0.92, 0.96), 1.35, 0.28)
			play_sfx_at(&"dodge", pos2, -4.0, 0.78, 50)
		&"meteor_impact":
			var m_rad: float = float(fb.get("radius", 1.95))
			var m_ch: bool = bool(fb.get("is_charged", false))
			_spawn_meteor_impact_vfx(pos2, m_rad, m_ch)
			if sfx_streams.has(&"impact_meteor"):
				play_sfx_at(&"impact_meteor", pos2, 2.2 if m_ch else 0.8, 0.92 if m_ch else 1.04, 30)
			else:
				play_sfx_at(&"block", pos2, 1.5, 0.68, 30)
			_add_shake(0.42 if m_ch else 0.26)
			cam_zoom_kick = minf(cam_zoom_kick + (0.62 if m_ch else 0.36), 1.35)

func update_visuals(
	match_ctrl: MatchController,
	ai_ctrl: AIController,
	cursor_world: Vector2,
	show_reticle: bool,
	delta: float,
	interp_alpha: float = 1.0,
	holding_katana: bool = false,
	is_first_person: bool = false
) -> void:
	# Hitstop, parry micro-freeze, zoom kick & final-kill slowmo decay (visual feel only!)
	if kill_hitstop_timer > 0.0:
		kill_hitstop_timer = maxf(0.0, kill_hitstop_timer - delta)
	if parry_hitstop_timer > 0.0:
		parry_hitstop_timer = maxf(0.0, parry_hitstop_timer - delta)
	if final_kill_slowmo_timer > 0.0:
		final_kill_slowmo_timer = maxf(0.0, final_kill_slowmo_timer - delta)
	if not last_lethal_callout.is_empty():
		var lt: float = float(last_lethal_callout.get("timer", 0.0)) - delta
		if lt <= 0.0:
			last_lethal_callout.clear()
		else:
			last_lethal_callout["timer"] = lt
	cam_zoom_kick = maxf(0.0, cam_zoom_kick - delta * 6.5)
	shake_trauma = maxf(0.0, shake_trauma - delta * 2.4)

	# Tutorial-only golden parry window indicator around player when incoming shuriken is within 0.30s
	if _parry_assist_ring != null:
		var show_pa: bool = false
		if quest_parry_assist_enabled and match_ctrl.player_actor != null and match_ctrl.player_actor.is_alive():
			var ppos: Vector2 = match_ctrl.player_actor.pos
			for pr: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
				if not pr.alive or pr.current_owner_id == 1 or pr.unblockable:
					continue
				var to_p: Vector2 = ppos - pr.pos
				var dist: float = to_p.length()
				if dist > 0.4 and dist < maxf(4.5, pr.speed * 0.34) and to_p.normalized().dot(pr.dir) > 0.82:
					show_pa = true
					break
			_parry_assist_ring.position = Vector3(ppos.x, 0.07, ppos.y)
			var ps: float = 0.96 + 0.14 * sin(Time.get_ticks_msec() * 0.032)
			_parry_assist_ring.scale = Vector3(ps, 0.22, ps)
		_parry_assist_ring.visible = show_pa

	# Footstep cadence audio & subtle sprint-burst footwork breath voice
	if match_ctrl.phase == CombatTypes.MatchPhase.ACTIVE:
		var now_ms: int = Time.get_ticks_msec()
		for a: NinjaController in match_ctrl.actors:
			var is_sp: bool = a.is_alive() and a.state == CombatTypes.ActionState.FREE and a.is_sprinting and a.velocity.length() > 1.8
			var was_sp: bool = bool(_was_sprinting.get(a.actor_id, false))
			_was_sprinting[a.actor_id] = is_sp
			if is_sp and not was_sp and voice_director != null:
				var last_sv: int = int(_sprint_voice_ms.get(a.actor_id, -10000))
				if now_ms - last_sv >= 2200:
					_sprint_voice_ms[a.actor_id] = now_ms
					voice_director.play_actor_voice(a.actor_id, &"move", a.pos, -6.0)
			if a.is_alive() and a.state == CombatTypes.ActionState.FREE and a.velocity.length() > 1.2:
				var interval: float = 0.24 if a.is_sprinting else 0.36
				_step_timer[a.actor_id] = float(_step_timer.get(a.actor_id, 0.0)) + delta
				if float(_step_timer[a.actor_id]) >= interval:
					_step_timer[a.actor_id] = 0.0
					var allow_step_sfx: bool = true
					if match_ctrl.vision_sys != null and match_ctrl.vision_sys.enabled and a.actor_id != 1 and not match_ctrl.vision_sys.is_actor_visible_to_viewer(a.actor_id):
						if match_ctrl.player_actor != null and match_ctrl.player_actor.pos.distance_to(a.pos) > 14.5:
							allow_step_sfx = false
					if allow_step_sfx:
						play_sfx_at(&"sprint_step" if a.is_sprinting else &"step", a.pos, -8.5 if a.is_ai else -6.0, 1.0, 90)

	# Consume interactive cover rustle & ambient micro-trigger particle/SFX events (strictly respecting fog visibility!)
	if match_ctrl.vision_sys != null:
		var v_evs: Array[Dictionary] = match_ctrl.vision_sys.pop_vfx_events()
		var viewer_p: int = match_ctrl.get_player_party_id()
		for ve: Dictionary in v_evs:
			var vpos: Vector2 = ve.get("pos", Vector2.ZERO)
			var vtype: StringName = ve.get("type", &"")
			var vkind: StringName = ve.get("kind", &"")
			var is_seen: bool = (not match_ctrl.vision_sys.enabled) or match_ctrl.vision_sys.can_party_see_point(viewer_p, vpos, match_ctrl.actors, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode)
			if vtype == &"cover_rustle":
				if is_seen:
					var bcol := Color(0.28, 0.62, 0.42)
					match vkind:
						&"flower_patch": bcol = Color(0.94, 0.26, 0.28)
						&"sakura_bush": bcol = Color(0.98, 0.68, 0.78)
						&"maple_tree": bcol = Color(0.94, 0.34, 0.18)
						&"reed_patch": bcol = Color(0.84, 0.80, 0.66)
						&"curtain", &"shide_rope": bcol = Color(0.84, 0.78, 0.64)
					_spawn_spark_burst(Vector3(vpos.x, 1.05, vpos.y), bcol, 0.72, 0.38)
					play_sfx_at(&"step", vpos, -12.0, 1.45 if vkind in [&"curtain", &"shide_rope"] else 0.82, 85)
			elif vtype == &"ambient_trigger":
				if is_seen:
					match vkind:
						&"wind_chime":
							_spawn_spark_burst(Vector3(vpos.x, 1.95, vpos.y), Color(1.0, 0.88, 0.46), 0.75, 0.36)
						&"shallow_puddle":
							_spawn_parry_ring(Vector3(vpos.x, 0.08, vpos.y), Color(0.62, 0.88, 0.98))
							_spawn_spark_burst(Vector3(vpos.x, 0.32, vpos.y), Color(0.72, 0.92, 1.0), 0.85, 0.32)
						&"dry_leaves":
							_spawn_spark_burst(Vector3(vpos.x, 0.42, vpos.y), Color(0.88, 0.40, 0.20), 0.82, 0.40)
						&"firefly_swarm":
							_spawn_spark_burst(Vector3(vpos.x, 1.25, vpos.y), Color(0.68, 1.0, 0.62), 1.10, 0.48)
				# Audible ambient sound cue if within hearing range (builds massive stealth tension!)
				var near_hear: bool = is_seen or (match_ctrl.player_actor != null and match_ctrl.player_actor.pos.distance_to(vpos) <= 13.5)
				if near_hear:
					if vkind == &"wind_chime":
						play_sfx_at(&"parry", vpos, -10.5, 1.88, 120)
					elif vkind == &"shallow_puddle":
						play_sfx_at(&"sprint_step", vpos, -6.5, 1.38, 100)
					elif vkind == &"dry_leaves":
						play_sfx_at(&"step", vpos, -8.0, 1.55, 100)

	_last_arena_ref = match_ctrl.arena
	_sync_projectiles(match_ctrl, interp_alpha, is_first_person)
	_sync_pickups(match_ctrl, delta)
	_sync_smoke_clouds(match_ctrl, is_first_person)
	_sync_arena_items(match_ctrl.item_sys, match_ctrl.sim_tick, delta)
	_update_dynamic_beams(match_ctrl, is_first_person)
	_update_transient_vfx(delta)
	_update_reticle(match_ctrl, cursor_world, show_reticle, holding_katana, is_first_person)
	_update_debug_overlay(match_ctrl, ai_ctrl)

func get_camera_shake_offset() -> Vector3:
	if not AppSettings.screen_shake_enabled or shake_trauma <= 0.001:
		return Vector3.ZERO
	var amp: float = shake_trauma * shake_trauma * 0.24
	return Vector3(randf_range(-amp, amp), randf_range(-amp * 0.5, amp * 0.5), randf_range(-amp, amp))

func configure_faction_context(p_actors: Array[NinjaController], p_friendly_fire: bool, p_multi: bool) -> void:
	actor_team_map.clear()
	local_player_team_id = 1
	for a: NinjaController in p_actors:
		if a == null:
			continue
		actor_team_map[a.actor_id] = a.team_id
		if a.actor_id == 1:
			local_player_team_id = a.team_id
	friendly_fire_enabled = p_friendly_fire
	multi_faction_mode = p_multi

func _is_projectile_hostile(p: ProjectileSystem.ProjectileData) -> bool:
	if p.current_owner_id == 1:
		return false
	if friendly_fire_enabled:
		return true
	if p.owner_team_id == 0:
		return true
	return p.owner_team_id != local_player_team_id

func _get_projectile_faction_trail_color(p: ProjectileSystem.ProjectileData) -> Color:
	var pal: Dictionary = FactionPalette.get_actor_palette(p.owner_team_id, p.current_owner_id)
	return pal.get("trail", Color(0.98, 0.22, 0.16, 1.0))

func _add_shake(amount: float) -> void:
	if AppSettings.screen_shake_enabled:
		shake_trauma = minf(1.0, shake_trauma + amount)

func _sync_projectiles(match_ctrl: MatchController, interp_alpha: float = 1.0, is_first_person: bool = false) -> void:
	var proj_sys: ProjectileSystem = match_ctrl.proj_sys
	var vsys: VisionSystem = match_ctrl.vision_sys
	var fow_active: bool = (vsys != null and vsys.enabled)
	var viewer_party: int = match_ctrl.get_player_party_id()
	var alive_ids: Dictionary = {}
	var alpha: float = clampf(interp_alpha, 0.0, 1.0)
	for p: ProjectileSystem.ProjectileData in proj_sys.projectiles:
		if not p.alive:
			continue
		alive_ids[p.attack_id] = true
		var node: Node3D = projectile_nodes.get(p.attack_id, null)
		var needs_rebuild: bool = (
			node == null
			or not is_instance_valid(node)
			or int(node.get_meta("parry_count", -1)) != p.parry_count
			or int(node.get_meta("owner_team", -1)) != p.owner_team_id
			or int(node.get_meta("owner_id", -1)) != p.current_owner_id
		)
		if needs_rebuild:
			if node != null and is_instance_valid(node):
				_release_projectile_visual(node)
			node = _acquire_projectile_visual(p)
			node.set_meta("parry_count", p.parry_count)
			node.set_meta("owner_team", p.owner_team_id)
			node.set_meta("owner_id", p.current_owner_id)
			if node.get_parent() == null:
				add_child(node)
			projectile_nodes[p.attack_id] = node

		var is_ally_p: bool = (not _is_projectile_hostile(p))
		var p_vis_ok: bool = (
			not fow_active
			or is_ally_p
			or vsys.can_party_see_point(viewer_party, p.pos, match_ctrl.actors, match_ctrl.arena, proj_sys, match_ctrl.is_ffa_mode)
		)
		node.visible = p_vis_ok
		if not p_vis_ok:
			continue

		var p_vis: Vector2 = p.prev_pos.lerp(p.pos, alpha)
		var y_vis: float = lerpf(p.prev_pos_y, p.pos_y, alpha)
		if p.is_lob_aoe:
			var tot_l: float = maxf(1.0, float(p.lob_total_ticks))
			var f_prev: float = clampf(float(maxi(0, p.lob_elapsed_ticks - 1)) / tot_l, 0.0, 1.0)
			var f_now: float = clampf(float(p.lob_elapsed_ticks) / tot_l, 0.0, 1.0)
			var f_vis: float = lerpf(f_prev, f_now, alpha)
			y_vis = lerpf(p.lob_start_y, p.lob_target_y, f_vis) + 4.0 * p.lob_arc_height * f_vis * (1.0 - f_vis)
		node.position = Vector3(p_vis.x, y_vis, p_vis.y)
		var spin_node: Node3D = node.get_node_or_null("Spinner")
		if spin_node != null:
			var spin_spd: float = 0.85 if (p.is_charged or p.heavy_saw_active or p.is_lob_aoe) else 0.42
			spin_node.rotation.y += spin_spd
		# Visually expand projectiles 1:1 with radius_scale (and charged Boomerang saw spin!)
		var r_sc: float = clampf(p.radius_scale, 0.5, 3.0)
		if p.is_boomerang and p.is_charged and p.boomerang_phase == 1:
			var saw_sc: float = 1.75 * clampf(p.radius / 0.24, 0.85, 1.5)
			node.scale = Vector3(saw_sc, 1.2, saw_sc)
		elif p.is_charged:
			var ch_sc: float = 1.22 * r_sc
			node.scale = Vector3(ch_sc, maxf(1.15, ch_sc * 0.85), ch_sc)
		else:
			node.scale = Vector3(r_sc, maxf(1.0, r_sc * 0.85), r_sc)
		node.rotation.y = atan2(p.dir.x, p.dir.y)
		if p.is_lob_aoe:
			var tot_p: float = maxf(1.0, float(p.lob_total_ticks))
			var f_p: float = clampf(float(p.lob_elapsed_ticks) / tot_p, 0.0, 1.0)
			# Nose pitches up at launch, arcs over apex, plunges downward into impact crater!
			node.rotation.x = lerpf(-0.95, 1.15, f_p)
		else:
			node.rotation.x = -atan(p.slope_y)

		# Ground shadow disc directly beneath projectile on current terrain height for instant 3D depth readability!
		var g_shadow: MeshInstance3D = node.get_node_or_null("GroundShadow") as MeshInstance3D
		if g_shadow != null:
			var gh_p: float = match_ctrl.arena.get_ground_height(p_vis) if match_ctrl.arena != null else 0.0
			var alt: float = maxf(0.0, y_vis - gh_p)
			g_shadow.global_position = Vector3(p_vis.x, gh_p + 0.04, p_vis.y)
			g_shadow.global_rotation = Vector3.ZERO
			var sh_s: float = clampf(1.0 - alt * 0.14, 0.42, 1.15) * clampf(p.radius_scale, 0.75, 1.6)
			g_shadow.scale = Vector3(sh_s, 1.0, sh_s)

		# Pulse unmistakable crimson warning aura on unblockable projectiles (dodge-only telegraph!)
		var unb_aura: MeshInstance3D = node.get_node_or_null("UnblockableAura") as MeshInstance3D
		if unb_aura != null:
			var t_ms_u: float = float(Time.get_ticks_msec())
			var fp_u_boost: float = 1.28 if is_first_person else 1.0
			var pulse_u: float = (1.0 + 0.22 * sin(t_ms_u * 0.024)) * fp_u_boost
			unb_aura.scale = Vector3(pulse_u, 1.0, pulse_u)
			unb_aura.rotation.y = t_ms_u * 0.0065

		# Update dual-layer high-contrast Sumi-e ribbon trail (team threat aura + crisp inner core!)
		var trail_inst: MeshInstance3D = node.get_node_or_null("Trail")
		if trail_inst != null and trail_inst.mesh is ImmediateMesh:
			var im: ImmediateMesh = trail_inst.mesh
			im.clear_surfaces()
			if p.trail_points.size() >= 2:
				var col: Color = _projectile_color(p.weapon_id, p.parry_count > 0)
				# Distinguish hostile vs ally projectiles clearly across 1v1, 2v2/3v3/2v2v2 & FFA!
				var is_hostile: bool = (p.parry_count == 0 and _is_projectile_hostile(p))
				var fac_col: Color = _get_projectile_faction_trail_color(p)
				var outer_col: Color = col.lerp(fac_col, 0.68 if multi_faction_mode else 0.62) if is_hostile else (col.lerp(fac_col, 0.35) if multi_faction_mode else col)
				if p.is_boomerang and p.boomerang_phase == 2 and not is_hostile:
					# Safe emerald-jade return glow so FPV players never mistake their own returning boomerang for a threat!
					outer_col = Color(0.24, 0.96, 0.72, 1.0)
				elif p.unblockable:
					outer_col = Color(1.0, 0.14, 0.08, 1.0)
				var start_i: int = maxi(0, p.trail_points.size() - 13)
				var count: int = p.trail_points.size() - start_i
				var max_half_w: float = (0.175 if p.unblockable else (0.145 if p.is_charged else (0.095 if is_hostile else 0.082))) * clampf(p.radius_scale, 0.8, 1.8)
				# Layer 1: Wide accent / hostile danger aura ribbon
				im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
				for i in range(start_i, p.trail_points.size()):
					var idx_rel: int = i - start_i
					var frac: float = float(idx_rel) / float(maxi(1, count - 1))
					var tp: Vector2 = p.trail_points[i]
					var dir2: Vector2 = (p.trail_points[i + 1] - tp) if (i + 1 < p.trail_points.size()) else (tp - p.trail_points[i - 1])
					dir2 = p.dir if dir2.length_squared() < 0.0001 else dir2.normalized()
					var perp2 := Vector2(-dir2.y, dir2.x)
					var hw: float = lerpf(0.006, max_half_w, frac)
					var c_pt := Color(outer_col.r, outer_col.g, outer_col.b, pow(frac, 1.4) * (0.76 if is_hostile else 0.68))
					var pt_y: float = p.trail_heights[i] if i < p.trail_heights.size() else y_vis
					if p.is_lob_aoe:
						var lob_d_tot: float = maxf(0.1, p.lob_start_pos.distance_to(p.lob_target_pos))
						var lf: float = clampf(p.lob_start_pos.distance_to(tp) / lob_d_tot, 0.0, 1.0)
						pt_y = lerpf(p.lob_start_y, p.lob_target_y, lf) + 4.0 * p.lob_arc_height * lf * (1.0 - lf)
					im.surface_set_color(c_pt)
					im.surface_add_vertex(node.to_local(Vector3(tp.x - perp2.x * hw, pt_y, tp.y - perp2.y * hw)))
					im.surface_set_color(c_pt)
					im.surface_add_vertex(node.to_local(Vector3(tp.x + perp2.x * hw, pt_y, tp.y + perp2.y * hw)))
				im.surface_end()
				# Layer 2: Razor-sharp bright white-gold inner calligraphy filament
				im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
				for i in range(start_i, p.trail_points.size()):
					var idx_rel: int = i - start_i
					var frac: float = float(idx_rel) / float(maxi(1, count - 1))
					var tp: Vector2 = p.trail_points[i]
					var dir2: Vector2 = (p.trail_points[i + 1] - tp) if (i + 1 < p.trail_points.size()) else (tp - p.trail_points[i - 1])
					dir2 = p.dir if dir2.length_squared() < 0.0001 else dir2.normalized()
					var perp2 := Vector2(-dir2.y, dir2.x)
					var hw_c: float = lerpf(0.003, max_half_w * 0.34, frac)
					var c_core := Color(lerpf(col.r, 1.0, 0.72), lerpf(col.g, 1.0, 0.72), lerpf(col.b, 1.0, 0.72), pow(frac, 1.2) * 0.94)
					var pt_y2: float = (p.trail_heights[i] if i < p.trail_heights.size() else y_vis) + 0.01
					if p.is_lob_aoe:
						var lob_d_tot2: float = maxf(0.1, p.lob_start_pos.distance_to(p.lob_target_pos))
						var lf2: float = clampf(p.lob_start_pos.distance_to(tp) / lob_d_tot2, 0.0, 1.0)
						pt_y2 = lerpf(p.lob_start_y, p.lob_target_y, lf2) + 4.0 * p.lob_arc_height * lf2 * (1.0 - lf2) + 0.01
					im.surface_set_color(c_core)
					im.surface_add_vertex(node.to_local(Vector3(tp.x - perp2.x * hw_c, pt_y2, tp.y - perp2.y * hw_c)))
					im.surface_set_color(c_core)
					im.surface_add_vertex(node.to_local(Vector3(tp.x + perp2.x * hw_c, pt_y2, tp.y + perp2.y * hw_c)))
				im.surface_end()

	for aid in projectile_nodes.keys():
		if not alive_ids.has(aid):
			if is_instance_valid(projectile_nodes[aid]):
				_release_projectile_visual(projectile_nodes[aid])
			projectile_nodes.erase(aid)

func _projectile_pool_key(p: ProjectileSystem.ProjectileData, model_col: Color) -> String:
	return "%s|%d|%d|%d" % [String(p.weapon_id), 1 if p.parry_count > 0 else 0, 1 if p.unblockable else 0, model_col.to_rgba32()]

func _acquire_projectile_visual(p: ProjectileSystem.ProjectileData) -> Node3D:
	var col: Color = _projectile_color(p.weapon_id, p.parry_count > 0)
	var is_hostile: bool = (p.parry_count == 0 and _is_projectile_hostile(p))
	var fac_col: Color = _get_projectile_faction_trail_color(p)
	var model_col: Color = col.lerp(fac_col, 0.56 if multi_faction_mode else 0.45) if is_hostile else (col.lerp(fac_col, 0.28) if multi_faction_mode else col)
	var pkey: String = _projectile_pool_key(p, model_col)
	if _proj_pools.has(pkey):
		var bucket: Array = _proj_pools[pkey]
		while not bucket.is_empty():
			var reused: Node3D = bucket.pop_back()
			if is_instance_valid(reused):
				reused.visible = true
				reused.scale = Vector3.ONE
				reused.rotation = Vector3.ZERO
				return reused
	var created: Node3D = _create_projectile_visual(p, model_col)
	created.set_meta("proj_pool_key", pkey)
	return created

func _release_projectile_visual(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	var trail_inst: MeshInstance3D = node.get_node_or_null("Trail") as MeshInstance3D
	if trail_inst != null and trail_inst.mesh is ImmediateMesh:
		(trail_inst.mesh as ImmediateMesh).clear_surfaces()
	var pkey: String = String(node.get_meta("proj_pool_key", ""))
	if pkey.is_empty():
		node.queue_free()
		return
	if not _proj_pools.has(pkey):
		_proj_pools[pkey] = []
	var bucket: Array = _proj_pools[pkey]
	if bucket.size() >= PROJ_POOL_MAX_PER_KEY:
		node.queue_free()
		return
	node.visible = false
	bucket.append(node)

func _create_projectile_visual(p: ProjectileSystem.ProjectileData, model_col_override: Color = Color(-1.0, 0.0, 0.0, 0.0)) -> Node3D:
	var model_col: Color = model_col_override
	if model_col.r < 0.0:
		var col: Color = _projectile_color(p.weapon_id, p.parry_count > 0)
		var is_hostile: bool = (p.parry_count == 0 and _is_projectile_hostile(p))
		var fac_col: Color = _get_projectile_faction_trail_color(p)
		model_col = col.lerp(fac_col, 0.56 if multi_faction_mode else 0.45) if is_hostile else (col.lerp(fac_col, 0.28) if multi_faction_mode else col)
	# High-craft sculpted 3D weapon model (dual-tone forged steel + glowing tempered edge + spin halo)
	var root: Node3D = ShurikenMeshKit.build_weapon_node(p.weapon_id, model_col, p.parry_count > 0, true, 1.06)
	root.name = "Proj_%d" % p.attack_id

	# Real-time ground shadow disc for 3D elevation depth readability
	if _shared_proj_shadow_mesh == null:
		_init_shared_vfx_meshes()
	var sh_disc := MeshInstance3D.new()
	sh_disc.name = "GroundShadow"
	sh_disc.mesh = _shared_proj_shadow_mesh
	sh_disc.material_override = _shared_proj_shadow_mat
	sh_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh_disc)

	# Trail Ribbon ImmediateMesh (double-sided luminous calligraphy ribbon)
	var trail := MeshInstance3D.new()
	trail.name = "Trail"
	trail.mesh = ImmediateMesh.new()
	trail.material_override = _shared_proj_trail_mat
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(trail)

	# Unblockable pre-hit danger halo (pulsing crimson-scarlet ring: DO NOT PARRY, DODGE!)
	if p.unblockable:
		var u_ring := MeshInstance3D.new()
		u_ring.name = "UnblockableAura"
		u_ring.mesh = _shared_unblockable_mesh
		u_ring.material_override = _shared_unblockable_mat
		u_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(u_ring)

	return root

static var _weapon_color_cache: Dictionary = {}

func _projectile_color(weapon_id: StringName, is_parried: bool) -> Color:
	if is_parried:
		return Color(1.0, 0.92, 0.45, 1.0)
	if not _weapon_color_cache.has(weapon_id):
		var w := WeaponDefinition.create_default(weapon_id)
		_weapon_color_cache[weapon_id] = w.accent_color
	return _weapon_color_cache[weapon_id] as Color

func _sync_smoke_clouds(match_ctrl: MatchController, is_first_person: bool = false) -> void:
	var proj_sys: ProjectileSystem = match_ctrl.proj_sys
	var current_tick: int = match_ctrl.sim_tick
	var lp_pos: Vector2 = match_ctrl.player_actor.pos if match_ctrl.player_actor != null else Vector2(1e6, 1e6)
	var alive_ids: Dictionary = {}
	for sc: ProjectileSystem.SmokeCloudData in proj_sys.smoke_clouds:
		if not sc.alive:
			continue
		alive_ids[sc.smoke_id] = true
		var node: Node3D = smoke_nodes.get(sc.smoke_id, null)
		if node == null or not is_instance_valid(node):
			# Unit-radius (1.0m) base mesh scaled smoothly to match live expanding sc.radius!
			node = _acquire_smoke_visual()
			if node.get_parent() == null:
				add_child(node)
			smoke_nodes[sc.smoke_id] = node
		node.position = Vector3(sc.pos.x, sc.pos_y + 0.95, sc.pos.y)
		node.rotation.y += 0.012
		var total_l: float = maxf(1.0, float(sc.expire_tick - sc.spawn_tick))
		var life_rem: float = float(maxi(0, sc.expire_tick - current_tick))
		var t: float = clampf(1.0 - (life_rem / total_l), 0.0, 1.0)
		# Smooth dissipation fade during the final 35% of expansion
		var fade_out: float = 1.0 - smoothstep(0.62, 1.0, t)
		var r: float = maxf(0.25, sc.radius)
		node.scale = Vector3(r, lerpf(0.65, 1.05, t), r)
		# FPV near-camera wisp fade so standing inside smoke doesn't blind the player's own face!
		var fp_wisp_mult: float = 1.0
		if is_first_person:
			var dist_lp: float = sc.pos.distance_to(lp_pos)
			if dist_lp < r + 1.8:
				fp_wisp_mult = lerpf(0.16, 1.0, clampf((dist_lp - r) / 1.8, 0.0, 1.0))
		for child in node.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D:
				var m: StandardMaterial3D = child.material_override
				var base_a: float = float(child.get_meta("base_alpha", 0.42))
				var w_mult: float = fp_wisp_mult if bool(child.get_meta("is_wisp", false)) else 1.0
				m.albedo_color.a = base_a * fade_out * w_mult

	for sid in smoke_nodes.keys():
		if not alive_ids.has(sid):
			if is_instance_valid(smoke_nodes[sid]):
				_release_smoke_visual(smoke_nodes[sid])
			smoke_nodes.erase(sid)

func _acquire_smoke_visual() -> Node3D:
	while not _smoke_pool.is_empty():
		var reused: Node3D = _smoke_pool.pop_back()
		if is_instance_valid(reused):
			reused.visible = true
			reused.rotation = Vector3.ZERO
			return reused
	return _create_smoke_visual(1.0)

func _release_smoke_visual(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	if _smoke_pool.size() >= SMOKE_POOL_MAX:
		node.queue_free()
		return
	node.visible = false
	_smoke_pool.append(node)

func _create_fuma_blade_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Swept curved crescent scythe blade extending from hub (0.12m) out to tip (0.40m)
	var pts: Array[Vector2] = [
		Vector2(0.11, -0.045),
		Vector2(0.24, -0.055),
		Vector2(0.35, 0.035),
		Vector2(0.41, 0.165),
		Vector2(0.27, 0.095),
		Vector2(0.13, 0.040),
	]
	var c := Vector3(0.22, 0.025, 0.02)
	for i in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		st.add_vertex(c)
		st.add_vertex(Vector3(p0.x, 0.0, p0.y))
		st.add_vertex(Vector3(p1.x, 0.0, p1.y))
		st.add_vertex(Vector3(c.x, -0.02, c.z))
		st.add_vertex(Vector3(p1.x, 0.0, p1.y))
		st.add_vertex(Vector3(p0.x, 0.0, p0.y))
	st.generate_normals()
	return st.commit()

func _create_smoke_visual(radius: float) -> Node3D:
	if _shared_smoke_pool_mesh == null:
		_init_shared_vfx_meshes()
	# Stylized Sumi-e Ink Domain: ground calligraphy ink pool + glowing ink boundary ring + swirling low mist wisps
	var root := Node3D.new()

	# 1. Dark indigo-black ink wash pool flat on courtyard stones
	var pool := MeshInstance3D.new()
	pool.mesh = _shared_smoke_pool_mesh
	pool.scale = Vector3(radius, 1.0, radius)
	pool.position = Vector3(0.0, -0.92, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.04, 0.06, 0.09, 0.52)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.roughness = 0.92
	pool.material_override = pmat
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.set_meta("base_alpha", 0.52)
	root.add_child(pool)

	# 2. Glowing sumi-e ink mist rim (expands cleanly with logical radius!)
	var rim := MeshInstance3D.new()
	rim.mesh = _shared_smoke_rim_mesh
	rim.scale = Vector3(radius, 0.18, radius)
	rim.position = Vector3(0.0, -0.89, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.42, 0.78, 0.88, 0.50)
	rmat.emission_enabled = true
	rmat.emission = Color(0.38, 0.76, 0.88)
	rmat.emission_energy_multiplier = 1.15
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim.material_override = rmat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.set_meta("base_alpha", 0.50)
	root.add_child(rim)

	# 3. Subtle low ground-hugging ink wisps (never obscures enemy visibility!)
	var wisp_offsets: Array[Vector3] = [
		Vector3(0.0, -0.82, 0.0),
		Vector3(radius * 0.36, -0.84, radius * 0.22),
		Vector3(-radius * 0.36, -0.84, -radius * 0.24),
	]
	for i in range(wisp_offsets.size()):
		var mi := MeshInstance3D.new()
		mi.mesh = _shared_smoke_wisp0_mesh if i == 0 else _shared_smoke_wisp1_mesh
		mi.scale = Vector3(radius, 1.0, radius)
		mi.position = wisp_offsets[i]
		mi.rotation.y = float(i) * 1.4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.14, 0.18, 0.16)
		mat.emission_enabled = true
		mat.emission = Color(0.20, 0.38, 0.46)
		mat.emission_energy_multiplier = 0.42
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.96
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("base_alpha", 0.16)
		mi.set_meta("is_wisp", true)
		root.add_child(mi)
	return root

func _update_dynamic_beams(match_ctrl: MatchController, is_first_person: bool = false) -> void:
	split_trigger_optimal = false
	if beam_mesh == null:
		return
	beam_mesh.clear_surfaces()
	var vsys: VisionSystem = match_ctrl.vision_sys
	var fow_on: bool = (vsys != null and vsys.enabled)
	var viewer_party: int = match_ctrl.get_player_party_id()
	var has_ripples: bool = fow_on and not vsys.viewer_sound_ripples.is_empty()
	var surface_started: bool = false

	# Fog-of-War unseen enemy sound ripples (subtle crimson/silver water-ink rings above fog veil!)
	if has_ripples:
		beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		surface_started = true
		for rp: Dictionary in vsys.viewer_sound_ripples:
			var age: int = match_ctrl.sim_tick - int(rp["tick"])
			var frac: float = clampf(float(age) / 36.0, 0.0, 1.0)
			var r_cur: float = lerpf(0.32, float(rp["radius"]) * 1.45, sqrt(frac))
			var alpha_r: float = (1.0 - frac) * 0.78
			var is_loud: bool = rp["kind"] in [&"throw", &"melee", &"impact", &"clash"]
			var r_col: Color = Color(0.96, 0.36, 0.28, alpha_r) if is_loud else Color(0.76, 0.86, 0.94, alpha_r * 0.75)
			var rp_pos: Vector2 = rp["pos"]
			var rp_y: float = ((match_ctrl.arena.get_ground_height(rp_pos) if match_ctrl.arena != null else 0.0) + 0.14) if vsys.fog_mode == &"blind_back" else 3.04
			const R_SEGS: int = 24
			for ri in range(R_SEGS):
				var a0: float = float(ri) * TAU / float(R_SEGS)
				var a1: float = float(ri + 1) * TAU / float(R_SEGS)
				beam_mesh.surface_set_color(r_col)
				beam_mesh.surface_add_vertex(Vector3(rp_pos.x + cos(a0) * r_cur, rp_y, rp_pos.y + sin(a0) * r_cur))
				beam_mesh.surface_set_color(r_col)
				beam_mesh.surface_add_vertex(Vector3(rp_pos.x + cos(a1) * r_cur, rp_y, rp_pos.y + sin(a1) * r_cur))

	for p: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
		if not p.alive:
			continue
		var is_split_mother: bool = p.is_split and (not p.is_split_child) and (not _is_projectile_hostile(p))
		if not p.is_lob_aoe and not p.is_wire and not (p.is_delayed and p.delay_phase == 1) and not is_split_mother:
			continue
		if fow_on and _is_projectile_hostile(p):
			if not vsys.can_party_see_point(viewer_party, p.pos, match_ctrl.actors, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode):
				if not (p.is_lob_aoe and vsys.can_party_see_point(viewer_party, p.lob_target_pos, match_ctrl.actors, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode)):
					continue
		# High-contrast public landing warning ring & converging timing circle for Lobbed Meteor AOE!
		if p.is_lob_aoe:
			if not surface_started:
				beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
				surface_started = true
			var tgt: Vector2 = p.lob_target_pos
			var rad: float = maxf(0.5, p.blast_radius)
			var prog: float = clampf(float(p.lob_elapsed_ticks) / float(maxi(1, p.lob_total_ticks)), 0.0, 1.0)
			var hostile_m: bool = _is_projectile_hostile(p)
			var outer_c: Color = Color(1.0, 0.24, 0.16, 0.94) if hostile_m else (Color(1.0, 0.80, 0.32, 0.94) if p.is_charged else Color(1.0, 0.56, 0.24, 0.90))
			var inner_c: Color = Color(1.0, 0.88, 0.44, lerpf(0.45, 0.98, prog))
			var segs: int = 36
			var fill_r: float = maxf(0.08, rad * prog)
			var shrink_r: float = maxf(0.10, rad * (1.0 - prog))
			for si in range(segs):
				var a0: float = float(si) * TAU / float(segs)
				var a1: float = float(si + 1) * TAU / float(segs)
				var c0 := Vector2(cos(a0), sin(a0))
				var c1 := Vector2(cos(a1), sin(a1))
				# Exact authoritative outer lethal perimeter
				beam_mesh.surface_set_color(outer_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x + c0.x * rad, 0.09, tgt.y + c0.y * rad))
				beam_mesh.surface_set_color(outer_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x + c1.x * rad, 0.09, tgt.y + c1.y * rad))
				# Expanding impact timer ring (reaches outer edge at exact impact tick!)
				beam_mesh.surface_set_color(inner_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x + c0.x * fill_r, 0.10, tgt.y + c0.y * fill_r))
				beam_mesh.surface_set_color(inner_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x + c1.x * fill_r, 0.10, tgt.y + c1.y * fill_r))
				# Inner converging drop ring
				if si % 2 == 0:
					beam_mesh.surface_set_color(Color(outer_c.r, outer_c.g, outer_c.b, 0.55))
					beam_mesh.surface_add_vertex(Vector3(tgt.x + c0.x * shrink_r, 0.08, tgt.y + c0.y * shrink_r))
					beam_mesh.surface_set_color(Color(outer_c.r, outer_c.g, outer_c.b, 0.55))
					beam_mesh.surface_add_vertex(Vector3(tgt.x + c1.x * shrink_r, 0.08, tgt.y + c1.y * shrink_r))
			# Center impact X mark & subtle vertical drop-shadow tether
			for cross_v: Vector2 in [Vector2(0.32, 0.32), Vector2(0.32, -0.32)]:
				beam_mesh.surface_set_color(inner_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x - cross_v.x, 0.11, tgt.y - cross_v.y))
				beam_mesh.surface_set_color(inner_c)
				beam_mesh.surface_add_vertex(Vector3(tgt.x + cross_v.x, 0.11, tgt.y + cross_v.y))
			beam_mesh.surface_set_color(Color(outer_c.r, outer_c.g, outer_c.b, 0.28))
			beam_mesh.surface_add_vertex(Vector3(p.pos.x, p.lob_current_y, p.pos.y))
			beam_mesh.surface_set_color(Color(outer_c.r, outer_c.g, outer_c.b, 0.08))
			beam_mesh.surface_add_vertex(Vector3(p.pos.x, 0.05, p.pos.y))
			if is_first_person:
				# FPV vertical translucent landing beacon pillar so horizon-level view reads exact impact distance!
				var tgt_gy_m: float = match_ctrl.arena.get_ground_height(tgt) if match_ctrl.arena != null else 0.0
				var beacon_h: float = 2.6 if p.is_charged else 2.1
				for bi in range(4):
					var ba: float = float(bi) * (TAU * 0.25)
					var bx: float = cos(ba) * 0.14
					var bz: float = sin(ba) * 0.14
					beam_mesh.surface_set_color(Color(inner_c.r, inner_c.g, inner_c.b, 0.72))
					beam_mesh.surface_add_vertex(Vector3(tgt.x + bx, tgt_gy_m + 0.10, tgt.y + bz))
					beam_mesh.surface_set_color(Color(outer_c.r, outer_c.g, outer_c.b, 0.06))
					beam_mesh.surface_add_vertex(Vector3(tgt.x + bx, tgt_gy_m + beacon_h, tgt.y + bz))
			continue
		# Split shuriken optimal lateral trigger visual indicator (helps FPV depth judgment!)
		if is_split_mother:
			var best_lat: float = 999.0
			for a_t: NinjaController in match_ctrl.actors:
				if a_t == null or not a_t.is_alive() or a_t.actor_id == p.current_owner_id:
					continue
				if not match_ctrl.is_ffa_mode and a_t.team_id == p.owner_team_id:
					continue
				if fow_on and not vsys.can_party_see_actor(viewer_party, a_t, match_ctrl.actors, match_ctrl.arena, match_ctrl.proj_sys, match_ctrl.is_ffa_mode, match_ctrl.sim_tick):
					continue
				var rel_e: Vector2 = a_t.pos - p.pos
				var fwd_d: float = rel_e.dot(p.dir)
				var lat_d: float = absf(rel_e.x * (-p.dir.y) + rel_e.y * p.dir.x)
				if absf(fwd_d) <= 1.05 and lat_d <= 2.8:
					best_lat = minf(best_lat, lat_d)
			if best_lat <= 2.8:
				split_trigger_optimal = true
				if not surface_started:
					beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
					surface_started = true
				var sp_pulse: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.032)
				var sp_c := Color(0.95, 0.56, 1.0, sp_pulse)
				var sp_r: float = 0.52
				var perp_s := Vector2(-p.dir.y, p.dir.x)
				beam_mesh.surface_set_color(sp_c)
				beam_mesh.surface_add_vertex(Vector3(p.pos.x - perp_s.x * sp_r, p.pos_y, p.pos.y - perp_s.y * sp_r))
				beam_mesh.surface_set_color(sp_c)
				beam_mesh.surface_add_vertex(Vector3(p.pos.x + perp_s.x * sp_r, p.pos_y, p.pos.y + perp_s.y * sp_r))
				beam_mesh.surface_set_color(Color(1.0, 0.90, 0.45, sp_pulse))
				beam_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y - 0.36, p.pos.y))
				beam_mesh.surface_set_color(Color(1.0, 0.90, 0.45, sp_pulse))
				beam_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y + 0.36, p.pos.y))
			continue
		# Taut silver wire connecting thrower hand to wired kunai (+ pulsing anchor ring when anchored!)
		if p.is_wire:
			var owner_ctrl: NinjaController = null
			for a: NinjaController in match_ctrl.actors:
				if a.actor_id == p.original_shooter_id:
					owner_ctrl = a
					break
			if owner_ctrl != null:
				if not surface_started:
					beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
					surface_started = true
				var owner_pos: Vector2 = owner_ctrl.pos
				var wire_origin_3d := Vector3(owner_pos.x, owner_ctrl.pos_y + 1.0, owner_pos.y)
				if is_first_person and owner_ctrl.actor_id == 1:
					var ofwd: Vector2 = owner_ctrl.facing_dir.normalized() if owner_ctrl.facing_dir.length_squared() > 0.001 else Vector2(0.0, -1.0)
					var oright := Vector2(-ofwd.y, ofwd.x)
					var hand2: Vector2 = owner_pos + oright * 0.24 + ofwd * 0.22
					wire_origin_3d = Vector3(hand2.x, owner_ctrl.pos_y + 1.30, hand2.y)
				var wire_col := Color(1.0, 0.96, 0.72, 0.95) if (p.wire_phase == 2 or owner_ctrl.is_wire_holding) else Color(0.84, 0.92, 1.0, 0.90)
				beam_mesh.surface_set_color(wire_col)
				beam_mesh.surface_add_vertex(wire_origin_3d)
				beam_mesh.surface_set_color(wire_col)
				beam_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y, p.pos.y))
				if p.wire_phase == 1:
					var pulse_w: float = 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.016)
					var ring_col := Color(1.0, 0.90, 0.45, pulse_w) if owner_ctrl.is_wire_holding else Color(0.76, 0.92, 1.0, pulse_w)
					var anchor_r: float = 0.42 if owner_ctrl.is_wire_holding else 0.34
					var ring_y: float = (match_ctrl.arena.get_ground_height(p.pos) if match_ctrl.arena != null else 0.0) + 0.14
					const W_SEGS: int = 16
					for wi in range(W_SEGS):
						var wa0: float = float(wi) * TAU / float(W_SEGS)
						var wa1: float = float(wi + 1) * TAU / float(W_SEGS)
						beam_mesh.surface_set_color(ring_col)
						beam_mesh.surface_add_vertex(Vector3(p.pos.x + cos(wa0) * anchor_r, ring_y, p.pos.y + sin(wa0) * anchor_r))
						beam_mesh.surface_set_color(ring_col)
						beam_mesh.surface_add_vertex(Vector3(p.pos.x + cos(wa1) * anchor_r, ring_y, p.pos.y + sin(wa1) * anchor_r))

		# Delay shuriken hover laser lock-on telegraph (3D elevation-aware!)
		if p.is_delayed and p.delay_phase == 1:
			if not surface_started:
				beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
				surface_started = true
			var end_pt: Vector2 = p.pos + p.delay_lock_dir * 16.0
			var wh := match_ctrl.arena.sweep_circle_terrain_3d(p.pos, p.pos_y, end_pt, p.pos_y, p.radius)
			if wh.hit:
				end_pt = wh.point
			var pulse: float = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.028)
			beam_mesh.surface_set_color(Color(1.0, 0.86, 0.30, pulse))
			beam_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y, p.pos.y))
			beam_mesh.surface_set_color(Color(0.95, 0.28, 0.22, pulse * 0.7))
			beam_mesh.surface_add_vertex(Vector3(end_pt.x, p.pos_y, end_pt.y))
			if is_first_person:
				var dc_g := Color(1.0, 0.92, 0.44, pulse)
				beam_mesh.surface_set_color(dc_g)
				beam_mesh.surface_add_vertex(Vector3(end_pt.x, p.pos_y - 0.22, end_pt.y))
				beam_mesh.surface_set_color(dc_g)
				beam_mesh.surface_add_vertex(Vector3(end_pt.x, p.pos_y + 0.22, end_pt.y))
	if surface_started:
		beam_mesh.surface_end()

func _sync_pickups(match_ctrl: MatchController, delta: float) -> void:
	var proj_sys: ProjectileSystem = match_ctrl.proj_sys
	var vsys: VisionSystem = match_ctrl.vision_sys
	var fow_on: bool = (vsys != null and vsys.enabled)
	var viewer_party: int = match_ctrl.get_player_party_id()
	var alive_ids: Dictionary = {}
	for pk: ProjectileSystem.PickupData in proj_sys.pickups:
		if not pk.alive:
			continue
		alive_ids[pk.pickup_id] = true
		var node: Node3D = pickup_nodes.get(pk.pickup_id, null)
		if node == null or not is_instance_valid(node):
			node = _create_pickup_visual(pk)
			add_child(node)
			pickup_nodes[pk.pickup_id] = node
		var is_my_w: bool = (pickup_beacon_weapon_id != &"" and pk.weapon_id == pickup_beacon_weapon_id)
		var pk_vis: bool = (
			not fow_on
			or is_my_w
			or vsys.can_party_see_point(viewer_party, pk.pos, match_ctrl.actors, match_ctrl.arena, proj_sys, match_ctrl.is_ffa_mode)
		)
		node.visible = pk_vis
		if not pk_vis:
			continue
		var bob: float = 0.04 * sin(Time.get_ticks_msec() * 0.005 + float(pk.pickup_id))
		var pk_gy: float = match_ctrl.arena.get_ground_height(pk.pos) if match_ctrl.arena != null else 0.0
		node.position = Vector3(pk.pos.x, pk_gy + 0.22 + bob, pk.pos.y)
		node.rotation.y += delta * 2.6
		var beacon_n: Node3D = node.get_node_or_null("PickupBeacon")
		if beacon_n != null:
			var match_beacon: bool = quest_pickup_beacons_enabled and (pickup_beacon_weapon_id == &"" or pk.weapon_id == pickup_beacon_weapon_id)
			beacon_n.visible = match_beacon
			if match_beacon:
				beacon_n.position.y = 0.86 + 0.14 * sin(Time.get_ticks_msec() * 0.011 + float(pk.pickup_id))

	for pid in pickup_nodes.keys():
		if not alive_ids.has(pid):
			if is_instance_valid(pickup_nodes[pid]):
				pickup_nodes[pid].queue_free()
			pickup_nodes.erase(pid)

func _get_item_color(item_id: StringName) -> Color:
	var cfg: ArenaItemConfig = _item_cfg if _item_cfg != null else ArenaItemConfig.load_default()
	return cfg.get_item_meta(item_id).get("color", Color(0.95, 0.85, 0.45, 1.0))

func _sync_arena_items(item_sys: ArenaItemSystem, sim_tick: int, delta: float) -> void:
	if item_sys == null:
		return
	var alive_uids: Dictionary = {}
	for it: ArenaItemSystem.ArenaItemData in item_sys.items:
		if not it.alive:
			continue
		alive_uids[it.item_uid] = true
		var node: Node3D = item_nodes.get(it.item_uid, null)
		if node == null or not is_instance_valid(node):
			node = _create_arena_item_visual(it)
			add_child(node)
			item_nodes[it.item_uid] = node

		var it_gy: float = _last_arena_ref.get_ground_height(it.pos) if _last_arena_ref != null else 0.0
		node.position = Vector3(it.pos.x, it_gy, it.pos.y)
		var ring_outer: Node3D = node.get_node_or_null("OuterRing")
		var ring_inner: Node3D = node.get_node_or_null("InnerRing")
		var body: Node3D = node.get_node_or_null("RelicBody")

		if it.state == ArenaItemSystem.ItemState.TELEGRAPH:
			var span: float = maxf(1.0, float(it.ready_tick - it.telegraph_start_tick))
			var prog: float = clampf(float(sim_tick - it.telegraph_start_tick) / span, 0.0, 1.0)
			if ring_outer != null:
				ring_outer.rotation.y += delta * 1.4
				ring_outer.scale = Vector3(1.15, 0.2, 1.15)
			if ring_inner != null:
				ring_inner.visible = true
				var shrink: float = lerpf(1.65, 0.42, prog)
				ring_inner.scale = Vector3(shrink, 0.25, shrink)
				ring_inner.rotation.y -= delta * 2.8
			if body != null:
				body.position.y = lerpf(0.30, 0.95, prog)
				body.scale = Vector3.ONE * lerpf(0.45, 0.85, prog)
				body.rotation.y += delta * 3.2
		else:
			if ring_outer != null:
				ring_outer.rotation.y += delta * 2.0
				var pulse: float = 0.95 + 0.10 * sin(Time.get_ticks_msec() * 0.008)
				ring_outer.scale = Vector3(pulse, 0.22, pulse)
			if ring_inner != null:
				ring_inner.visible = false
			if body != null:
				var bob: float = 0.10 * sin(Time.get_ticks_msec() * 0.0055 + float(it.item_uid))
				body.position.y = 0.98 + bob
				body.scale = Vector3.ONE * 1.12
				body.rotation.y += delta * 2.4

	for uid in item_nodes.keys():
		if not alive_uids.has(uid):
			if is_instance_valid(item_nodes[uid]):
				item_nodes[uid].queue_free()
			item_nodes.erase(uid)

func _create_arena_item_visual(it: ArenaItemSystem.ArenaItemData) -> Node3D:
	var root := Node3D.new()
	root.name = "ArenaItem_%d" % it.item_uid
	var col: Color = _get_item_color(it.item_id)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(col.r, col.g, col.b, 0.85)
	ring_mat.emission_enabled = true
	ring_mat.emission = col
	ring_mat.emission_energy_multiplier = 2.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var outer_ring := MeshInstance3D.new()
	outer_ring.name = "OuterRing"
	var otm := TorusMesh.new()
	otm.inner_radius = 0.72
	otm.outer_radius = 0.82
	otm.rings = 28
	otm.ring_segments = 6
	outer_ring.mesh = otm
	outer_ring.position = Vector3(0.0, 0.05, 0.0)
	outer_ring.material_override = ring_mat
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outer_ring)

	var inner_ring := MeshInstance3D.new()
	inner_ring.name = "InnerRing"
	var itm := TorusMesh.new()
	itm.inner_radius = 0.52
	itm.outer_radius = 0.62
	itm.rings = 24
	itm.ring_segments = 6
	inner_ring.mesh = itm
	inner_ring.position = Vector3(0.0, 0.07, 0.0)
	inner_ring.material_override = ring_mat
	inner_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inner_ring)

	# Soft tapered translucent moonlit spirit beam announcing shrine relic descent (never obscures altar)
	var beam_pillar := MeshInstance3D.new()
	beam_pillar.name = "SpiritBeam"
	var bpm := CylinderMesh.new()
	bpm.top_radius = 0.04
	bpm.bottom_radius = 0.36
	bpm.height = 2.2
	bpm.radial_segments = 16
	bpm.cap_top = false
	bpm.cap_bottom = false
	beam_pillar.mesh = bpm
	beam_pillar.position = Vector3(0.0, 1.15, 0.0)
	var bp_mat := StandardMaterial3D.new()
	bp_mat.albedo_color = Color(col.r, col.g, col.b, 0.095)
	bp_mat.emission_enabled = true
	bp_mat.emission = col
	bp_mat.emission_energy_multiplier = 1.05
	bp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_pillar.material_override = bp_mat
	beam_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beam_pillar)

	# Elevated floating 3D shrine relic (y ~ 0.98m) — unmistakably distinct from ground shuriken pickups!
	var body := Node3D.new()
	body.name = "RelicBody"
	body.position = Vector3(0.0, 0.95, 0.0)
	root.add_child(body)

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = col
	core_mat.emission_enabled = true
	core_mat.emission = col
	core_mat.emission_energy_multiplier = 2.8
	core_mat.roughness = 0.25
	core_mat.metallic = 0.55

	match it.item_id:
		ArenaItemConfig.ITEM_MIRROR:
			# Golden vertical moon mirror halo
			var halo := MeshInstance3D.new()
			var htm := TorusMesh.new()
			htm.inner_radius = 0.22
			htm.outer_radius = 0.30
			htm.rings = 24
			htm.ring_segments = 8
			halo.mesh = htm
			halo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			halo.material_override = core_mat
			body.add_child(halo)
			var orb := MeshInstance3D.new()
			var om := SphereMesh.new(); om.radius = 0.12; om.height = 0.24
			orb.mesh = om
			orb.material_override = core_mat
			body.add_child(orb)
		ArenaItemConfig.ITEM_SPRING:
			# Jade gourd bottle (two stacked spheres)
			var bot := MeshInstance3D.new()
			var s1 := SphereMesh.new(); s1.radius = 0.20; s1.height = 0.36
			bot.mesh = s1
			bot.position = Vector3(0.0, -0.10, 0.0)
			bot.material_override = core_mat
			body.add_child(bot)
			var top := MeshInstance3D.new()
			var s2 := SphereMesh.new(); s2.radius = 0.13; s2.height = 0.24
			top.mesh = s2
			top.position = Vector3(0.0, 0.16, 0.0)
			top.material_override = core_mat
			body.add_child(top)
		ArenaItemConfig.ITEM_INK_JAR:
			# Dark indigo ink jar with glowing seal ring
			var jar := MeshInstance3D.new()
			var jm := CylinderMesh.new(); jm.top_radius = 0.12; jm.bottom_radius = 0.20; jm.height = 0.44
			jar.mesh = jm
			jar.material_override = core_mat
			body.add_child(jar)
		_:
			# Standing sumi-e shrine talisman scroll + crossing diamond crest (Gale / Overcharge / Breaker)
			var paper := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.28, 0.56, 0.05)
			paper.mesh = pm
			paper.material_override = core_mat
			body.add_child(paper)
			var trim := MeshInstance3D.new()
			var tm2 := BoxMesh.new(); tm2.size = Vector3(0.36, 0.08, 0.09)
			trim.mesh = tm2
			trim.position = Vector3(0.0, 0.26, 0.0)
			trim.material_override = core_mat
			body.add_child(trim)
			var crest := MeshInstance3D.new()
			var cm2 := BoxMesh.new(); cm2.size = Vector3(0.18, 0.18, 0.12)
			crest.mesh = cm2
			crest.rotation_degrees = Vector3(0.0, 0.0, 45.0)
			crest.material_override = core_mat
			body.add_child(crest)

	return root

func _create_pickup_visual(pk: ProjectileSystem.PickupData) -> Node3D:
	var root := Node3D.new()
	var col: Color = _projectile_color(pk.weapon_id, false)

	# Clear pulsing ground pickup ring (visibly distinct from airborne lethal projectiles)
	if _shared_pickup_ring_mesh == null:
		_init_shared_vfx_meshes()
	var ring := MeshInstance3D.new()
	ring.mesh = _shared_pickup_ring_mesh
	ring.scale = Vector3(1.0, 0.16, 1.0)
	ring.position.y = -0.17
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.78)
	rmat.emission_enabled = true
	rmat.emission = col
	rmat.emission_energy_multiplier = 1.25
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# Authentic sculpted 1:1 weapon model matching the exact dropped weapon!
	var weapon_model: Node3D = ShurikenMeshKit.build_weapon_node(pk.weapon_id, col, false, false, 0.90)
	weapon_model.rotation_degrees = Vector3(28.0, 0.0, 16.0)
	root.add_child(weapon_model)

	# Diegetic floating gold beacon chevron above dropped pickup (visible when player is out of ammo in quest!)
	var beacon := MeshInstance3D.new()
	beacon.name = "PickupBeacon"
	beacon.mesh = _shared_pickup_beacon_mesh
	beacon.position = Vector3(0.0, 0.92, 0.0)
	beacon.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	beacon.material_override = _shared_pickup_beacon_mat
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visible = quest_pickup_beacons_enabled
	root.add_child(beacon)
	return root

func _spawn_spark_burst(pos: Vector3, col: Color, scale_mult: float, duration: float) -> void:
	if _shared_spark_mesh == null:
		_init_shared_vfx_meshes()
	var pooled: Dictionary = _pool_pop(&"spark")
	var root: Node3D
	var mat: StandardMaterial3D
	var sparks: Array
	if not pooled.is_empty():
		root = pooled["node"]
		mat = pooled["mat"]
		sparks = pooled["sparks"]
	else:
		root = Node3D.new()
		add_child(root)
		mat = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 3.2
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sparks = []
		for _i in range(6):
			var sp := MeshInstance3D.new()
			sp.mesh = _shared_spark_mesh
			sp.material_override = mat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sp)
			sparks.append(sp)
		_vfx_pool_created += 1

	root.position = pos
	root.scale = Vector3(scale_mult, scale_mult, scale_mult)
	mat.albedo_color = col
	mat.emission = col
	for i in range(sparks.size()):
		var sp_n: MeshInstance3D = sparks[i]
		var ang: float = float(i) * (TAU / 6.0) + randf_range(-0.2, 0.2)
		sp_n.rotation = Vector3(randf_range(-0.4, 0.4), ang, 0.0)
		sp_n.position = Vector3(sin(ang), 0.0, cos(ang)) * 0.18

	transient_vfx.append({
		"node": root,
		"life": duration,
		"max_life": duration,
		"type": &"spark",
		"mat": mat,
		"sparks": sparks,
		"base_scale": scale_mult,
		"pool_key": &"spark",
	})

func _spawn_parry_ring(pos: Vector3, col: Color) -> void:
	if _shared_parry_ring_mesh == null:
		_init_shared_vfx_meshes()
	var pooled: Dictionary = _pool_pop(&"ring")
	var ring: MeshInstance3D
	var mat: StandardMaterial3D
	if not pooled.is_empty():
		ring = pooled["node"]
		mat = pooled["mat"]
	else:
		ring = MeshInstance3D.new()
		ring.mesh = _shared_parry_ring_mesh
		mat = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 3.8
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_vfx_pool_created += 1

	ring.position = pos
	ring.scale = Vector3(0.5, 0.25, 0.5)
	mat.albedo_color = col
	mat.emission = col
	transient_vfx.append({
		"node": ring,
		"life": 0.26,
		"max_life": 0.26,
		"type": &"ring",
		"mat": mat,
		"pool_key": &"ring",
	})

func _spawn_dodge_afterimage(pos: Vector3, dir2: Vector2, col: Color, duration: float) -> void:
	# Stylized Sumi-e ninja dash silhouette (hooded head + leaning haori torso + ground ink ring)
	if _shared_ghost_body_mesh == null:
		_init_shared_vfx_meshes()
	var pooled: Dictionary = _pool_pop(&"ghost")
	var root: Node3D
	var mat: StandardMaterial3D
	if not pooled.is_empty():
		root = pooled["node"]
		mat = pooled["mat"]
	else:
		root = Node3D.new()
		mat = StandardMaterial3D.new()
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 0.95
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		var body := MeshInstance3D.new()
		body.mesh = _shared_ghost_body_mesh
		body.position = Vector3(0.0, 0.62, 0.0)
		body.rotation.x = 0.36
		body.material_override = mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)

		var hd := MeshInstance3D.new()
		hd.mesh = _shared_ghost_head_mesh
		hd.position = Vector3(0.0, 1.18, 0.22)
		hd.material_override = mat
		hd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hd)

		var ring := MeshInstance3D.new()
		ring.mesh = _shared_ghost_ring_mesh
		ring.position = Vector3(0.0, 0.04, 0.0)
		ring.scale = Vector3(1.0, 0.16, 1.0)
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)

		add_child(root)
		_vfx_pool_created += 1

	root.position = pos
	root.rotation.y = atan2(dir2.x, dir2.y) if dir2.length_squared() > 0.001 else 0.0
	mat.albedo_color = col
	mat.emission = col
	transient_vfx.append({
		"node": root,
		"life": duration,
		"max_life": duration,
		"type": &"ghost",
		"mat": mat,
		"pool_key": &"ghost",
	})

func _spawn_lethal_trajectory_ghost(trail: Array[Vector2]) -> void:
	if trail.size() < 2:
		return
	var pooled: Dictionary = _pool_pop(&"lethal_trail")
	var mi: MeshInstance3D
	var im: ImmediateMesh
	var mat: StandardMaterial3D
	if not pooled.is_empty():
		mi = pooled["node"]
		im = pooled["im"]
		mat = pooled["mat"]
		im.clear_surfaces()
		mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	else:
		mi = MeshInstance3D.new()
		im = ImmediateMesh.new()
		mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mi.mesh = im
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_vfx_pool_created += 1

	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var cnt: int = trail.size()
	for i in range(cnt):
		var frac: float = float(i) / float(maxi(1, cnt - 1))
		var pt: Vector2 = trail[i]
		var d2: Vector2 = (trail[i + 1] - pt) if (i + 1 < cnt) else (pt - trail[i - 1])
		d2 = d2.normalized() if d2.length_squared() > 1e-6 else Vector2(1.0, 0.0)
		var perp := Vector2(-d2.y, d2.x)
		var hw: float = lerpf(0.03, 0.11, frac)
		var col := Color(1.0, lerpf(0.22, 0.72, frac), lerpf(0.16, 0.36, frac), lerpf(0.32, 0.92, frac))
		im.surface_set_color(col)
		im.surface_add_vertex(Vector3(pt.x - perp.x * hw, 0.96, pt.y - perp.y * hw))
		im.surface_set_color(col)
		im.surface_add_vertex(Vector3(pt.x + perp.x * hw, 0.96, pt.y + perp.y * hw))
	im.surface_end()

	transient_vfx.append({
		"node": mi,
		"im": im,
		"life": 1.85,
		"max_life": 1.85,
		"type": &"lethal_trail",
		"mat": mat,
		"pool_key": &"lethal_trail",
	})

func _spawn_meteor_impact_vfx(world_pos: Vector2, blast_radius: float, is_charged: bool) -> void:
	if _shared_meteor_wave_mesh == null:
		_init_shared_vfx_meshes()
	var pt3 := Vector3(world_pos.x, 0.12, world_pos.y)
	var col_main := Color(1.0, 0.72, 0.24, 1.0) if is_charged else Color(1.0, 0.46, 0.18, 1.0)
	_spawn_spark_burst(Vector3(world_pos.x, 0.65, world_pos.y), col_main, 2.3 if is_charged else 1.7, 0.40)

	# 1:1 authoritative blast perimeter shockwave torus
	var p_wave: Dictionary = _pool_pop(&"meteor_wave")
	var ring: MeshInstance3D
	var rmat: StandardMaterial3D
	if not p_wave.is_empty():
		ring = p_wave["node"]
		rmat = p_wave["mat"]
	else:
		ring = MeshInstance3D.new()
		ring.mesh = _shared_meteor_wave_mesh
		rmat = StandardMaterial3D.new()
		rmat.emission_enabled = true
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_vfx_pool_created += 1

	ring.position = pt3
	ring.scale = Vector3(0.35, 0.24, 0.35)
	rmat.albedo_color = Color(col_main.r, col_main.g, col_main.b, 0.92)
	rmat.emission = col_main
	rmat.emission_energy_multiplier = 3.2 if is_charged else 2.5
	transient_vfx.append({
		"node": ring,
		"life": 0.34,
		"max_life": 0.34,
		"type": &"meteor_wave",
		"mat": rmat,
		"target_radius": blast_radius,
		"pool_key": &"meteor_wave",
	})

	# Ground charred sumi-e ink crater disc
	var p_crater: Dictionary = _pool_pop(&"meteor_crater")
	var crater: MeshInstance3D
	var cmat: StandardMaterial3D
	if not p_crater.is_empty():
		crater = p_crater["node"]
		cmat = p_crater["mat"]
	else:
		crater = MeshInstance3D.new()
		crater.mesh = _shared_meteor_crater_mesh
		cmat = StandardMaterial3D.new()
		cmat.emission_enabled = true
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crater.material_override = cmat
		crater.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(crater)
		_vfx_pool_created += 1

	crater.position = Vector3(world_pos.x, 0.04, world_pos.y)
	crater.scale = Vector3(blast_radius, 1.0, blast_radius)
	cmat.albedo_color = Color(0.08, 0.05, 0.04, 0.68)
	cmat.emission = col_main
	cmat.emission_energy_multiplier = 0.55 if is_charged else 0.35
	transient_vfx.append({
		"node": crater,
		"life": 0.72,
		"max_life": 0.72,
		"type": &"meteor_crater",
		"mat": cmat,
		"base_radius": blast_radius,
		"pool_key": &"meteor_crater",
	})

func _spawn_death_ink_burst(pos: Vector3) -> void:
	if _shared_slash_mesh == null:
		_init_shared_vfx_meshes()
	_spawn_parry_ring(pos, Color(0.88, 0.22, 0.16))
	_spawn_spark_burst(pos, Color(0.86, 0.20, 0.14), 2.2, 0.44)
	# Expressive Sumi-e calligraphy ink splatter burst on courtyard floor & hit plane
	if _shared_splat_tex != null:
		var p_splat: Dictionary = _pool_pop(&"splat")
		var splat: MeshInstance3D
		var smat: StandardMaterial3D
		if not p_splat.is_empty():
			splat = p_splat["node"]
			smat = p_splat["mat"]
		else:
			splat = MeshInstance3D.new()
			splat.mesh = _shared_splat_mesh
			smat = StandardMaterial3D.new()
			smat.albedo_texture = _shared_splat_tex
			smat.emission_enabled = true
			smat.emission = Color(0.75, 0.12, 0.10)
			smat.emission_energy_multiplier = 1.2
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			splat.material_override = smat
			splat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(splat)
			_vfx_pool_created += 1

		splat.position = Vector3(pos.x, 0.045, pos.z)
		splat.rotation.y = randf_range(0.0, TAU)
		splat.scale = Vector3(0.45, 1.0, 0.45)
		smat.albedo_color = Color(0.84, 0.14, 0.12, 0.92)
		transient_vfx.append({
			"node": splat,
			"life": 0.95,
			"max_life": 0.95,
			"type": &"splat",
			"mat": smat,
			"pool_key": &"splat",
		})

	# Twin crossed sumi-e fatal flash slash streaks
	var base_ang: float = randf_range(0.0, 180.0)
	for off_deg: float in [0.0, 28.0]:
		var p_slash: Dictionary = _pool_pop(&"slash")
		var slash: MeshInstance3D
		var mat: StandardMaterial3D
		if not p_slash.is_empty():
			slash = p_slash["node"]
			mat = p_slash["mat"]
		else:
			slash = MeshInstance3D.new()
			slash.mesh = _shared_slash_mesh
			mat = StandardMaterial3D.new()
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.30, 0.18)
			mat.emission_energy_multiplier = 3.2
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			slash.material_override = mat
			slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(slash)
			_vfx_pool_created += 1

		slash.position = pos
		slash.rotation_degrees = Vector3(0.0, base_ang + off_deg, 0.0)
		slash.scale = Vector3(2.8 if off_deg == 0.0 else 1.9, 1.0, 1.0)
		mat.albedo_color = Color(0.95, 0.24, 0.16, 0.95)
		transient_vfx.append({
			"node": slash,
			"life": 0.36,
			"max_life": 0.36,
			"type": &"slash",
			"mat": mat,
			"pool_key": &"slash",
		})

func _update_transient_vfx(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for item: Dictionary in transient_vfx:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var life: float = float(item["life"]) - delta
		if life <= 0.0:
			_pool_release(item)
			continue
		item["life"] = life
		var t: float = 1.0 - (life / maxf(float(item["max_life"]), 0.001))
		var vtype: StringName = item["type"]
		var mat: StandardMaterial3D = item.get("mat", null)
		if vtype == &"ring":
			var sc: float = lerpf(0.5, 2.8, t)
			node.scale = Vector3(sc, 0.22, sc)
		elif vtype == &"spark":
			var bsc: float = float(item.get("base_scale", 1.0))
			var sc2: float = bsc * lerpf(1.0, 1.85, t)
			node.scale = Vector3(sc2, sc2, sc2)
		elif vtype == &"splat":
			var sc3: float = lerpf(0.45, 1.35, minf(1.0, t * 4.5))
			node.scale = Vector3(sc3, 1.0, sc3)
		elif vtype == &"meteor_wave":
			var tr: float = float(item.get("target_radius", 2.0))
			var sc_m: float = lerpf(0.32, tr * 1.04, 1.0 - pow(1.0 - t, 2.5))
			node.scale = Vector3(sc_m, lerpf(0.42, 0.14, t), sc_m)
		elif vtype == &"meteor_crater":
			var br: float = float(item.get("base_radius", 1.0))
			node.scale = Vector3(br, 1.0, br)
		if mat != null:
			mat.albedo_color.a = clampf((1.0 - t) * (1.2 if vtype == &"splat" else (0.68 if vtype == &"meteor_crater" else 1.0)), 0.0, 1.0)
		kept.append(item)
	transient_vfx = kept

func _update_reticle(match_ctrl: MatchController, cursor_world: Vector2, show_reticle: bool, holding_katana: bool = false, is_first_person: bool = false) -> void:
	reticle_root.visible = show_reticle and (not is_first_person)
	aim_line_inst.visible = show_reticle and (not holding_katana)
	if not show_reticle or match_ctrl.player_actor == null or not match_ctrl.player_actor.is_alive():
		return

	var cursor_gy: float = match_ctrl.arena.get_ground_height(cursor_world) if match_ctrl.arena != null else 0.0
	reticle_root.position = Vector3(cursor_world.x, cursor_gy + 0.05, cursor_world.y)

	aim_line_mesh.clear_surfaces()
	if holding_katana:
		return
	var p: NinjaController = match_ctrl.player_actor
	var to_cursor: Vector2 = cursor_world - p.pos
	var cursor_dist: float = to_cursor.length()
	var aim_dir: Vector2 = (to_cursor / cursor_dist) if cursor_dist >= 0.15 else p.facing_dir.normalized()
	var active_charge: bool = p.is_actively_charging()
	var preview_charged: bool = active_charge
	var c_ratio: float = p.get_charge_ratio() if active_charge else 0.0
	var wind_st: Dictionary = match_ctrl.arena.get_wind_state(match_ctrl.active_tick)
	var wind_on: bool = (wind_st["phase"] == &"active")
	var wind_dir: Vector2 = wind_st["dir"]
	var wind_acc: float = float(wind_st["strength"])

	if p.ranged_weapon != null and (p.ranged_weapon.weapon_id == &"curve" or p.ranged_weapon.is_pincer) and p.state != CombatTypes.ActionState.GUARD:
		var preview_w: WeaponDefinition = p.ranged_weapon
		var eff_c_dist: float = cursor_dist
		if p.ranged_weapon.is_pincer and p.is_weapon_param_tuned(&"pincer"):
			eff_c_dist = WeaponDefinition.get_wheel_param_value(&"pincer", p.get_weapon_param_step(&"pincer"))
		if p.ranged_weapon.weapon_id == &"curve":
			var base_ang_c: float = absf(WeaponDefinition.get_wheel_param_value(&"curve", p.get_weapon_param_step(&"curve"))) if p.is_weapon_param_tuned(&"curve") else p.ranged_weapon.curve_angular_speed_deg
			if c_ratio > 0.05 or p.is_weapon_param_tuned(&"curve"):
				preview_w = p.ranged_weapon.duplicate() as WeaponDefinition
				preview_w.curve_angular_speed_deg = lerpf(base_ang_c, 185.0, c_ratio)
				preview_w.curve_duration_sec = lerpf(0.75, 0.78, c_ratio)
		var dirs_to_draw: Array[CombatTypes.CurveDirection] = []
		if preview_w.is_pincer:
			dirs_to_draw.append(CombatTypes.CurveDirection.LEFT)
			dirs_to_draw.append(CombatTypes.CurveDirection.RIGHT)
		else:
			dirs_to_draw.append(p.curve_direction)
		for cd: CombatTypes.CurveDirection in dirs_to_draw:
			var launch_dir: Vector2 = ProjectileSystem.compute_curve_launch_dir(
				aim_dir,
				clampf(eff_c_dist, 1.0, preview_w.max_distance),
				cd,
				preview_w,
				match_ctrl.tuning.projectile_spawn_offset
			)
			var sim: Dictionary = ProjectileSystem.simulate_curve_preview(
				p.pos,
				launch_dir,
				cd,
				preview_w,
				match_ctrl.arena,
				clampf(eff_c_dist, 1.0, preview_w.max_distance),
				match_ctrl.tuning.projectile_spawn_offset,
				preview_w.projectile_radius if preview_w.projectile_radius > 0.0 else match_ctrl.tuning.projectile_radius,
				wind_on,
				wind_dir,
				wind_acc
			)
			var pts: Array[Vector2] = sim["points"]
			var is_blocked: bool = bool(sim["blocked"])
			if pts.size() >= 2:
				aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
				var base_col := Color(0.95, 0.42, 0.30, 0.85) if is_blocked else (Color(1.0, 0.90, 0.45, 0.94) if p.is_fully_charged() else Color(0.42, 0.92, 0.98, 0.88))
				var y_lift_c: float = 1.02 if is_first_person else 0.12
				for i in range(pts.size()):
					var t: float = float(i) / float(maxi(1, pts.size() - 1))
					var a: float = lerpf(0.88, 0.30, t * t)
					var py_c: float = lerpf(p.pos_y, cursor_gy, t) + y_lift_c
					aim_line_mesh.surface_set_color(Color(base_col.r, base_col.g, base_col.b, a))
					aim_line_mesh.surface_add_vertex(Vector3(pts[i].x, py_c, pts[i].y))
				aim_line_mesh.surface_end()
		if p.ranged_weapon.is_pincer:
			var conv: Vector2 = p.pos + aim_dir * clampf(eff_c_dist, 1.0, p.ranged_weapon.max_distance)
			var conv_y: float = (match_ctrl.arena.get_ground_height(conv) if match_ctrl.arena != null else 0.0) + (1.02 if is_first_person else 0.14)
			aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			var cc := Color(1.0, 0.94, 0.52, 0.95)
			for off_v: Vector2 in [Vector2(0.32, 0.32), Vector2(0.32, -0.32)]:
				aim_line_mesh.surface_set_color(cc)
				aim_line_mesh.surface_add_vertex(Vector3(conv.x - off_v.x, conv_y, conv.y - off_v.y))
				aim_line_mesh.surface_set_color(cc)
				aim_line_mesh.surface_add_vertex(Vector3(conv.x + off_v.x, conv_y, conv.y + off_v.y))
			if is_first_person:
				aim_line_mesh.surface_set_color(cc)
				aim_line_mesh.surface_add_vertex(Vector3(conv.x, conv_y - 0.38, conv.y))
				aim_line_mesh.surface_set_color(cc)
				aim_line_mesh.surface_add_vertex(Vector3(conv.x, conv_y + 0.38, conv.y))
			aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.spread_angle_deg > 0.1 and p.state != CombatTypes.ActionState.GUARD:
		# Spread fan narrows smoothly from tuned angle (10°..42°) -> 4° while charging【聚束三连射】!
		var base_sp_deg: float = WeaponDefinition.get_wheel_param_value(&"spread", p.get_weapon_param_step(&"spread")) if p.is_weapon_param_tuned(&"spread") else p.ranged_weapon.spread_angle_deg
		var cone_deg: float = lerpf(base_sp_deg, 4.0, c_ratio)
		var half_rad: float = deg_to_rad(cone_deg * 0.5)
		var ray_len: float = lerpf(4.5, 9.5, c_ratio)
		var col_sp := Color(1.0, 0.88, 0.42, 0.92) if p.is_fully_charged() else Color(0.96, 0.65, 0.38, 0.72)
		var sp_lift: float = 0.98 if is_first_person else 0.10
		var sp_y0: float = p.pos_y + sp_lift
		var sp_y1: float = cursor_gy + sp_lift
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		for off: float in [-half_rad, 0.0, half_rad]:
			var ray_d: Vector2 = aim_dir.rotated(off)
			aim_line_mesh.surface_set_color(col_sp)
			aim_line_mesh.surface_add_vertex(Vector3(p.pos.x + ray_d.x * 0.55, sp_y0, p.pos.y + ray_d.y * 0.55))
			aim_line_mesh.surface_set_color(Color(col_sp.r, col_sp.g, col_sp.b, 0.15))
			aim_line_mesh.surface_add_vertex(Vector3(p.pos.x + ray_d.x * ray_len, sp_y1, p.pos.y + ray_d.y * ray_len))
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.weapon_id == &"straight" and preview_charged and p.state != CombatTypes.ActionState.GUARD:
		# Straight charged【疾风贯针】crimson-gold sniper laser preview (3D elevation-aware!)
		var s_y0: float = p.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var s_slp: float = clampf((cursor_gy - p.pos_y) / maxf(cursor_dist - 0.42, 0.8), -1.0, 1.0) if (match_ctrl.arena != null and match_ctrl.arena.has_elevation()) else 0.0
		var s_start: Vector2 = p.pos + aim_dir * 0.5
		var s_end: Vector2 = p.pos + aim_dir * 24.0
		var wh_s := match_ctrl.arena.sweep_circle_terrain_3d(s_start, s_y0 + s_slp * 0.5, s_end, s_y0 + s_slp * 24.0, 0.08)
		var s_end_y: float = s_y0 + s_slp * 24.0
		if wh_s.hit:
			s_end = wh_s.point
			s_end_y = wh_s.hit_y
		var sc_col := Color(1.0, 0.90, 0.42, 0.95) if p.is_fully_charged() else Color(0.95, 0.32, 0.25, 0.72)
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		aim_line_mesh.surface_set_color(sc_col)
		aim_line_mesh.surface_add_vertex(Vector3(s_start.x, s_y0, s_start.y))
		aim_line_mesh.surface_set_color(Color(sc_col.r, sc_col.g, sc_col.b, 0.35))
		aim_line_mesh.surface_add_vertex(Vector3(s_end.x, s_end_y, s_end.y))
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.weapon_id == &"ricochet" and (preview_charged or is_first_person) and p.state != CombatTypes.ActionState.GUARD:
		# Ricochet live 1st-bounce 3D billiard reflection preview (+ mirror bounce diamond halo in FPV!)
		var r_y0: float = p.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var r_slp: float = clampf((cursor_gy - p.pos_y) / maxf(cursor_dist - 0.42, 0.8), -1.0, 1.0) if (match_ctrl.arena != null and match_ctrl.arena.has_elevation()) else 0.0
		var r_start: Vector2 = p.pos + aim_dir * 0.45
		var r_end: Vector2 = p.pos + aim_dir * 26.0
		var wh_r := match_ctrl.arena.sweep_circle_terrain_3d(r_start, r_y0 + r_slp * 0.45, r_end, r_y0 + r_slp * 26.0, 0.08)
		var rc := Color(1.0, 0.88, 0.40, 0.92 if preview_charged else 0.55)
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		aim_line_mesh.surface_set_color(rc)
		aim_line_mesh.surface_add_vertex(Vector3(r_start.x, r_y0, r_start.y))
		if wh_r.hit:
			aim_line_mesh.surface_set_color(rc)
			aim_line_mesh.surface_add_vertex(Vector3(wh_r.point.x, wh_r.hit_y, wh_r.point.y))
			if wh_r.reflective:
				var refl_d: Vector2 = (aim_dir - 2.0 * aim_dir.dot(wh_r.normal) * wh_r.normal).normalized()
				var b2_start: Vector2 = wh_r.point + wh_r.normal * 0.02
				var b2_end: Vector2 = wh_r.point + refl_d * 10.0
				var wh_r2 := match_ctrl.arena.sweep_circle_terrain_3d(b2_start, wh_r.hit_y, b2_end, wh_r.hit_y + r_slp * 10.0, 0.08)
				var b2_y: float = wh_r.hit_y + r_slp * 10.0
				if wh_r2.hit:
					b2_end = wh_r2.point
					b2_y = wh_r2.hit_y
				aim_line_mesh.surface_set_color(Color(1.0, 0.72, 0.25, 0.65 if preview_charged else 0.38))
				aim_line_mesh.surface_add_vertex(Vector3(b2_end.x, b2_y, b2_end.y))
		else:
			aim_line_mesh.surface_set_color(Color(rc.r, rc.g, rc.b, 0.2))
			aim_line_mesh.surface_add_vertex(Vector3(r_end.x, r_y0 + r_slp * 26.0, r_end.y))
		aim_line_mesh.surface_end()
		if is_first_person and wh_r.hit and wh_r.reflective:
			aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			var hc := Color(1.0, 0.94, 0.48, 0.92)
			var bp := Vector3(wh_r.point.x, wh_r.hit_y, wh_r.point.y)
			aim_line_mesh.surface_set_color(hc); aim_line_mesh.surface_add_vertex(bp + Vector3(0.0, -0.32, 0.0))
			aim_line_mesh.surface_set_color(hc); aim_line_mesh.surface_add_vertex(bp + Vector3(0.0, 0.32, 0.0))
			aim_line_mesh.surface_set_color(hc); aim_line_mesh.surface_add_vertex(bp + Vector3(-0.32, 0.0, 0.0))
			aim_line_mesh.surface_set_color(hc); aim_line_mesh.surface_add_vertex(bp + Vector3(0.32, 0.0, 0.0))
			aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.is_delayed and (preview_charged or p.is_weapon_param_tuned(&"delay")) and p.state != CombatTypes.ActionState.GUARD:
		# Delay preview: tuned hover distance (single) or charged【三星悬阵】3-point triangle!
		var eff_d_dist: float = WeaponDefinition.get_wheel_param_value(&"delay", p.get_weapon_param_step(&"delay")) if p.is_weapon_param_tuned(&"delay") else cursor_dist
		var perp_d := Vector2(-aim_dir.y, aim_dir.x).normalized()
		var c_pt: Vector2 = p.pos + aim_dir * clampf(eff_d_dist, 2.2, p.ranged_weapon.delay_deploy_max_dist)
		var tri_pts: Array[Vector2] = [c_pt, c_pt + perp_d * -2.35 - aim_dir * 0.9, c_pt + perp_d * 2.35 - aim_dir * 0.9]
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		var dc := Color(1.0, 0.88, 0.36, 0.90 if preview_charged else 0.65)
		var d_lift: float = 1.05 if is_first_person else 0.14
		var pt_cnt: int = mini(p.ammo, 3) if preview_charged else 1
		for idx_t in range(pt_cnt):
			var tp: Vector2 = tri_pts[idx_t]
			var tp_y: float = (match_ctrl.arena.get_ground_height(tp) if match_ctrl.arena != null else 0.0) + d_lift
			aim_line_mesh.surface_set_color(dc)
			aim_line_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y + d_lift, p.pos.y))
			aim_line_mesh.surface_set_color(Color(dc.r, dc.g, dc.b, 0.45))
			aim_line_mesh.surface_add_vertex(Vector3(tp.x, tp_y, tp.y))
			if is_first_person or not preview_charged:
				aim_line_mesh.surface_set_color(dc)
				aim_line_mesh.surface_add_vertex(Vector3(tp.x, tp_y - 0.24, tp.y))
				aim_line_mesh.surface_set_color(dc)
				aim_line_mesh.surface_add_vertex(Vector3(tp.x, tp_y + 0.24, tp.y))
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.is_boomerang and (p.is_weapon_param_tuned(&"boomerang") or is_first_person) and p.state != CombatTypes.ActionState.GUARD:
		# Boomerang elliptical arc curvature preview (wheel-tunable -45°..+45°!)
		var b_deg_p: float = WeaponDefinition.get_wheel_param_value(&"boomerang", p.get_weapon_param_step(&"boomerang")) if p.is_weapon_param_tuned(&"boomerang") else 0.0
		var b_dir_p: Vector2 = aim_dir.rotated(-deg_to_rad(b_deg_p * 0.55)).normalized()
		var b_rate: float = deg_to_rad(b_deg_p * 1.55)
		var b_max_d: float = clampf(cursor_dist, 2.2, 11.0) if preview_charged else p.ranged_weapon.max_distance
		var b_spd: float = maxf(6.0, p.ranged_weapon.speed)
		var b_pos: Vector2 = p.pos + b_dir_p * 0.45
		var b_lift: float = 1.00 if is_first_person else 0.14
		var b_col := Color(0.45, 0.96, 0.76, 0.82)
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		var trav_b: float = 0.0
		var dt_b: float = 0.025
		for bi_s in range(28):
			var bf: float = float(bi_s) / 27.0
			var by: float = (match_ctrl.arena.get_ground_height(b_pos) if match_ctrl.arena != null else 0.0) + b_lift
			aim_line_mesh.surface_set_color(Color(b_col.r, b_col.g, b_col.b, lerpf(0.85, 0.22, bf)))
			aim_line_mesh.surface_add_vertex(Vector3(b_pos.x, by, b_pos.y))
			b_dir_p = b_dir_p.rotated(b_rate * dt_b).normalized()
			var step_b: float = b_spd * dt_b
			b_pos += b_dir_p * step_b
			trav_b += step_b
			if trav_b >= b_max_d:
				break
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.is_split and p.is_weapon_param_tuned(&"split") and p.state != CombatTypes.ActionState.GUARD:
		# Split shuriken fork-angle preview (60° forward / 90° lateral / 120° backward hook)
		var sp_ang: float = deg_to_rad(WeaponDefinition.get_wheel_param_value(&"split", p.get_weapon_param_step(&"split")))
		var sp_mid: Vector2 = p.pos + aim_dir * clampf(cursor_dist, 2.5, 7.5)
		var sp_y: float = (match_ctrl.arena.get_ground_height(sp_mid) if match_ctrl.arena != null else 0.0) + (1.00 if is_first_person else 0.14)
		var sp_c := Color(0.88, 0.56, 0.98, 0.84)
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		aim_line_mesh.surface_set_color(Color(sp_c.r, sp_c.g, sp_c.b, 0.45))
		aim_line_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y + (1.00 if is_first_person else 0.14), p.pos.y))
		aim_line_mesh.surface_set_color(sp_c)
		aim_line_mesh.surface_add_vertex(Vector3(sp_mid.x, sp_y, sp_mid.y))
		for sgn_s: float in [-1.0, 1.0]:
			var fdir: Vector2 = aim_dir.rotated(sp_ang * sgn_s).normalized()
			var fend: Vector2 = sp_mid + fdir * 2.4
			aim_line_mesh.surface_set_color(sp_c)
			aim_line_mesh.surface_add_vertex(Vector3(sp_mid.x, sp_y, sp_mid.y))
			aim_line_mesh.surface_set_color(Color(sp_c.r, sp_c.g, sp_c.b, 0.25))
			aim_line_mesh.surface_add_vertex(Vector3(fend.x, sp_y, fend.y))
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and (p.ranged_weapon.weapon_id in [&"smoke", &"heavy", &"wire"]) and p.is_weapon_param_tuned(p.ranged_weapon.weapon_id) and p.state != CombatTypes.ActionState.GUARD:
		# Tuned stop-distance ring preview for Ink Domain (smoke), Fuma Saw (heavy), or Wire Tether (wire)!
		var tw_id: StringName = p.ranged_weapon.weapon_id
		var tw_d: float = WeaponDefinition.get_wheel_param_value(tw_id, p.get_weapon_param_step(tw_id), preview_charged)
		var tw_pt: Vector2 = p.pos + aim_dir * tw_d
		var tw_y: float = (match_ctrl.arena.get_ground_height(tw_pt) if match_ctrl.arena != null else 0.0) + 0.12
		var tw_r: float = p.ranged_weapon.smoke_radius if tw_id == &"smoke" else (0.75 if tw_id == &"heavy" else 0.42)
		var tw_c: Color = p.ranged_weapon.accent_color
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		aim_line_mesh.surface_set_color(Color(tw_c.r, tw_c.g, tw_c.b, 0.38))
		aim_line_mesh.surface_add_vertex(Vector3(p.pos.x, p.pos_y + (0.95 if is_first_person else 0.12), p.pos.y))
		aim_line_mesh.surface_set_color(Color(tw_c.r, tw_c.g, tw_c.b, 0.78))
		aim_line_mesh.surface_add_vertex(Vector3(tw_pt.x, tw_y, tw_pt.y))
		for tri_i in range(24):
			var ta0: float = float(tri_i) * TAU / 24.0
			var ta1: float = float(tri_i + 1) * TAU / 24.0
			aim_line_mesh.surface_set_color(Color(tw_c.r, tw_c.g, tw_c.b, 0.80))
			aim_line_mesh.surface_add_vertex(Vector3(tw_pt.x + cos(ta0) * tw_r, tw_y, tw_pt.y + sin(ta0) * tw_r))
			aim_line_mesh.surface_set_color(Color(tw_c.r, tw_c.g, tw_c.b, 0.80))
			aim_line_mesh.surface_add_vertex(Vector3(tw_pt.x + cos(ta1) * tw_r, tw_y, tw_pt.y + sin(ta1) * tw_r))
		aim_line_mesh.surface_end()
	elif p.ranged_weapon != null and p.ranged_weapon.is_lob_aoe and p.state != CombatTypes.ActionState.GUARD:
		# Lobbed Meteor Tremor Blade: 1:1 authoritative landing circle + 3D parabolic arc preview + wheel-tuned distance!
		var is_ch_prev: bool = p.is_fully_charged()
		var eff_m_dist: float = WeaponDefinition.get_wheel_param_value(&"meteor", p.get_weapon_param_step(&"meteor"), is_ch_prev) if p.is_weapon_param_tuned(&"meteor") else cursor_dist
		var lob_p: Dictionary = ProjectileSystem.compute_lob_trajectory(
			p.pos,
			aim_dir,
			eff_m_dist,
			p.ranged_weapon,
			is_ch_prev,
			match_ctrl.arena,
			wind_on,
			wind_dir,
			wind_acc
		)
		var l_start: Vector2 = lob_p["start"]
		var l_tgt: Vector2 = lob_p["target"]
		var l_arc_h: float = float(lob_p["arc_height"])
		var base_br: float = p.ranged_weapon.blast_radius if p.ranged_weapon.blast_radius > 0.1 else 1.95
		var ch_br: float = p.ranged_weapon.charged_blast_radius if p.ranged_weapon.charged_blast_radius > 0.1 else 2.55
		var prev_r: float = lerpf(base_br, ch_br, c_ratio)
		var ring_col := Color(1.0, 0.86, 0.34, 0.94) if is_ch_prev else Color(1.0, 0.56, 0.24, 0.84)
		# 3D parabolic arc trajectory line (elevation-aware start & landing surface!)
		var l_start_y: float = p.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var l_tgt_y: float = match_ctrl.arena.get_ground_height(l_tgt) if match_ctrl.arena != null else 0.0
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		var arc_steps: int = 18
		for ai in range(arc_steps + 1):
			var af: float = float(ai) / float(arc_steps)
			var ap2: Vector2 = l_start.lerp(l_tgt, af)
			var ay: float = lerpf(l_start_y, l_tgt_y, af) + 4.0 * l_arc_h * af * (1.0 - af)
			aim_line_mesh.surface_set_color(Color(ring_col.r, ring_col.g, ring_col.b, lerpf(0.75, 0.35, af)))
			aim_line_mesh.surface_add_vertex(Vector3(ap2.x, maxf(l_tgt_y + 0.10, ay), ap2.y))
		aim_line_mesh.surface_end()
		# Landing blast perimeter ring + center X (+ 4 diagonal shrapnel rays when charged!)
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
		var r_segs: int = 32
		for ri in range(r_segs):
			var a0: float = float(ri) * TAU / float(r_segs)
			var a1: float = float(ri + 1) * TAU / float(r_segs)
			aim_line_mesh.surface_set_color(ring_col)
			aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + cos(a0) * prev_r, l_tgt_y + 0.10, l_tgt.y + sin(a0) * prev_r))
			aim_line_mesh.surface_set_color(ring_col)
			aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + cos(a1) * prev_r, l_tgt_y + 0.10, l_tgt.y + sin(a1) * prev_r))
		if is_ch_prev:
			var sh_base: Vector2 = (l_tgt - l_start).normalized() if l_tgt.distance_squared_to(l_start) > 1e-4 else aim_dir
			for si in range(4):
				var sa: float = (float(si) + 0.5) * (TAU * 0.25)
				var sd: Vector2 = sh_base.rotated(sa).normalized()
				aim_line_mesh.surface_set_color(Color(1.0, 0.92, 0.48, 0.92))
				aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + sd.x * (prev_r * 0.72), l_tgt_y + 0.12, l_tgt.y + sd.y * (prev_r * 0.72)))
				aim_line_mesh.surface_set_color(Color(1.0, 0.50, 0.20, 0.35))
				aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + sd.x * (prev_r + 1.15), l_tgt_y + 0.12, l_tgt.y + sd.y * (prev_r + 1.15)))
		if is_first_person:
			# FPV vertical translucent landing beacon pillar so horizon-level view reads exact lob range!
			var m_bh: float = 2.8 if is_ch_prev else 2.2
			for bi_m in range(4):
				var ba_m: float = float(bi_m) * (TAU * 0.25)
				var bx_m: float = cos(ba_m) * 0.12
				var bz_m: float = sin(ba_m) * 0.12
				aim_line_mesh.surface_set_color(Color(ring_col.r, ring_col.g, ring_col.b, 0.85))
				aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + bx_m, l_tgt_y + 0.10, l_tgt.y + bz_m))
				aim_line_mesh.surface_set_color(Color(ring_col.r, ring_col.g, ring_col.b, 0.05))
				aim_line_mesh.surface_add_vertex(Vector3(l_tgt.x + bx_m, l_tgt_y + m_bh, l_tgt.y + bz_m))
		aim_line_mesh.surface_end()
	elif wind_on and p.ranged_weapon != null and p.state != CombatTypes.ActionState.GUARD:
		# Wind-deflected drift preview on Gale Canyon so players can aim intuitively into crosswind!
		var w_sim: Dictionary = ProjectileSystem.simulate_wind_preview(
			p.pos,
			aim_dir,
			p.ranged_weapon.speed,
			clampf(cursor_dist + 2.0, 5.0, 12.0),
			match_ctrl.arena,
			wind_dir,
			wind_acc,
			match_ctrl.tuning.projectile_spawn_offset,
			p.ranged_weapon.projectile_radius if p.ranged_weapon.projectile_radius > 0.0 else match_ctrl.tuning.projectile_radius
		)
		var w_pts: Array[Vector2] = w_sim["points"]
		if w_pts.size() >= 2:
			aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			var wcol := Color(1.0, 0.72, 0.40, 0.85)
			for i in range(w_pts.size()):
				var frac_w: float = float(i) / float(maxi(1, w_pts.size() - 1))
				aim_line_mesh.surface_set_color(Color(wcol.r, wcol.g, wcol.b, lerpf(0.82, 0.15, frac_w)))
				aim_line_mesh.surface_add_vertex(Vector3(w_pts[i].x, 0.11, w_pts[i].y))
			aim_line_mesh.surface_end()
	elif match_ctrl.arena != null and match_ctrl.arena.has_elevation() and absf(cursor_gy - p.pos_y) > 0.25 and p.ranged_weapon != null and p.state != CombatTypes.ActionState.GUARD:
		# 3D Cross-Elevation trajectory preview (High->Low dive / Low->High climb + cliff/ground impact marker!)
		var start_y3: float = p.pos_y + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var tgt_y3: float = cursor_gy + ArenaGeometry.ACTOR_CHEST_HEIGHT
		var off_d: float = match_ctrl.tuning.projectile_spawn_offset
		var eff_d: float = maxf(cursor_dist - off_d, 0.8)
		var slp: float = clampf((tgt_y3 - start_y3) / eff_d, -1.0, 1.0)
		var p_start2: Vector2 = p.pos + aim_dir * off_d
		var y_start2: float = start_y3 + slp * off_d
		var preview_len: float = clampf(maxf(cursor_dist * 1.45, 7.5), 4.0, p.ranged_weapon.max_distance)
		var p_end2: Vector2 = p_start2 + aim_dir * preview_len
		var y_end2: float = y_start2 + slp * preview_len
		var pr: float = p.ranged_weapon.projectile_radius if p.ranged_weapon.projectile_radius > 0.0 else match_ctrl.tuning.projectile_radius
		var sw3: ArenaGeometry.SweepHit = match_ctrl.arena.sweep_circle_terrain_3d(p_start2, y_start2, p_end2, y_end2, pr)
		var draw_end2: Vector2 = sw3.point if sw3.hit else p_end2
		var draw_end_y: float = sw3.hit_y if sw3.hit else y_end2
		var is_blocked_short: bool = sw3.hit and (sw3.point.distance_to(p.pos) < cursor_dist - 0.35)
		var col3: Color = Color(0.98, 0.42, 0.28, 0.86) if is_blocked_short else (Color(0.55, 0.90, 0.98, 0.82) if tgt_y3 > start_y3 else Color(0.98, 0.84, 0.44, 0.82))
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		aim_line_mesh.surface_set_color(col3)
		aim_line_mesh.surface_add_vertex(Vector3(p_start2.x, y_start2, p_start2.y))
		aim_line_mesh.surface_set_color(Color(col3.r, col3.g, col3.b, 0.35))
		aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x, draw_end_y, draw_end2.y))
		aim_line_mesh.surface_end()
		# Draw crisp vertical drop-line + X impact mark if hitting cliff or embedding into ground!
		if sw3.hit:
			var gx_h: float = match_ctrl.arena.get_ground_height(draw_end2)
			var mk_col: Color = Color(1.0, 0.36, 0.24, 0.92) if is_blocked_short else Color(0.96, 0.82, 0.42, 0.78)
			aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			aim_line_mesh.surface_set_color(mk_col)
			aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x - 0.26, draw_end_y, draw_end2.y - 0.26))
			aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x + 0.26, draw_end_y, draw_end2.y + 0.26))
			aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x + 0.26, draw_end_y, draw_end2.y - 0.26))
			aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x - 0.26, draw_end_y, draw_end2.y + 0.26))
			if absf(draw_end_y - gx_h) > 0.12:
				aim_line_mesh.surface_set_color(Color(mk_col.r, mk_col.g, mk_col.b, 0.45))
				aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x, draw_end_y, draw_end2.y))
				aim_line_mesh.surface_add_vertex(Vector3(draw_end2.x, gx_h + 0.04, draw_end2.y))
			aim_line_mesh.surface_end()
	else:
		var start := Vector3(p.pos.x, p.pos_y + 0.08, p.pos.y)
		var dir2: Vector2 = p.facing_dir.normalized()
		aim_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		var line_col: Color = Color(1.0, 0.88, 0.42, 0.85) if active_charge else (Color(0.92, 0.82, 0.45, 0.65) if (p.ranged_weapon != null and p.ranged_weapon.weapon_id == &"ricochet") else Color(0.92, 0.90, 0.84, 0.55))
		aim_line_mesh.surface_set_color(line_col)
		aim_line_mesh.surface_add_vertex(start + Vector3(dir2.x * 0.55, 0.0, dir2.y * 0.55))
		aim_line_mesh.surface_set_color(Color(line_col.r, line_col.g, line_col.b, 0.05))
		aim_line_mesh.surface_add_vertex(start + Vector3(dir2.x * (5.5 if active_charge else 3.8), 0.0, dir2.y * (5.5 if active_charge else 3.8)))
		aim_line_mesh.surface_end()

func _update_debug_overlay(match_ctrl: MatchController, ai_ctrl: AIController) -> void:
	debug_inst.visible = AppSettings.debug_overlay_enabled
	if not AppSettings.debug_overlay_enabled:
		return

	debug_mesh.clear_surfaces()
	var dbg_started: bool = false

	# Draw AI nav path
	if ai_ctrl != null and ai_ctrl.debug_info.has("nav_path"):
		var path: Array = ai_ctrl.debug_info["nav_path"]
		if match_ctrl.ai_actor != null and not path.is_empty():
			debug_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			dbg_started = true
			var prev_p: Vector2 = match_ctrl.ai_actor.pos
			for wp in path:
				var w2: Vector2 = wp
				debug_mesh.surface_set_color(Color(1.0, 0.4, 0.3, 0.9))
				debug_mesh.surface_add_vertex(Vector3(prev_p.x, 0.18, prev_p.y))
				debug_mesh.surface_add_vertex(Vector3(w2.x, 0.18, w2.y))
				prev_p = w2

	# Draw projectile bounce points & velocity vectors
	for p: ProjectileSystem.ProjectileData in match_ctrl.proj_sys.projectiles:
		if not p.alive:
			continue
		if not dbg_started:
			debug_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			dbg_started = true
		debug_mesh.surface_set_color(Color(0.2, 1.0, 0.5, 1.0))
		debug_mesh.surface_add_vertex(Vector3(p.pos.x, 1.05, p.pos.y))
		var tip: Vector2 = p.pos + p.dir * 1.4
		debug_mesh.surface_add_vertex(Vector3(tip.x, 1.05, tip.y))

	if dbg_started:
		debug_mesh.surface_end()
