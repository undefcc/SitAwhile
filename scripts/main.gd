extends Node3D

const DESKTOP_VIEW := 18.0
const MOBILE_VIEW := 9.0   # portrait: 10 shows the bottom band, 8 is safe
const FLAME_HALF := Vector3(1.6, 1.35, 0.8)
# P0 volumetric flame: the box is only a container for the heat field.
const VOLUME_SIZE := Vector3(1.0, 1.2, 1.0)
# P2: particles that feed the same heat field as the body.
const PARTICLE_COUNT := 20

var warmth := 0.6
var _audio_on := false
var _muted := false

var _camera: Camera3D
var _figure: Node3D
var _flame_mat: ShaderMaterial
var _mute: TextureButton
var _sound_tex: Texture2D
var _muted_tex: Texture2D
var _sparks: Array = []
var _tongues: Array = []
var _fire_particles := PackedVector4Array()
var _fire_particle_vel := PackedVector3Array()
var _fire_particle_life := PackedFloat32Array()
var _fire_particle_base := PackedFloat32Array()
var _fire_time := 0.0
var _perf_t0 := 0
var burn := 0.6
var _glow_mat: ShaderMaterial
var _spark_mat: ShaderMaterial
var _fire_light: Light3D
var _fire_light_base := 0.0
var _character: Node3D
var _anim: AnimationPlayer
var _cam_offset := Vector3.ZERO
# Camera focus point with a dead zone, so small moves do not slide the frame.
var _cam_focus := Vector3.ZERO
var _follow_cam := not OS.get_cmdline_user_args().has("--no-follow")
var _c_key_held := false
var _walk_demo := false
var _force_walk := false
var _walk_mode := false
var _orbit := false
var _run_mode := false
var _figure_hair_mats: Array[ShaderMaterial] = []
var _char_shadow: MeshInstance3D
var _tree_stars: MultiMeshInstance3D
var _star_xforms: Array[Transform3D] = []
var _shadow_pivot: Node3D
var _debug_figure_at := Vector2(999, 999)
var _shadow_mat: ShaderMaterial
# Virtual joystick (touch only)
var _stick: Control
var _stick_active := false
var _stick_id := -1
var _stick_base := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _stick_force := false
var _move_hold := 0.0
var _gait := 0.0
# 0.9 m per 0.8 s walk cycle: matches the animation, so the feet never slide.
const WALK_SPEED := 0.75   # 0.30 m stride x 2 steps / 0.8 s
# How far she may walk from the campfire, so she stays inside the fixed frame.
const WALK_RADIUS := 14.0
const CAM_DEADZONE := 0.9
# The pixel-frame mask was tuned for 960x540; at other window sizes it samples
# the low-res buffer at the wrong scale and the fire reads as flat orange
# slabs. Off by default, back on with --pixel-frame.
var _pixel_frame := OS.get_cmdline_user_args().has("--pixel-frame")
# Run cycle: 0.7 m stride x 2 / 0.533 s = 2.625 m/s. Default locomotion.
# Measured stride: 0.45 m per step, 2 steps per 0.8 s cycle = 1.125 m/s at 1x.
# The run is played 1.4x faster, so the feet stay planted at 1.575 m/s.
const RUN_BASE_SPEED := 1.26
const RUN_PLAYBACK := 1.75
# Hold a movement key this long to break into a run; tap to just walk.
const RUN_DELAY := 0.0
# Seconds to ramp between the walk and run gaits.
const GAIT_RAMP := 0.35
const RUN_SPEED := RUN_BASE_SPEED * RUN_PLAYBACK
# Shared moonlight direction (points towards the moon). Every unshaded material
# in the scene reads this uniform, so the light stays consistent.
const MOON_DIR := Vector3(-0.35, 0.86, 0.38)
const MOON_COLOR := Color(0.62, 0.70, 1.00)
var _blocks: Array = []

var _bgm: AudioStreamPlayer
var _fire_low: AudioStreamPlayer
var _fire_mid: AudioStreamPlayer
var _fire_high: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _flame_clock := 0.0
var _flame_shot := 0
var _flame_busy := false
var _hi_view: SubViewport
var _frame_layer: CanvasLayer
var _resize_queued := false
var _lo_view: SubViewport
var _hi_cam: Camera3D
var _lo_cam: Camera3D


func _ready() -> void:
	seed(7)
	for arg in OS.get_cmdline_user_args():
		if arg == "--walk-demo":
			_walk_demo = true
		if arg == "--walk-in-place":
			_force_walk = true
		if arg == "--walk-mode":
			_walk_mode = true
		if arg == "--run-mode":
			_run_mode = true
		if arg == "--touch":
			_stick_force = true
		if arg == "--orbit":
			_orbit = true
			_force_walk = true
		if arg.begins_with("--figure-at="):
			var parts := arg.substr(12).split(",")
			if parts.size() == 2:
				_debug_figure_at = Vector2(float(parts[0]), float(parts[1]))
		if arg.begins_with("--burn="):
			burn = clampf(float(arg.substr(7)), 0.0, 1.0)
	_build_world()
	_build_touch_controls()
	if _pixel_frame:
		_build_pixel_frame()
	_apply_moon()
	_build_ui()
	_build_audio()
	_apply_camera()
	if not OS.has_feature("web"):
		_unlock_audio()
		get_window().grab_focus()
	get_viewport().size_changed.connect(_layout_ui)
	get_viewport().size_changed.connect(_on_window_resized)
	_layout_ui()


func _process(delta: float) -> void:
	_drift_warmth(delta)
	_tick_sparks(delta)
	_tick_fire_particles(delta)
	_toggle_camera_key()
	_tick_hair_sway()
	_tick_character(delta)
	_apply_burn()
	_mix_audio()
	if OS.get_cmdline_user_args().has("--self-test") and Engine.get_process_frames() == 3:
		_run_self_test()
	if OS.get_cmdline_user_args().has("--shot"):
		var frame := Engine.get_process_frames()
		if frame == 8 or frame == 70 or frame == 140 or frame == 210 or frame == 280:
			_save_layers(frame)
	if OS.get_cmdline_user_args().has("--campfire-shot") and Engine.get_process_frames() == 8:
		_save_campfire_shot()
	if OS.get_cmdline_user_args().has("--perf"):
		var fr := Engine.get_process_frames()
		if fr == 60:
			_perf_t0 = Time.get_ticks_msec()
		elif fr == 260:
			var ms := float(Time.get_ticks_msec() - _perf_t0)
			print("PERF_FPS ", 200000.0 / maxf(ms, 1.0))
	if OS.get_cmdline_user_args().has("--campfire-late") and Engine.get_process_frames() == 110:
		print("FPS ", Engine.get_frames_per_second())
		_save_campfire_shot()
	var one_still := OS.get_cmdline_user_args().has("--flame-01")
	if (OS.get_cmdline_user_args().has("--flame-stills") or one_still) and not _flame_busy:
		_flame_clock += delta
		var marks: Array = [0.8] if one_still else [0.8, 3.4, 6.0, 8.6]
		if _flame_shot < marks.size() and _flame_clock >= float(marks[_flame_shot]):
			_flame_busy = true
			_save_flame_still(_flame_shot)


func _drift_warmth(delta: float) -> void:
	if warmth > 0.68:
		warmth -= 0.012 * delta
	elif warmth < 0.52:
		warmth += 0.01 * delta
	warmth = clampf(warmth, 0.4, 0.9)


func _tick_tongues(delta: float) -> void:
	for tongue in _tongues:
		tongue["life"] -= delta
		if tongue["life"] <= 0.0:
			_reset_tongue(tongue)
		tongue["pos"] += tongue["vel"] * delta * (0.65 + warmth * 0.6)
		if _blocked(tongue["pos"]):
			_reset_tongue(tongue)
		tongue["node"].position = tongue["pos"]
		tongue["node"].scale = Vector3.ONE * lerpf(0.55, 1.15, clampf(tongue["life"] / tongue["span"], 0.0, 1.0))


