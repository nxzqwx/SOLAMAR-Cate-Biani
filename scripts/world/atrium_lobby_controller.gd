extends Node3D
class_name AtriumLobbyController

## Combines crisp low-res Nearest Neo-PSX albedos with high-depth 512px Linear multi-scale normal
## & roughness maps (giving real 3D surface relief on low-res textures), subsurface-glowing beeswax
## candles, weathered terracotta clay, and custom wet cobble + mineral water shaders.

const SHADER_PUDDLE: Shader = preload("res://shaders/puddle_floor.gdshader")
const SHADER_WATER: Shader = preload("res://shaders/mineral_water.gdshader")
const SHADER_FLAME: Shader = preload("res://shaders/candle_flame.gdshader")
const SHADER_WAX: Shader = preload("res://shaders/candle_wax.gdshader")
const SHADER_WINDOW: Shader = preload("res://shaders/window_daylight.gdshader")

const TEX_COBBLE_BC: Texture2D = preload("res://assets/textures/atrium/atrium_wetcobble/T_AtriumWetCobble_BC.png")
const TEX_COBBLE_N: Texture2D = preload("res://assets/textures/atrium/atrium_wetcobble/T_AtriumWetCobble_N.png")
const TEX_COBBLE_R: Texture2D = preload("res://assets/textures/atrium/atrium_wetcobble/T_AtriumWetCobble_R.png")

const TEX_MARBLE_BC: Texture2D = preload("res://assets/textures/atrium/marble_fluted/T_MarbleFluted_BC.png")
const TEX_MARBLE_N: Texture2D = preload("res://assets/textures/atrium/marble_fluted/T_MarbleFluted_N.png")
const TEX_MARBLE_R: Texture2D = preload("res://assets/textures/atrium/marble_fluted/T_MarbleFluted_R.png")

const TEX_TIMBER_BC: Texture2D = preload("res://assets/textures/atrium/timber_coffered/T_TimberCoffered_BC.png")
const TEX_TIMBER_N: Texture2D = preload("res://assets/textures/atrium/timber_coffered/T_TimberCoffered_N.png")
const TEX_TIMBER_R: Texture2D = preload("res://assets/textures/atrium/timber_coffered/T_TimberCoffered_R.png")

const TEX_DADO_BC: Texture2D = preload("res://assets/textures/atrium/wall_stonedado/T_WallStoneDado_BC.png")
const TEX_DADO_N: Texture2D = preload("res://assets/textures/atrium/wall_stonedado/T_WallStoneDado_N.png")
const TEX_DADO_R: Texture2D = preload("res://assets/textures/atrium/wall_stonedado/T_WallStoneDado_R.png")

const TEX_PLASTER_BC: Texture2D = preload("res://assets/textures/atrium/wall_atriumplaster/T_WallAtriumPlaster_BC.png")
const TEX_PLASTER_N: Texture2D = preload("res://assets/textures/atrium/wall_atriumplaster/T_WallAtriumPlaster_N.png")
const TEX_PLASTER_R: Texture2D = preload("res://assets/textures/atrium/wall_atriumplaster/T_WallAtriumPlaster_R.png")

const TEX_BRICK_BC: Texture2D = preload("res://assets/textures/atrium/wall_peelingbrick/T_WallPeelingBrick_BC.png")
const TEX_BRICK_N: Texture2D = preload("res://assets/textures/atrium/wall_peelingbrick/T_WallPeelingBrick_N.png")
const TEX_BRICK_R: Texture2D = preload("res://assets/textures/atrium/wall_peelingbrick/T_WallPeelingBrick_R.png")

const TEX_MOSAIC_BC: Texture2D = preload("res://assets/textures/atrium/pool_mosaic/T_PoolMosaic_BC.png")
const TEX_MOSAIC_N: Texture2D = preload("res://assets/textures/atrium/pool_mosaic/T_PoolMosaic_N.png")
const TEX_MOSAIC_R: Texture2D = preload("res://assets/textures/atrium/pool_mosaic/T_PoolMosaic_R.png")