func _reset_tongue(tongue: Dictionary) -> void:
	tongue["span"] = randf_range(0.45, 0.9)
	tongue["life"] = tongue["span"]
	tongue["pos"] = Vector3(randf_range(-0.1, 0.1), randf_range(0.78, 1.05), randf_range(-0.04, 0.04))
	tongue["vel"] = Vector3(randf_range(-0.03, 0.03), randf_range(0.12, 0.28), 0.0)


func _tick_sparks(delta: float) -> void:
	for spark in _sparks:
		spark["life"] -= delta
		if spark["life"] <= 0.0:
			_reset_spark(spark)
		spark["vel"].y += delta * 0.4
		spark["pos"] += spark["vel"] * delta * (0.7 + warmth * 0.5)
		if _blocked(spark["pos"]):
			_reset_spark(spark)
		spark["node"].position = spark["pos"]
		spark["node"].visible = spark["life"] > 0.12


func _reset_spark(spark: Dictionary) -> void:
	spark["life"] = randf_range(0.4, 1.15)
	var crown := 0.95 + warmth * 0.7
	spark["pos"] = Vector3(randf_range(-0.04, 0.05), randf_range(crown, crown + 0.7), randf_range(-0.02, 0.02))
	spark["vel"] = Vector3(randf_range(-0.02, 0.025), randf_range(0.2, 0.38), 0.0)


func _build_world() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.030, 0.034, 0.048)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.38, 0.50)
	env.ambient_light_energy = 0.05
	world.environment = env
	add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(800, 800)
	plane.subdivide_width = 8
	plane.subdivide_depth = 8
	ground.mesh = plane
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Snow field: a standard lit material so it can actually RECEIVE the fire's
	# shadows (custom ShaderMaterial did not in GL Compatibility).
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.30, 0.32, 0.40)
	ground_mat.roughness = 0.9
	ground_mat.metallic = 0.0
	ground.material_override = ground_mat
	add_child(ground)

	_place_campfire()
	_add_moon_light()
	if not OS.get_cmdline_user_args().has("--no-props"):
		_build_scene_trees()
		_build_snow_drifts()

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.05
	_camera.far = 80.0
	_camera.size = DESKTOP_VIEW
	add_child(_camera)
	_camera.far = 400.0
	_place_camera()

	_build_character()
	if _debug_figure_at.x < 900.0 and _character:
		_character.position = Vector3(_debug_figure_at.x, 0.0, _debug_figure_at.y)

	_figure = Node3D.new()
	_figure.position = Vector3(-1.15, 0.0, 0.38)
	# The figure stays out of this view. The blend is the campfire.


func _place_campfire() -> void:
	var packed := load("res://art/campfire-stones.blend") as PackedScene
	var camp := packed.instantiate()
	camp.name = "Campfire"
	add_child(camp)
	var stone_shader := load("res://shaders/campfire_stone.gdshader")
	var log_mat := ShaderMaterial.new()
	log_mat.shader = load("res://shaders/campfire_log.gdshader")
	for node in camp.find_children("*", "MeshInstance3D", true, false):
		var key := node.name.to_lower()
		if key.begins_with("ground"):
			node.visible = false
		elif key.begins_with("stone"):
			# One material per stone so each rock gets its own tone offset.
			var sm := ShaderMaterial.new()
			sm.shader = stone_shader
			sm.set_shader_parameter("variation", randf_range(-0.04, 0.04))
			# Round the low-poly corners a little without touching the .blend.
			var stone_mesh := node.mesh as Mesh
			if stone_mesh:
				var box := stone_mesh.get_aabb()
				sm.set_shader_parameter("stone_center", box.get_center())
				sm.set_shader_parameter("stone_radius", box.size.length() * 0.30)
				sm.set_shader_parameter("roundness", 0.06)
			node.material_override = sm
		elif key.begins_with("log"):
			node.material_override = log_mat
		elif key.begins_with("flame"):
			# P0: the volumetric box below replaces the mesh flame.
			node.visible = false
	for light in camp.find_children("*", "Light3D", true, false):
		if light.name.to_lower().begins_with("fire"):
			# The blend's own light over-lights the snow field; our fire_light
			# replaces it below.
			light.light_energy = 0.0
			light.queue_free()
	for cam in camp.find_children("*", "Camera3D", true, false):
		cam.current = false
	var names: PackedStringArray = []
	for node in camp.find_children("*", "MeshInstance3D", true, false):
		names.append(node.name)
	print("CAMPFIRE ", ", ".join(names))
	_build_fire_glow()
	_build_ground_glow()
	_add_fire_light()
	if OS.get_cmdline_user_args().has("--no-shadows"):
		if _fire_light:
			_fire_light.shadow_enabled = false
	if OS.get_cmdline_user_args().has("--no-fire-light"):
		if _fire_light:
			_fire_light.light_energy = 0.0
	_build_flame_volume()
	_build_fire_sparks()


func _build_fire_glow() -> void:
	# Additive halo so the fire reads as a light source on the dark ground.
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 1.3)
	var node := MeshInstance3D.new()
	node.name = "fire_glow"
	node.mesh = quad
	node.position = Vector3(0.0, 0.42, 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = -1.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fire_glow.gdshader")
	node.material_override = mat
	_glow_mat = mat
	# Camera sits at (-1.55, *, 3.55): yaw the quad towards it. _face_camera
	# cannot be used here because it runs before the camera exists.
	node.rotation.y = atan2(-1.55, 3.55)
	add_child(node)

	# A1: a coal bed lying flat on the ground, so the flame has something warm
	# to come out of instead of touching dark wood.
	var coal_quad := QuadMesh.new()
	coal_quad.size = Vector2(0.46, 0.30)
	var coal := MeshInstance3D.new()
	coal.name = "fire_coals"
	coal.mesh = coal_quad
	coal.position = Vector3(0.0, -0.005, 0.0)
	coal.rotation.x = -PI / 2.0
	coal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	coal.sorting_offset = -2.0
	var coal_mat := ShaderMaterial.new()
	coal_mat.shader = load("res://shaders/fire_glow.gdshader")
	coal_mat.set_shader_parameter("tint", Color(1.0, 0.60, 0.28))
	coal_mat.set_shader_parameter("strength", 0.70)
	coal_mat.set_shader_parameter("falloff", 1.5)
	coal.material_override = coal_mat
	add_child(coal)


func _build_flame_volume() -> void:
	# P0: one box, one transparent material, the flame lives inside the shader.
	var box := BoxMesh.new()
	box.size = VOLUME_SIZE
	var node := MeshInstance3D.new()
	node.name = "flame_volume"
	node.mesh = box
	node.position = Vector3(0.0, VOLUME_SIZE.y * 0.5, 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = 1.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flame_volume.gdshader")
	mat.set_shader_parameter("box_size", VOLUME_SIZE)
	mat.set_shader_parameter("burn", burn)
	node.material_override = mat
	add_child(node)
	# The shader works in unrotated object space, so feed it the world origin.
	mat.set_shader_parameter("box_origin", node.global_position)
	_flame_mat = mat
	_build_fire_particles()


func _build_fire_particles() -> void:
	_fire_particles.resize(PARTICLE_COUNT)
	_fire_particle_vel.resize(PARTICLE_COUNT)
	_fire_particle_life.resize(PARTICLE_COUNT)
	_fire_particle_base.resize(PARTICLE_COUNT)
	for i in PARTICLE_COUNT:
		_respawn_fire_particle(i)
	_flame_mat.set_shader_parameter("fire_particles", _fire_particles)


func _respawn_fire_particle(i: int) -> void:
	var base := randf_range(0.07, 0.11)
	_fire_particle_base[i] = base
	_fire_particles[i] = Vector4(
		randf_range(-0.12, 0.12), randf_range(0.0, 0.10), randf_range(-0.12, 0.12), base)
	_fire_particle_vel[i] = Vector3(randf_range(-0.05, 0.05), randf_range(0.35, 0.75), randf_range(-0.05, 0.05))
	_fire_particle_life[i] = randf_range(0.70, 1.20)


func _tick_fire_particles(delta: float) -> void:
	if _fire_particles.is_empty() or _flame_mat == null:
		return
	_fire_time += delta
	for i in PARTICLE_COUNT:
		var q: Vector4 = _fire_particles[i]
		var p := Vector3(q.x, q.y, q.z)
		var v: Vector3 = _fire_particle_vel[i]
		var swirl := Vector3(
			sin(_fire_time * 5.0 + p.y * 9.0),
			0.0,
			cos(_fire_time * 4.2 + p.y * 7.0)) * 0.35
		var acc := Vector3(0.0, 3.2, 0.0) + swirl - Vector3(p.x, 0.0, p.z) * 4.0
		v = (v + acc * delta) * exp(-1.2 * delta)
		p += v * delta
		var life: float = _fire_particle_life[i] - delta
		if life <= 0.0 or p.y > 0.85:
			_respawn_fire_particle(i)
			continue
		_fire_particle_life[i] = life
		_fire_particle_vel[i] = v
		var grow := 0.65 + 0.45 * clampf(life, 0.0, 1.0)
		_fire_particles[i] = Vector4(p.x, p.y, p.z, _fire_particle_base[i] * grow)
	_flame_mat.set_shader_parameter("fire_particles", _fire_particles)


func _add_logs(material: Material) -> void:
	# A heap, not a cross and not a row of bars. Same thickness and length.
	# Pieces overlap under the flame and their ends stick out.
	var tones := [
		[Color(0.30, 0.12, 0.04), Color(0.58, 0.28, 0.10)],
		[Color(0.24, 0.09, 0.03), Color(0.50, 0.24, 0.08)],
		[Color(0.34, 0.14, 0.05), Color(0.64, 0.32, 0.12)],
	]
	# Same length and angle. Two ends clear the left rocks, two clear the right.
	var heap := [
		[Vector3(-0.30, 0.055, 0.16), -0.40, 1.25],
		[Vector3(-0.28, 0.09, 0.34), -0.38, 1.25],
		[Vector3(0.32, 0.055, 0.30), -0.40, 1.25],
		[Vector3(0.30, 0.09, 0.16), -0.42, 1.25],
	]
	for i in heap.size():
		var tone: Array = tones[i % tones.size()]
		var mesh := _log_mesh(tone[0], tone[1])
		var spec: Array = heap[i]
		var log := _add_mesh(mesh, material, spec[0])
		log.rotation.y = float(spec[1])
		log.scale = Vector3(float(spec[2]), 2.0, 1.4)
		_blocks.append(_aabb(log.position, Vector3(0.46, 0.08, 0.084), log.rotation.y))


func _add_rocks() -> void:
	var rock_mat := ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	# sides, radius, height, x, z, rot. One solid chunk each. Bigger on the sides.
	var layout := [
		[6, 0.17, 0.09, -0.32, 0.20, -0.3],
		[5, 0.14, 0.10, -0.16, 0.04, 0.4],
		[7, 0.17, 0.085, 0.34, 0.18, 0.2],
		[6, 0.13, 0.08, 0.18, 0.02, -0.5],
		[5, 0.11, 0.07, 0.00, -0.06, 0.6],
		[6, 0.09, 0.055, -0.14, 0.42, -0.2],
		[5, 0.08, 0.05, 0.02, 0.52, 0.3],
		[7, 0.09, 0.06, 0.18, 0.40, 0.1],
		[6, 0.12, 0.075, -0.22, 0.34, 0.5],
	]
	for spot in layout:
		var rock := _add_mesh(_rock_mesh(int(spot[0]), float(spot[1]), float(spot[2]), float(spot[5])), rock_mat, Vector3(spot[3], 0.0, spot[4]))
		rock.rotation.y = float(spot[5])


func _build_flame() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(8.0, 8.0)
	var flame := MeshInstance3D.new()
	flame.mesh = quad
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = load("res://shaders/flame.gdshader")
	_flame_mat.set_shader_parameter("viewport_size", get_viewport().get_visible_rect().size)
	_flame_mat.set_shader_parameter("mask_tex", load("res://assets/sprites/fusion-mask.png"))
	_flame_mat.set_shader_parameter("texel_px", 0.50)
	flame.material_override = _flame_mat
	flame.position = Vector3(0.0, 1.05, 0.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.sorting_offset = 1.0
	add_child(flame)
	_face_camera(flame)


func _build_tongues() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.22, 0.34)
	var tongue_mat := ShaderMaterial.new()
	tongue_mat.shader = load("res://shaders/tongue.gdshader")
	for _i in 4:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = tongue_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.sorting_offset = 2.0
		add_child(node)
		var tongue := {"node": node, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0, "span": 0.6}
		_reset_tongue(tongue)
		node.position = tongue["pos"]
		_face_camera(node)
		_tongues.append(tongue)


func _build_sparks() -> void:
	var mesh := _box_mesh(Vector3(0.016, 0.016, 0.016), Color(1, 0.72, 0.28))
	var spark_mat := ShaderMaterial.new()
	spark_mat.shader = load("res://shaders/spark.gdshader")
	for _i in 8:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = spark_mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.sorting_offset = 3.0
		add_child(node)
		var spark := {"node": node, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0}
		_reset_spark(spark)
		node.position = spark["pos"]
		_sparks.append(spark)


func _face_camera(node: Node3D) -> void:
	var away := node.global_position * 2.0 - _camera.global_position
	if away.length_squared() < 0.0001:
		return
	node.look_at(away, Vector3.UP)


func _build_figure(material: Material) -> void:
	_add_mesh(_box_mesh(Vector3(0.16, 0.28, 0.14), Color(0.18, 0.18, 0.22)), material, Vector3(-0.08, 0.14, 0), _figure)
	_add_mesh(_box_mesh(Vector3(0.16, 0.28, 0.14), Color(0.18, 0.18, 0.22)), material, Vector3(0.08, 0.14, 0), _figure)
	_add_mesh(_box_mesh(Vector3(0.36, 0.4, 0.2), Color(0.16, 0.17, 0.24)), material, Vector3(0, 0.46, 0), _figure)
	_add_mesh(_box_mesh(Vector3(0.4, 0.1, 0.22), Color(0.82, 0.22, 0.18)), material, Vector3(0, 0.64, 0), _figure)
	_add_mesh(_box_mesh(Vector3(0.2, 0.2, 0.18), Color(0.55, 0.6, 0.7)), material, Vector3(0, 0.8, 0), _figure)


func _apply_camera() -> void:
	# --portrait sets a close-up camera in _build_character(); keep it.
	if OS.get_cmdline_user_args().has("--portrait"):
		return
	# One framing rule for every window size: the vertical world height stays
	# DESKTOP_VIEW on landscape, and portrait keeps the same coverage but is
	# capped (above the cap the frustum produces the bottom band).
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.x / maxf(vp.y, 1.0)
	var want := DESKTOP_VIEW
	if aspect < 1.0:
		# keep the same HORIZONTAL field as the desktop view
		want = DESKTOP_VIEW * 1.1
	var cap := want
	_camera.size = clampf(want, 6.0, maxf(cap, 200.0))
	_place_camera()
	print("CAMP camera size ", _camera.size, " aspect ", snapped(aspect, 0.01))
	_sync_pixel_cams()


func _build_pixel_frame() -> void:
	# Low-res mask supplies the staircase. High-res keeps the soft flame.
	var view_size := get_viewport().get_visible_rect().size
	var step := 3
	var hi_size := Vector2i(maxi(int(view_size.x), 1), maxi(int(view_size.y), 1))
	var lo_size := Vector2i(maxi(hi_size.x / step, 1), maxi(hi_size.y / step, 1))
	_hi_view = _make_pixel_view(hi_size)
	_lo_view = _make_pixel_view(lo_size)
	_hi_cam = _hi_view.get_child(0) as Camera3D
	_lo_cam = _lo_view.get_child(0) as Camera3D
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_frame_layer = layer
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.size = view_size
	rect.position = Vector2.ZERO
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pixel_frame.gdshader")
	mat.set_shader_parameter("hi_tex", _hi_view.get_texture())
	mat.set_shader_parameter("lo_tex", _lo_view.get_texture())
	mat.set_shader_parameter("view_size", view_size)
	mat.set_shader_parameter("step_px", float(step))
	rect.material = mat
	_sync_pixel_cams()


func _make_pixel_view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.own_world_3d = false
	view.transparent_bg = false
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 0.05
	cam.far = 80.0
	view.add_child(cam)
	cam.make_current()
	return view


func _sync_pixel_cams() -> void:
	if _hi_cam == null or _camera == null:
		return
	for cam in [_hi_cam, _lo_cam]:
		cam.projection = _camera.projection
		cam.size = _camera.size
		cam.near = _camera.near
		cam.far = _camera.far
		cam.transform = _camera.global_transform


func _mobile_camera() -> bool:
	if OS.has_feature("android") or OS.has_feature("ios"):
		return true
	# Touch screens get the closer framing even on the web build.
	if DisplayServer.is_touchscreen_available():
		print("CAMP mobile framing (touchscreen)")
		return true
	if OS.has_feature("web"):
		var coarse: int = int(JavaScriptBridge.eval("""
			(('ontouchstart' in window) && window.matchMedia('(pointer: coarse)').matches) ? 1 : 0
		"""))
		return coarse == 1
	return false


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_sound_tex = load("res://assets/sprites/sound.png")
	_muted_tex = load("res://assets/sprites/muted.png")
	_mute = TextureButton.new()
	_mute.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mute.texture_normal = _sound_tex
	_mute.ignore_texture_size = true
	_mute.custom_minimum_size = Vector2(24, 24)
	_mute.size = Vector2(24, 24)
	_mute.pressed.connect(_toggle_mute)
	layer.add_child(_mute)


func _layout_ui() -> void:
	var vp := get_viewport().get_visible_rect().size
	var margin := _safe_margin()
	_mute.position = Vector2(vp.x - margin.x - 24.0, margin.y)


func _safe_margin() -> Vector2:
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 2.0 or win.y < 2.0:
		return Vector2(8, 8)
	var safe := DisplayServer.get_display_safe_area()
	var vp := get_viewport().get_visible_rect().size
	return Vector2(
		maxf(safe.position.x * vp.x / win.x, 6.0),
		maxf(safe.position.y * vp.y / win.y, 6.0)
	)


func _build_audio() -> void:
	_bgm = _player("res://assets/audio/bgm.wav", "Music", true)
	_fire_low = _player("res://assets/audio/fire_low.wav", "Fire", true)
	_fire_mid = _player("res://assets/audio/fire_mid.wav", "Fire", true)
	_fire_high = _player("res://assets/audio/fire_high.wav", "Fire", true)
	_breath = _player("res://assets/audio/breath.wav", "Fire", true)


func _player(path: String, bus: String, looped: bool) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	var stream := load(path) as AudioStreamWAV
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	player.stream = stream
	player.bus = bus
	add_child(player)
	return player


func _mix_audio() -> void:
	if not _audio_on:
		return
	var low := clampf((0.7 - warmth) / 0.35, 0.0, 1.0)
	var high := clampf((warmth - 0.45) / 0.35, 0.0, 1.0)
	var mid := clampf(1.0 - absf(warmth - 0.55) / 0.28, 0.0, 1.0)
	var total := maxf(low + mid + high, 0.001)
	_fire_low.volume_db = linear_to_db(maxf(low / total * 0.85, 0.0001))
	_fire_mid.volume_db = linear_to_db(maxf(mid / total * 0.85, 0.0001))
	_fire_high.volume_db = linear_to_db(maxf(high / total * 0.85, 0.0001))


func _unlock_audio() -> void:
	if _audio_on:
		return
	_audio_on = true
	_bgm.play()
	_fire_low.play()
	_fire_mid.play()
	_fire_high.play()
	_breath.play()
	_mix_audio()


func _toggle_mute() -> void:
	_unlock_audio()
	_muted = not _muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), _muted)
	_mute.texture_normal = _muted_tex if _muted else _sound_tex