const TEX_CLAY_BC: Texture2D = preload("res://assets/textures/atrium/terracotta_clay/T_TerracottaClay_BC.png")
const TEX_CLAY_N: Texture2D = preload("res://assets/textures/atrium/terracotta_clay/T_TerracottaClay_N.png")
const TEX_CLAY_R: Texture2D = preload("res://assets/textures/atrium/terracotta_clay/T_TerracottaClay_R.png")

const TEX_WINDOW_SKY: Texture2D = preload("res://assets/textures/atrium/window_sky/T_AtriumWindowSky_BC.png")

const INTERACTABLE_SCRIPT: Script = preload("res://scripts/world/interactable.gd")

var _flicker_lights: Array[Dictionary] = []
var _time_acc: float = 0.0

func _ready() -> void:
	apply_neopsx_materials_and_shaders()
	_collect_flicker_lights()
	_setup_atrium_interactables()
	_setup_stair_top_blocker()
	_bind_hud_and_audio()

func _setup_stair_top_blocker() -> void:
	# The stairs end at a closed passage: a solid wall keeps the player inside the room.
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StairTopBlocker"
	body.position = Vector3(0.0, 2.55, -17.65)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.30, 2.00, 0.95)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

func _bind_hud_and_audio() -> void:
	var player: Node = get_node_or_null("Player")
	var hud: Node = get_node_or_null("HUDLayer/MinimalHUD")
	if player != null and hud != null and hud.has_method("bind_player"):
		hud.call("bind_player", player)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("start_atrium_soundscape"):
			am.call("start_atrium_soundscape")

func _setup_atrium_interactables() -> void:
	if get_node_or_null("AtriumInteractables") != null:
		return
	var group: Node3D = Node3D.new()
	group.name = "AtriumInteractables"
	add_child(group)

	# Physical warm aged-amber ledger page resting cleanly on PROP_Table_Entry-col (Y = 0.68 m)
	var paper_mi: MeshInstance3D = MeshInstance3D.new()
	paper_mi.name = "SM_Note_AtriumLedger"
	var quad: BoxMesh = BoxMesh.new()
	quad.size = Vector3(0.24, 0.008, 0.32)
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.84, 0.74, 0.54)
	pmat.roughness = 0.88
	pmat.metallic_specular = 0.15
	quad.material = pmat
	paper_mi.mesh = quad
	paper_mi.position = Vector3(-3.82, 0.688, 0.36)
	paper_mi.rotation_degrees = Vector3(0.0, 14.0, 0.0)
	group.add_child(paper_mi)

	# 1. Entry Table Ledger Note (concise 3-line 1999 note, zero puzzle spoilers)
	_add_interactable(
		group,
		"Interact_AtriumLedger",
		Vector3(-3.82, 0.78, 0.36),
		Vector3(0.55, 0.35, 0.55),
		true,
		"CATE BIANI — NIGHT LEDGER",
		"Nov. 19, 1999 — Last bather signed out before dusk.\nThe spring keeps warming the stone long after the boilers go cold.\nSomeone left the upstairs brazier lit again.",
		"",
		"res://assets/audio/sfx_paper_rustle.wav",
		"read_atrium_ledger"
	)

	# 2. Thermal Pool Coping (south edge)
	_add_interactable(
		group,
		"Interact_ThermalPool",
		Vector3(0.0, 0.35, -3.35),
		Vector3(2.8, 0.75, 0.65),
		false,
		"",
		"",
		"Still warm beneath the surface. The spring never stopped running.",
		"res://assets/audio/sfx_water_ripple.wav",
		"inspected_pool"
	)

	# 3. West Bench & Amphorae
	_add_interactable(
		group,
		"Interact_WestBench",
		Vector3(-4.60, 0.48, -8.45),
		Vector3(0.95, 0.85, 1.90),
		false,
		"",
		"",
		"Salt crusted along the timber. Someone sat here watching the rain.",
		"res://assets/audio/sfx_wood_creak.wav",
		"inspected_bench"
	)