func _run_self_test() -> void:
	var held := _figure.position
	print("SLICE_OK still ", held, " warmth=", warmth, " title=", Copy.TITLE)
	get_tree().quit()


func _save_flame_still(index: int) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "/cursor/stores/bc-139e4730-2238-4c0a-99bc-8db76b5fbf1e/media/fusion-layers/flame-%02d.png" % (index + 1)
	if image:
		image.save_png(path)
	print("FLAME_STILL ", index + 1, " t=", snapped(_flame_clock, 0.01))
	_flame_shot += 1
	_flame_busy = false
	if _flame_shot >= 4 or OS.get_cmdline_user_args().has("--flame-01"):
		get_tree().quit()


func _save_campfire_shot() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png("/tmp/godot-campfire.png")
	get_tree().quit()


func _save_layers(frame: int) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image:
		var name := "/cursor/stores/bc-139e4730-2238-4c0a-99bc-8db76b5fbf1e/media/fusion-layers/frame-%03d.png" % frame
		image.save_png(name)
	if frame >= 280:
		get_tree().quit()


func _aabb(center: Vector3, size: Vector3, rot_y: float) -> Dictionary:
	var c := absf(cos(rot_y))
	var s := absf(sin(rot_y))
	var extent := Vector3(
		c * size.x * 0.5 + s * size.z * 0.5,
		size.y * 0.5,
		s * size.x * 0.5 + c * size.z * 0.5
	)
	return {"min": center - extent, "max": center + extent}


func _blocked(point: Vector3) -> bool:
	for block in _blocks:
		var mn: Vector3 = block["min"]
		var mx: Vector3 = block["max"]
		if point.x > mn.x and point.x < mx.x and point.y > mn.y and point.y < mx.y and point.z > mn.z and point.z < mx.z:
			return true
	return false


func _push_blocks() -> void:
	for i in 4:
		var mn := Vector3(80, 80, 80)
		var mx := Vector3(81, 81, 81)
		if i < _blocks.size():
			mn = _blocks[i]["min"]
			mx = _blocks[i]["max"]
		_flame_mat.set_shader_parameter("bmin%d" % i, mn)
		_flame_mat.set_shader_parameter("bmax%d" % i, mx)


func _add_mesh(mesh: ArrayMesh, material: Material, at: Vector3, parent: Node = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	if parent == null:
		add_child(node)
	else:
		parent.add_child(node)
	return node


func _log_mesh(wood: Color, cut: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := Vector3(0.44, 0.055, 0.07)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), cut],
		[Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), cut],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), wood],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), wood],
		[Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), wood],
		[Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), wood],
	]
	for face in faces:
		var tint: Color = face[4]
		_tri(tool, face[0], face[1], face[2], tint)
		_tri(tool, face[1], face[3], face[2], tint)
	tool.generate_normals()
	return tool.commit()


func _rock_box(tool: SurfaceTool, center: Vector3, half: Vector3, body: Color, top: Color, dark: Color) -> void:
	var x := half.x
	var y := half.y
	var z := half.z
	var c := center
	var faces := [
		[c + Vector3(-x, y, z), c + Vector3(x, y, z), c + Vector3(-x, y, -z), c + Vector3(x, y, -z), top],
		[c + Vector3(-x, -y, -z), c + Vector3(x, -y, -z), c + Vector3(-x, -y, z), c + Vector3(x, -y, z), dark],
		[c + Vector3(x, y, z), c + Vector3(x, y, -z), c + Vector3(x, -y, z), c + Vector3(x, -y, -z), body],
		[c + Vector3(-x, y, -z), c + Vector3(-x, y, z), c + Vector3(-x, -y, -z), c + Vector3(-x, -y, z), dark],
		[c + Vector3(x, y, z), c + Vector3(-x, y, z), c + Vector3(x, -y, z), c + Vector3(-x, -y, z), body],
		[c + Vector3(-x, y, -z), c + Vector3(x, y, -z), c + Vector3(-x, -y, -z), c + Vector3(x, -y, -z), dark],
	]
	for face in faces:
		var tint: Color = face[4]
		_tri(tool, face[0], face[1], face[2], tint)
		_tri(tool, face[1], face[3], face[2], tint)


func _rock_mesh(sides: int, radius: float, height: float, seed: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Color(0.50, 0.49, 0.51)
	var side := Color(0.32, 0.31, 0.33)
	var dark := Color(0.22, 0.21, 0.23)
	var pts: Array[Vector2] = []
	for i in sides:
		var ang := TAU * float(i) / float(sides)
		var wobble := 0.78 + 0.28 * absf(sin(seed * 3.0 + float(i) * 1.9))
		pts.append(Vector2(cos(ang), sin(ang)) * radius * wobble)
	var crown := Vector3(0.0, height, 0.0)
	for i in sides:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % sides]
		var tint: Color = side if i % 2 == 0 else dark
		_tri(tool, crown, Vector3(p0.x, height, p0.y), Vector3(p1.x, height, p1.y), top)
		_tri(tool, Vector3(p0.x, 0.0, p0.y), Vector3(p1.x, 0.0, p1.y), Vector3(p1.x, height, p1.y), tint)
		_tri(tool, Vector3(p0.x, 0.0, p0.y), Vector3(p1.x, height, p1.y), Vector3(p0.x, height, p0.y), tint)
	return tool.commit()


func _box_mesh(size: Vector3, color: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz)],
		[Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz)],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz)],
		[Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
		[Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz)],
	]
	for face in faces:
		_tri(tool, face[0], face[1], face[2], color)
		_tri(tool, face[1], face[3], face[2], color)
	tool.generate_normals()
	return tool.commit()


func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 0.000001:
		return
	normal = normal.normalized()
	for point in [a, b, c]:
		tool.set_normal(normal)
		tool.set_color(color)
		tool.add_vertex(point)