func _add_interactable(
	parent: Node3D,
	iname: String,
	pos: Vector3,
	box_size: Vector3,
	is_note: bool,
	title: String,
	body: String,
	whisper: String,
	sfx: String,
	flag_name: String
) -> Area3D:
	var area: Area3D = Area3D.new()
	area.name = iname
	area.set_script(INTERACTABLE_SCRIPT)
	area.position = pos
	area.collision_layer = 2
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set("is_note", is_note)
	area.set("note_title", title)
	area.set("note_body", body)
	area.set("whisper_text", whisper)
	area.set("sfx_path", sfx)
	area.set("set_story_flag", flag_name)

	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	cs.shape = shape
	area.add_child(cs)
	parent.add_child(area)
	return area

func apply_neopsx_materials_and_shaders() -> void:
	var puddle_mat: ShaderMaterial = ShaderMaterial.new()
	puddle_mat.shader = SHADER_PUDDLE
	puddle_mat.set_shader_parameter("albedo_tex", TEX_COBBLE_BC)
	puddle_mat.set_shader_parameter("normal_tex", TEX_COBBLE_N)
	puddle_mat.set_shader_parameter("roughness_tex", TEX_COBBLE_R)
	puddle_mat.set_shader_parameter("dry_normal_scale", 0.76)
	puddle_mat.set_shader_parameter("puddle_boost", 0.62)
	puddle_mat.set_shader_parameter("puddle_threshold", 0.62)

	var water_mat: ShaderMaterial = ShaderMaterial.new()
	water_mat.shader = SHADER_WATER

	var flame_mat: ShaderMaterial = ShaderMaterial.new()
	flame_mat.shader = SHADER_FLAME
	flame_mat.set_shader_parameter("emission_boost", 18.0)

	var wax_mat: ShaderMaterial = ShaderMaterial.new()
	wax_mat.shader = SHADER_WAX

	var win_mat: ShaderMaterial = ShaderMaterial.new()
	win_mat.shader = SHADER_WINDOW
	win_mat.set_shader_parameter("sky_tex", TEX_WINDOW_SKY)
	win_mat.set_shader_parameter("brightness", 1.38)

	_walk_and_patch(self, puddle_mat, water_mat, flame_mat, wax_mat, win_mat)