func _build_fire_sparks() -> void:
	# P3: 60 sparks in one MultiMesh, animated entirely in the shader.
	var quad := QuadMesh.new()
	quad.size = Vector2(0.022, 0.022)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = 45
	for i in 45:
		var xf := Transform3D()
		xf.origin = Vector3(randf_range(-0.10, 0.10), randf_range(0.25, 0.55), randf_range(-0.10, 0.10))
		mm.set_instance_transform(i, xf)
		mm.set_instance_custom_data(i, Color(randf(), 0.0, 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = "fire_sparks"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = 2.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fire_sparks.gdshader")
	mat.set_shader_parameter("viewport_size", get_viewport().get_visible_rect().size)
	node.material_override = mat
	add_child(node)
	_spark_mat = mat


func _apply_burn() -> void:
	# One 0-1 value drives size, glow, sparks and the light.
	var breath := 0.05 * sin(_fire_time * 1.7) + 0.025 * sin(_fire_time * 4.3 + 1.2)
	var b := clampf(burn + breath, 0.0, 1.0)
	var scale_k := 0.6 + 0.7 * pow(b, 0.95)
	if _flame_mat:
		_flame_mat.set_shader_parameter("burn", b)
	if _glow_mat:
		_glow_mat.set_shader_parameter("strength", 0.18 + 0.30 * b)
	if _spark_mat:
		_spark_mat.set_shader_parameter("spark_amount", clampf(0.25 + 0.85 * b, 0.0, 1.0))
	if _fire_light:
		if OS.get_cmdline_user_args().has("--no-fire-light"):
			_fire_light.light_energy = 0.0
		elif OS.get_cmdline_user_args().has("--freeze-fire"):
			_fire_light.light_energy = _fire_light_base
		else:
			_fire_light.light_energy = _fire_light_base * pow(scale_k, 1.3) * (1.0 + 0.05 * sin(_fire_time * 11.0))


func _build_figure_blockout() -> void:
	# Placeholder for a small, slim, short-haired girl. Boxes only: this is for
	# scale and silhouette, not final art.
	var cloth := StandardMaterial3D.new()
	cloth.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloth.albedo_color = Color(0.235, 0.220, 0.270)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color(0.600, 0.470, 0.400)
	var hair := StandardMaterial3D.new()
	hair.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hair.albedo_color = Color(0.170, 0.130, 0.120)

	var body := Node3D.new()
	body.name = "figure_blockout"
	body.position = Vector3(-0.82, 0.0, 0.30)
	add_child(body)

	# thin legs
	_add_mesh(_box_mesh(Vector3(0.10, 0.66, 0.11), Color.WHITE), cloth, Vector3(-0.075, 0.33, 0), body)
	_add_mesh(_box_mesh(Vector3(0.10, 0.66, 0.11), Color.WHITE), cloth, Vector3(0.075, 0.33, 0), body)
	# narrow torso
	_add_mesh(_box_mesh(Vector3(0.28, 0.42, 0.17), Color.WHITE), cloth, Vector3(0, 0.89, 0), body)
	# thin arms
	_add_mesh(_box_mesh(Vector3(0.075, 0.40, 0.09), Color.WHITE), cloth, Vector3(-0.185, 0.90, 0), body)
	_add_mesh(_box_mesh(Vector3(0.075, 0.40, 0.09), Color.WHITE), cloth, Vector3(0.185, 0.90, 0), body)
	# head: slightly large for the cute proportion
	_add_mesh(_box_mesh(Vector3(0.24, 0.25, 0.23), Color.WHITE), skin, Vector3(0, 1.245, 0), body)
	# short bob: a cap over the skull and a short back
	_add_mesh(_box_mesh(Vector3(0.25, 0.09, 0.24), Color.WHITE), hair, Vector3(0, 1.355, -0.005), body)
	_add_mesh(_box_mesh(Vector3(0.24, 0.16, 0.09), Color.WHITE), hair, Vector3(0, 1.265, -0.125), body)
	_add_mesh(_box_mesh(Vector3(0.03, 0.13, 0.20), Color.WHITE), hair, Vector3(-0.125, 1.28, -0.01), body)
	_add_mesh(_box_mesh(Vector3(0.03, 0.13, 0.20), Color.WHITE), hair, Vector3(0.125, 1.28, -0.01), body)

	# Face the fire: -Z of the node points at the origin.
	body.rotation.y = atan2(-body.position.x, -body.position.z)


func _build_character() -> void:
	# Loads art/figure.blend and gives every surface a cel material.
	var packed := load("res://art/figure.blend") as PackedScene
	if packed == null:
		push_warning("figure.blend missing")
		return
	# The imported blend root carries the Z-up -> Y-up conversion rotation, so
	# drive a holder instead of rotating the imported node itself.
	var holder := Node3D.new()
	holder.name = "character"
	holder.position = Vector3(-0.82, 0.0, 0.30)
	add_child(holder)
	var fig: Node3D = packed.instantiate()
	holder.add_child(fig)
	_character = holder
	_cam_offset = _camera.global_position - holder.global_position
	holder.rotation.y = atan2(-holder.position.x, -holder.position.z)
	if OS.get_cmdline_user_args().has("--portrait"):
		holder.rotation.y = 2.75 if OS.get_cmdline_user_args().has("--back-view") else 0.25
		_camera.size = 1.72
		_camera.global_position = holder.global_position + Vector3(1.3, 1.45, 3.3)
		_camera.look_at(holder.global_position + Vector3(0.0, 0.82, 0.0))

	var palette := {
		"hair": Color(0.93, 0.84, 0.58),
		"skin": Color(0.91, 0.71, 0.55),
		"top": Color(0.44, 0.26, 0.62),
		"shorts": Color(0.09, 0.09, 0.10),
		"shoes": Color(0.11, 0.10, 0.12),
		"socks": Color(0.16, 0.15, 0.17),
		"eyes": Color(0.10, 0.08, 0.08),
		"scarf": Color(0.93, 0.85, 0.68),
		"hat": Color(0.78, 0.13, 0.12),
		"hat_trim": Color(0.93, 0.92, 0.88),
	}
	for node in fig.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var src: Material = mesh.surface_get_material(i)
			var key: String = src.resource_name.to_lower() if src else ""
			if not palette.has(key):
				key = "skin"
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/figure.gdshader")
			mat.set_shader_parameter("base_color", palette[key])
			# Hair soaks up less of the cool moon fill, so it stays blonde.
			mat.set_shader_parameter("moon_strength", 0.18 if key == "hair" else 0.42)
			mat.set_shader_parameter("sway", 1.0 if key == "hair" else 0.0)
			if key == "hair":
				_figure_hair_mats.append(mat)
			mesh.surface_set_material(i, mat)

	for ap in fig.find_children("*", "AnimationPlayer", true, false):
		_anim = ap
		break
	if _anim:
		print("ANIMS ", _anim.get_animation_list())
		# Blender actions import without looping; without this the walk freezes
		# on its last frame after one pass.
		for anim_name in ["Idle", "Walk", "Run"]:
			if _anim.has_animation(anim_name):
				_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		if _anim.has_animation("Idle") and not OS.get_cmdline_user_args().has("--no-anim"):
			_anim.play("Idle")

func _tick_character(delta: float) -> void:
	if _character == null:
		return
	var dir := Vector3.ZERO
	if _walk_demo:
		var t := _fire_time * 0.8
		dir = Vector3(cos(t), 0.0, sin(t))
	else:
		var ix := 0.0
		var iz := 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			iz -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			iz += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			ix -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			ix += 1.0
		if _stick_vec.length() > 0.15:
			ix = _stick_vec.x
			iz = _stick_vec.y
		if ix != 0.0 or iz != 0.0:
			# Move relative to the camera, so W always goes up the screen even
			# though the camera sits at a 40 degree isometric angle.
			var b := _camera.global_transform.basis
			var fwd := Vector3(-b.z.x, 0.0, -b.z.z).normalized()
			var right := Vector3(b.x.x, 0.0, b.x.z).normalized()
			dir = (right * ix + fwd * (-iz)).normalized()

	if _force_walk:
		# Debug: keep the walk cycle running while standing still.
		dir = Vector3.ZERO

	if _orbit:
		# Demo: run a circle around the fire, used for the promo capture.
		var a := _fire_time * 0.55
		var r := 1.8
		_character.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		_character.rotation.y = atan2(-sin(a), cos(a))   # face the tangent
		dir = Vector3.ZERO

	var walking := dir.length_squared() > 0.001 or _force_walk
	if walking and _move_hold == 0.0 and _anim:
		_anim.play("Walk", 0.05)
	if walking:
		_move_hold += delta
	else:
		_move_hold = 0.0
	# Gait blend: 0 = walk, 1 = run. It ramps instead of snapping, so there is
	# a real transition state between the two cycles.
	# Run is the default gait; hold Shift (or pass --walk-mode) to walk.
	var walk_held := Input.is_key_pressed(KEY_SHIFT) or _walk_mode
	var want_gait: float = 0.0
	if walking:
		want_gait = 0.0 if walk_held else 1.0
	_gait = move_toward(_gait, want_gait, delta / GAIT_RAMP)
	var running := _gait > 0.5
	var speed: float = lerp(WALK_SPEED, RUN_SPEED, _gait)
	if walking:
		dir = dir.normalized()
		if not _orbit:
			# Orbit sets position and facing directly; don't fight it here.
			_character.position += dir * speed * delta
			_character.rotation.y = lerp_angle(_character.rotation.y, atan2(dir.x, dir.z), 10.0 * delta)

	if _anim:
		var want := "Idle"
		if running:
			want = "Run"
		elif walking or _force_walk:
			want = "Walk"
		if not _anim.has_animation(want):
			want = "Walk"
		if _anim.current_animation != want and _anim.has_animation(want):
			_anim.play(want, 0.15)
		# Keep the feet planted: playback speed follows the current gait speed.
		var base: float = (RUN_BASE_SPEED * RUN_PLAYBACK) if want == "Run" else WALK_SPEED
		_anim.speed_scale = clampf(speed / base, 0.35, 2.0)
		if OS.get_cmdline_user_args().has("--anim-debug") and Engine.get_process_frames() % 30 == 0:
			print("ANIMDBG ", _anim.current_animation, " t=", _anim.current_animation_position, " walking=", walking)

	# The world is fixed; the camera trails the character so she never walks out
	# of frame. `--no-follow` freezes the camera on the campfire instead.
	if _follow_cam:
		# Dead zone: the frame only moves once she walks past CAM_DEADZONE of the
		# focus point, so standing by the fire keeps the composition still.
		var flat := Vector2(_character.global_position.x - _cam_focus.x,
			_character.global_position.z - _cam_focus.z)
		if flat.length() > CAM_DEADZONE:
			var push := flat.normalized() * (flat.length() - CAM_DEADZONE)
			_cam_focus += Vector3(push.x, 0.0, push.y)
		var want_pos := _cam_focus + _cam_offset
		_camera.global_position = _camera.global_position.lerp(want_pos, minf(1.0, 8.0 * delta))
		_camera.look_at(_cam_focus + Vector3(0.0, 0.72, 0.0))
	# The rendered image comes from the pixel-frame cameras, so they have to
	# follow the main camera every frame.
	_sync_pixel_cams()
	if OS.get_cmdline_user_args().has("--cam-debug") and Engine.get_process_frames() % 40 == 0:
		print("CAMDBG char=", _character.global_position.round(), " cam=", _camera.global_position.round(), " offset=", _cam_offset.round())


func _apply_moon() -> void:
	# One direction for every unshaded shader: this is the scene's "sky light".
	var dir := MOON_DIR.normalized()
	var col := Vector3(MOON_COLOR.r, MOON_COLOR.g, MOON_COLOR.b)
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			var mat: Material = mesh.surface_get_material(i)
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat
				sm.set_shader_parameter("moon_dir", dir)
				sm.set_shader_parameter("moon_color", col)
	print("MOON ", dir)


func _on_window_resized() -> void:
	# The pixel mask is built from the window size, so it has to be rebuilt when
	# the browser window changes. Debounce so dragging does not thrash.
	if _resize_queued:
		return
	_resize_queued = true
	await get_tree().create_timer(0.2).timeout
	_resize_queued = false
	if _hi_view:
		_hi_view.queue_free()
		_lo_view.queue_free()
		_hi_view = null
		_lo_view = null
	if _frame_layer:
		_frame_layer.queue_free()
		_frame_layer = null
	if _pixel_frame:
		_build_pixel_frame()


func _clamp_to_fire() -> void:
	# Keep her inside the framed area around the fire.
	var flat := Vector2(_character.position.x, _character.position.z)
	if flat.length() > WALK_RADIUS:
		flat = flat.normalized() * WALK_RADIUS
		_character.position.x = flat.x
		_character.position.z = flat.y


func _toggle_camera_key() -> void:
	# C toggles between the trailing camera and a camera pinned on the campfire.
	var held := Input.is_key_pressed(KEY_C)
	if held and not _c_key_held:
		_follow_cam = not _follow_cam
		print("CAMP CAM follow=", _follow_cam)
	_c_key_held = held


func _tick_hair_sway() -> void:
	# One global clock for the hair shader; speed adds a little extra swing.
	if _figure_hair_mats.is_empty():
		return
	var t := Time.get_ticks_msec() * 0.001
	for m in _figure_hair_mats:
		m.set_shader_parameter("sway_time", t)





func _build_touch_controls() -> void:
	# Touch builds only: macOS reports a touchscreen because of the trackpad,
	# which would put a joystick on the desktop.
	var touch := OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios")
	if not (_stick_force or touch):
		return
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_stick = Control.new()
	_stick.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_stick)
	_stick.draw.connect(_draw_stick)


func _draw_stick() -> void:
	if _stick == null:
		return
	var vp := get_viewport().get_visible_rect().size
	# Fixed logical size: a viewport-relative radius blows up on big desktop
	# windows while staying tiny on phones.
	# Bigger on phones (coarse pointer), small on a desktop browser.
	var r := 54.0 if _coarse_pointer() else 32.0
	var base := Vector2(r + 26.0, vp.y - r - 26.0)
	_stick.draw_circle(base, r, Color(1.0, 1.0, 1.0, 0.14))
	_stick.draw_circle(base, r * 0.72, Color(1.0, 1.0, 1.0, 0.10))
	var knob := base + _stick_vec * (r * 0.7)
	_stick.draw_circle(knob, r * 0.44, Color(1.0, 1.0, 1.0, 0.42))


func _input(event: InputEvent) -> void:
	if _stick == null:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not _stick_active:
			_stick_active = true
			_stick_id = t.index
			_stick_base = t.position
			_stick_vec = Vector2.ZERO
		elif not t.pressed and t.index == _stick_id:
			_stick_active = false
			_stick_id = -1
			_stick_vec = Vector2.ZERO
		_stick.queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _stick_active and d.index == _stick_id:
			var v := (d.position - _stick_base) / 60.0
			if v.length() > 1.0:
				v = v.normalized()
			_stick_vec = v
			_stick.queue_redraw()



func _place_camera() -> void:
	# Ortho rays are parallel: with a tall frustum the bottom edge starts BELOW
	# the ground and never hits it, leaving a black band. Pushing the eye back
	# along the view axis fixes that and does not change the framing at all.
	var aim := Vector3(-0.20, 0.45, 0.0)
	var elev := 40.0
	if OS.get_cmdline_user_args().has("--low-cam"):
		elev = 12.0
	var pitch := deg_to_rad(elev)
	var dir := Vector3(-1.35, 0.0, 2.60).normalized()
	var need := _camera.size * 0.5 * cos(pitch) / maxf(sin(pitch), 0.01)
	var horiz := maxf(dir.length(), need + 1.0)
	var eye := aim + Vector3(dir.x * horiz, horiz * tan(pitch), dir.z * horiz)
	_camera.look_at_from_position(eye, aim)
	_camera.make_current()
	_orient_tree_stars()


func _coarse_pointer() -> bool:
	if OS.has_feature("web"):
		return int(JavaScriptBridge.eval(
			"(('ontouchstart' in window) && matchMedia('(pointer: coarse)').matches) ? 1 : 0")) == 1
	return DisplayServer.is_touchscreen_available()


func _build_char_shadow() -> void:
	# Fake contact shadow that points away from the fire and stretches with the
	# distance, so it reads as firelight rather than a grey decal.
	_shadow_pivot = Node3D.new()
	add_child(_shadow_pivot)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	_char_shadow = MeshInstance3D.new()
	_char_shadow.mesh = quad
	_char_shadow.rotation.x = -PI / 2.0
	_char_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_char_shadow.sorting_offset = -3.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/blob_shadow.gdshader")
	_shadow_mat = mat
	_char_shadow.material_override = mat
	_shadow_pivot.add_child(_char_shadow)


func _tick_char_shadow() -> void:
	if _char_shadow == null or _character == null:
		return
	var p := _character.global_position
	_shadow_pivot.global_position = Vector3(p.x, 0.012, p.z)
	# direction from the fire (origin) to the character
	var away := Vector2(p.x, p.z)
	var dist := away.length()
	if dist < 0.05:
		away = Vector2(0.0, 1.0)
		dist = 0.05
	away = away / dist
	_shadow_pivot.rotation.y = atan2(away.x, away.y)
	var len_scale := clampf(0.9 + dist * 0.55, 0.9, 3.4)
	var w_scale := clampf(1.05 - dist * 0.12, 0.55, 1.05)
	_char_shadow.scale = Vector3(w_scale * 0.55, len_scale * 0.45, 1.0)
	_char_shadow.position = Vector3(0.0, 0.0, len_scale * 0.22)
	if _shadow_mat:
		var t := Time.get_ticks_msec() * 0.001
		_shadow_mat.set_shader_parameter("strength", 0.55 + 0.10 * sin(t * 7.3) + 0.05 * sin(t * 17.1))


func _add_fire_light() -> void:
	var light := OmniLight3D.new()
	light.name = "fire_light"
	light.position = Vector3(0.0, 2.0, 0.0)
	light.light_color = Color(1.0, 0.62, 0.28)
	light.light_energy = 4.0
	light.omni_range = 5.0
	light.omni_attenuation = 2.0
	light.shadow_enabled = true
	light.shadow_bias = 0.02
	light.shadow_blur = 0.3
	light.shadow_normal_bias = 1.2
	light.distance_fade_shadow = 100.0
	light.distance_fade_enabled = false
	light.distance_fade_begin = 2.0
	light.distance_fade_length = 5.0
	add_child(light)
	_fire_light = light
	_fire_light_base = light.light_energy


func _dump_shadow_casters() -> void:
	for n in get_children():
		if n is MeshInstance3D and n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			var ab: AABB = (n as MeshInstance3D).get_aabb()
			print("CASTER ", n.name, " size ", ab.size, " pos ", n.position)
	_dump_shadow_casters_deep(self)


func _dump_shadow_casters_deep(root: Node) -> void:
	for n in root.get_children():
		if n is MeshInstance3D and n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			var ab: AABB = (n as MeshInstance3D).get_aabb()
			print("CASTER ", n.name, " size ", ab.size, " pos ", n.global_position)
		_dump_shadow_casters_deep(n)


func _build_ground_glow() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(16.0, 16.0)
	var node := MeshInstance3D.new()
	node.name = "ground_glow"
	node.mesh = quad
	node.rotation.x = -PI / 2.0
	node.position = Vector3(0.0, 0.01, 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = -1.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground_glow.gdshader")
	node.material_override = mat
	add_child(node)


func _build_scene_trees() -> void:
	# Low-poly snow pines ring the clearing, dressed as Christmas trees:
	# coloured baubles on the cone layers plus a golden star on top.
	var pine_mat := ShaderMaterial.new()
	pine_mat.shader = load("res://shaders/scene_pine.gdshader")
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.085, 0.065, 0.055)
	trunk_mat.roughness = 0.95
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261206
	var baubles: Array[Transform3D] = []
	var bauble_colors: Array[Color] = []
	var stars: Array[Transform3D] = []
	var lights: Array[Transform3D] = []
	var light_phases: Array[float] = []
	var count := 16
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.22, 0.22)
		# three bands: a few close trees to frame the fire, a dense mid ring,
		# and deeper trees for depth. No perfect circle.
		var r: float
		if i % 5 == 0:
			r = rng.randf_range(4.5, 6.5)
		elif i % 3 == 0:
			r = rng.randf_range(12.5, 16.5)
		else:
			r = rng.randf_range(7.5, 11.5)
		var tree := Node3D.new()
		tree.name = "pine_%02d" % i
		tree.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		var sc := rng.randf_range(0.85, 1.35)
		tree.scale = Vector3(sc, sc * rng.randf_range(0.95, 1.25), sc)
		tree.rotation.y = rng.randf_range(0.0, TAU)
		add_child(tree)
		_build_one_pine(tree, pine_mat, trunk_mat, rng, baubles, bauble_colors, stars, lights, light_phases)
	_spawn_baubles(baubles, bauble_colors)
	_spawn_stars(stars)
	_spawn_tree_lights(lights, light_phases)


func _build_one_pine(parent: Node3D, mat: ShaderMaterial, trunk_mat: StandardMaterial3D, rng: RandomNumberGenerator, baubles: Array[Transform3D], bauble_colors: Array[Color], stars: Array[Transform3D], lights: Array[Transform3D], light_phases: Array[float]) -> void:
	var height := rng.randf_range(3.1, 4.4)
	# every tree carries a little snow, but how much varies from tree to tree.
	# A dedicated RNG keeps the snow tuning from shuffling the tree layout.
	var snow_rng := RandomNumberGenerator.new()
	snow_rng.seed = hash(parent.name)
	var tree_snow := snow_rng.randf_range(0.55, 1.0)
	# trunk
	var trunk := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.11
	cyl.height = height * 0.42
	cyl.radial_segments = 6
	cyl.rings = 1
	trunk.mesh = cyl
	trunk.material_override = trunk_mat
	trunk.position.y = height * 0.21
	parent.add_child(trunk)
	# christmas palette for the baubles
	var palette := [
		Color(0.86, 0.14, 0.12),   # red
		Color(0.96, 0.76, 0.24),   # gold
		Color(0.26, 0.46, 0.88),   # blue
		Color(0.22, 0.62, 0.32),   # green
		Color(0.92, 0.90, 0.84),   # white
	]
	# stacked cone layers, each a little narrower and shorter than the last
	# five short tiers with a big step between them: each tier's bottom sticks
	# out well beyond the tier below, so the tree reads as stacked layers
	# instead of one smooth cone.
	var layers := 5
	var top_y := height
	for i in layers:
		var t := float(i) / float(layers - 1)
		var br: float = lerp(1.06, 0.24, t) * rng.randf_range(0.94, 1.06)
		var ch: float = height * 0.25
		var cy: float = height * (0.215 + 0.185 * float(i))
		top_y = cy + ch * 0.5
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = br
		cm.height = ch
		cm.radial_segments = 7
		cm.rings = 1
		cone.mesh = cm
		# per-cone material so the shader knows this layer's height
		var cmat := ShaderMaterial.new()
		cmat.shader = mat.shader
		cmat.set_shader_parameter("cone_height", cm.height)
		cmat.set_shader_parameter("needle_color", mat.get_shader_parameter("needle_color"))
		cmat.set_shader_parameter("snow_color", mat.get_shader_parameter("snow_color"))
		cmat.set_shader_parameter("snow_seed", rng.randf_range(0.0, 100.0))
		# each tier gets its own dose: a light dusting on some, a thicker
		# band on others, but never fully bare
		var tier_snow: float = tree_snow * snow_rng.randf_range(0.35, 1.0)
		cmat.set_shader_parameter("snow_amount", tier_snow)
		cone.material_override = cmat
		cone.position.y = cy
		parent.add_child(cone)
		# baubles sitting on this layer's surface
		var nb := 3 if i < 2 else 2
		for k in nb:
			var ang := rng.randf_range(0.0, TAU)
			var f := rng.randf_range(0.12, 0.52)
			var rr: float = br * (1.0 - f) + 0.035
			var oy: float = cy - ch * 0.5 + f * ch
			var local := Vector3(cos(ang) * rr, oy, sin(ang) * rr)
			baubles.append(parent.transform * Transform3D(Basis().scaled(parent.scale), local))
			bauble_colors.append(palette[rng.randi() % palette.size()])
		# a ring of warm fairy lights below the baubles
		var nl := 5
		var base_ang := rng.randf_range(0.0, TAU)
		var lf := 0.16
		var lr: float = br * (1.0 - lf) + 0.03
		var ly: float = cy - ch * 0.5 + lf * ch
		for k in nl:
			var ang2 := base_ang + TAU * float(k) / float(nl)
			var loc2 := Vector3(cos(ang2) * lr, ly, sin(ang2) * lr)
			lights.append(parent.transform * Transform3D(Basis().scaled(parent.scale), loc2))
			light_phases.append(rng.randf())
	# golden star on top
	stars.append(parent.transform * Transform3D(Basis().scaled(parent.scale), Vector3(0.0, top_y + 0.10, 0.0)))