func _walk_and_patch(node: Node, puddle_mat: ShaderMaterial, water_mat: ShaderMaterial, flame_mat: ShaderMaterial, wax_mat: ShaderMaterial, win_mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var nlow: String = mi.name.to_lower()
		var mesh: Mesh = mi.mesh
		if mesh != null:
			# Give hero chandelier bolder commanding presence while keeping flames locked to its ceiling pivot!
			if nlow == "prop_chandelier_main":
				var s: float = 1.18
				mi.scale = Vector3(s, s, s)
				mi.position.y -= 0.08
			elif nlow == "prop_chandelier_flames":
				# PROP_Chandelier_Flames origin is (0,0,0) while Main origin is (0, 4.10, -8.20)
				var s_f: float = 1.18
				var ch_pivot: Vector3 = Vector3(0.0, 4.10, -8.20)
				mi.scale = Vector3(s_f, s_f, s_f)
				mi.position = ch_pivot * (1.0 - s_f) + Vector3(0.0, -0.08, 0.0)

			if nlow.contains("floor_atriumdeck") or nlow.contains("floor_archthreshold"):
				mi.material_override = puddle_mat
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			elif nlow.contains("pool_waterplane"):
				mi.material_override = water_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mi.layers = 2
			elif nlow.contains("flames"):
				mi.material_override = flame_mat
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			elif nlow.contains("prop_candle_"):
				mi.material_override = wax_mat
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			else:
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				var scount: int = mesh.get_surface_count()
				for si: int in range(scount):
					var base_mat: Material = mi.get_active_material(si)
					if base_mat is StandardMaterial3D:
						var sm: StandardMaterial3D = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						var mlow: String = sm.resource_name.to_lower()
						if mlow.contains("glass_atriumwindow"):
							mi.set_surface_override_material(si, win_mat)
							continue

						# Crisp low-res Nearest albedo paired with rich 512px Linear 3D Normal & Roughness depth!
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS

						if mlow.contains("marble"):
							sm.albedo_texture = TEX_MARBLE_BC
							sm.normal_texture = TEX_MARBLE_N
							sm.normal_enabled = true
							sm.normal_scale = 0.36
							sm.roughness_texture = TEX_MARBLE_R
							sm.roughness = 1.0
							sm.metallic_specular = 0.36
						elif mlow.contains("timber"):
							sm.albedo_texture = TEX_TIMBER_BC
							sm.normal_texture = TEX_TIMBER_N
							sm.normal_enabled = true
							sm.normal_scale = 0.48
							sm.roughness_texture = TEX_TIMBER_R
							sm.roughness = 1.0
							sm.metallic_specular = 0.30
						elif mlow.contains("stonedado"):
							sm.albedo_texture = TEX_DADO_BC
							sm.normal_texture = TEX_DADO_N
							sm.normal_enabled = true
							if nlow.contains("pool_coping"):
								sm.albedo_color = Color(0.76, 0.79, 0.74)
								sm.normal_scale = 0.42
							else:
								sm.normal_scale = 0.56
							sm.roughness_texture = TEX_DADO_R
							sm.roughness = 1.0
							sm.metallic_specular = 0.34
						elif mlow.contains("plaster"):
							sm.albedo_texture = TEX_PLASTER_BC
							sm.normal_texture = TEX_PLASTER_N
							sm.normal_enabled = true
							sm.normal_scale = 0.28
							sm.roughness_texture = TEX_PLASTER_R
							sm.roughness = 1.0
							sm.metallic_specular = 0.24
						elif mlow.contains("peelingbrick"):
							sm.albedo_texture = TEX_BRICK_BC
							sm.normal_texture = TEX_BRICK_N
							sm.normal_enabled = true
							sm.normal_scale = 0.62
							sm.roughness_texture = TEX_BRICK_R
							sm.roughness = 1.0
						elif mlow.contains("pool_mosaic"):
							sm.albedo_texture = TEX_MOSAIC_BC
							sm.normal_texture = TEX_MOSAIC_N
							sm.normal_enabled = true
							sm.normal_scale = 0.50
							sm.roughness_texture = TEX_MOSAIC_R
							sm.roughness = 1.0
							sm.metallic_specular = 0.48
						elif mlow.contains("amphora"):
							# Smooth vertex normals + clean realtime SSAO/SDFGI (disable broken Smart-UV baked AO/normal)
							sm.albedo_texture = TEX_CLAY_BC
							sm.albedo_color = Color(1.0, 1.0, 1.0)
							sm.normal_enabled = false
							sm.normal_texture = null
							sm.ao_enabled = false
							sm.ao_texture = null
							sm.roughness_texture = TEX_CLAY_R
							sm.roughness = 1.0
							sm.metallic = 0.0
							sm.metallic_specular = 0.22
						elif sm.normal_texture != null:
							sm.normal_enabled = true
							sm.normal_scale = clampf(sm.normal_scale, 0.35, 0.65)

						if sm.ao_texture != null and not mlow.contains("amphora"):
							sm.ao_enabled = true
							sm.ao_on_uv2 = true
							sm.ao_light_affect = 0.68

						mi.set_surface_override_material(si, sm)

	for child: Node in node.get_children():
		_walk_and_patch(child, puddle_mat, water_mat, flame_mat, wax_mat, win_mat)

func _collect_flicker_lights() -> void:
	_flicker_lights.clear()
	for child: Node in get_children():
		if child.name == "Lights":
			for lnode: Node in child.get_children():
				if lnode is OmniLight3D:
					var ol: OmniLight3D = lnode as OmniLight3D
					if ol.name.contains("Candle") or ol.name.contains("Chandelier") or ol.name.contains("Brazier"):
						_flicker_lights.append({
							"light": ol,
							"base": ol.light_energy,
							"phase": ol.position.x * 2.3 + ol.position.z * 1.7,
						})

func _process(delta: float) -> void:
	_time_acc += delta
	for entry: Dictionary in _flicker_lights:
		var ol: OmniLight3D = entry["light"] as OmniLight3D
		var base_e: float = float(entry["base"])
		var ph: float = float(entry["phase"])
		var wave: float = sin(_time_acc * 6.2 + ph) * 0.04 + sin(_time_acc * 13.7 + ph * 1.9) * 0.02
		ol.light_energy = base_e * (1.0 + wave)