func _spawn_baubles(xforms: Array[Transform3D], colors: Array[Color]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	sphere.radial_segments = 8
	sphere.rings = 4
	mm.mesh = sphere
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = "baubles"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/scene_ornament.gdshader")
	node.material_override = mat
	add_child(node)


func _spawn_tree_lights(xforms: Array[Transform3D], phases: Array[float]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bulb := SphereMesh.new()
	bulb.radius = 0.045
	bulb.height = 0.09
	bulb.radial_segments = 6
	bulb.rings = 3
	mm.mesh = bulb
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_custom_data(i, Color(phases[i], 0.0, 0.0, 0.0))
	var node := MultiMeshInstance3D.new()
	node.name = "tree_lights"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/scene_tree_lights.gdshader")
	node.material_override = mat
	add_child(node)


func _make_star_mesh() -> ArrayMesh:
	# Proper five-pointed star: a flat star polygon extruded a little so it has
	# thickness, built once and shared by every tree via the MultiMesh.
	var outer := 0.19
	var inner := 0.078
	var half := 0.022
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in 10:
		var ang := PI * 0.5 + TAU * float(i) / 10.0
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector3(cos(ang) * r, sin(ang) * r, 0.0))
	for i in 10:
		var a := pts[i]
		var b := pts[(i + 1) % 10]
		# front (+Z) fan
		st.add_vertex(Vector3(0.0, 0.0, half))
		st.add_vertex(a + Vector3(0.0, 0.0, half))
		st.add_vertex(b + Vector3(0.0, 0.0, half))
		# back (-Z) fan
		st.add_vertex(Vector3(0.0, 0.0, -half))
		st.add_vertex(b + Vector3(0.0, 0.0, -half))
		st.add_vertex(a + Vector3(0.0, 0.0, -half))
		# side wall
		st.add_vertex(a + Vector3(0.0, 0.0, half))
		st.add_vertex(a + Vector3(0.0, 0.0, -half))
		st.add_vertex(b + Vector3(0.0, 0.0, -half))
		st.add_vertex(a + Vector3(0.0, 0.0, half))
		st.add_vertex(b + Vector3(0.0, 0.0, -half))
		st.add_vertex(b + Vector3(0.0, 0.0, half))
	st.generate_normals()
	return st.commit()


func _spawn_stars(xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _make_star_mesh()
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = "tree_stars"
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/scene_star.gdshader")
	node.material_override = mat
	add_child(node)
	_tree_stars = node
	_star_xforms = xforms


func _orient_tree_stars() -> void:
	# Stars are flat, so turn each one upright towards the camera.
	if _tree_stars == null or _star_xforms.is_empty():
		return
	var mm := _tree_stars.multimesh
	if mm == null:
		return
	var cam := _camera.global_position
	for i in _star_xforms.size():
		var xf := _star_xforms[i]
		var pos := xf.origin
		var d := cam - pos
		d.y = 0.0
		var yaw := 0.0
		if d.length_squared() > 0.0001:
			d = d.normalized()
			yaw = atan2(d.x, d.z)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(xf.basis.get_scale()), pos))


func _build_snow_drifts() -> void:
	# Half-buried flattened spheres read as soft snow mounds.
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/scene_snow.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for i in 10:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(2.2, 12.0)
		var mound := MeshInstance3D.new()
		mound.name = "drift_%02d" % i
		var sphere := SphereMesh.new()
		sphere.radius = rng.randf_range(0.45, 1.5)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		mound.mesh = sphere
		mound.material_override = mat
		var rr := sphere.radius
		mound.position = Vector3(cos(a) * r, -rr * 0.62, sin(a) * r)
		mound.scale = Vector3(rng.randf_range(0.9, 1.4), 0.45, rng.randf_range(0.9, 1.4))
		add_child(mound)


func _add_moon_light() -> void:
	# Cool directional fill so the snow and trees read at night without lifting
	# the ambient (which would flatten the firelight contrast).
	var moon := DirectionalLight3D.new()
	moon.name = "moon_light"
	moon.light_color = Color(0.60, 0.72, 1.0)
	moon.light_energy = 0.16
	moon.shadow_enabled = false
	add_child(moon)
	# moon_dir already points towards the moon; shine the light from there.
	var dir := MOON_DIR.normalized()
	moon.look_at(moon.global_position - dir, Vector3.UP)
