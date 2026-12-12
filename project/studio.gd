extends Control
const AureateTheme = preload("res://ui/aureate_theme.gd")
const Tracking = preload("res://tracking.gd")
const CinematicMaterials = preload("res://cinematic_materials.gd")
var cinematic_materials = CinematicMaterials.new()
var occultus_effects = preload("res://occultus_effects.gd").new()
var cinematic_finish: bool = true
var high_fidelity_preview: bool = OS.get_environment("OCNO_HIFI") == "1" or OS.get_name() == "Windows"
var finish_button: Button
var finish_status: Label
const LIGHTS = {
    "Noir": {"ambient":0.15,"exposure":0.94,"directions":[Vector3(-4,2.4,2.6),Vector3(3,1,2),Vector3(2,3,-2)],"energy":[3.7,0.16,4.0],"colors":[Color("ffe6cc"),Color("e8efff"),Color("c7ddff")]},
    "Neon Soft": {"ambient":0.10,"exposure":0.90,"directions":[Vector3(-2.8,3,3.2),Vector3(3.2,1.4,2.4),Vector3(1.2,2.8,-2.4)],"energy":[3.45,1.55,2.55],"colors":[Color("ff72d8"),Color("72fff6"),Color("5fd3ff")]},
    "Neon Vivid": {"ambient":0.06,"exposure":0.87,"directions":[Vector3(-2.9,3.2,3),Vector3(3.4,1.2,2.2),Vector3(1.2,3,-2.6)],"energy":[4.2,2.25,3.35],"colors":[Color("ff33cc"),Color("24f5ff"),Color("00d9ff")]},
    "Cinema Studio": {"ambient":0.14,"exposure":1.0,"directions":[Vector3(-3.0,2.2,3.7),Vector3(3.0,1.0,3.0),Vector3(1.8,2.5,-3.0)],"energy":[3.65,1.25,2.3],"colors":[Color("fff3e8"),Color("e6efff"),Color("dbe8ff")]}
}
var tracking = Tracking.new()
var obs_feed = preload("res://obs_feed.gd").new()
var vp: SubViewport
var world: Node3D
var camera: Camera3D
var env: Environment
var lamps: Array[DirectionalLight3D] = []
var spot: SpotLight3D
const SPOT_HOME = Vector3(-0.19,1.41,1.12)
const SPOT_TARGET = Vector3(0,0.79,0)
const LIGHT_SIDE_LIMIT: float = 75.0
var light_side_custom: bool = false
var light_side_deg: float = 0.0
var light_side_slider: HSlider
var light_side_label: Label
var preview: TextureRect
var preview_bg: ColorRect
var status_line: Label
var tracking_line: Label
var metrics: Label
var capture_line: Label
var output: Window
var output_bg: ColorRect
var capture_button: Button
var spot_button: Button
var active_character: String = "ocno"
var switching_character: bool = false
var character_buttons: Dictionary = {}
var slot_frames: Dictionary = {}
var chibi_face = preload("res://chibi/expressions.gd").new()
var chibi_skeleton: Skeleton3D
var chibi_head: int = -1
var chibi_torso: int = -1
var chibi_head_rest: Quaternion
var chibi_torso_rest: Quaternion
var chibi_torso_position: Vector3
var chibi_body: Vector3 = Vector3.ZERO
var ocno_diagnostics: Dictionary = {}
var model: Node3D
var meshes: Array[MeshInstance3D] = []
var morphs: Array = []
var bones: Array = []
var couture_count: int = 0
var lighting: String = "Noir"
var spotlight_on: bool = false
var capture_green: bool = false
var resolution: int = 768
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
# Positive values rotate the rendered image counterclockwise.
var output_roll: float = -5.0
var elapsed: float = 0.0
var save_due: float = -1.0
var model_ok: bool = false
var settings = ConfigFile.new()
var light_buttons: Dictionary = {}
var status_model: String = "No character loaded · ready for your own rig"
var body_rotation: Vector3 = Vector3.ZERO
var body_velocity: Vector3 = Vector3.ZERO
# Build 1.2: preserve original GLB material assignments; visual validation pending.
const NATIVE_GAIN = {"Noir":0.16,"Neon Soft":0.16,"Neon Vivid":0.14,"Cinema Studio":0.18}
const NATIVE_CHROMA = {"Noir":0.65,"Neon Soft":0.60,"Neon Vivid":0.76,"Cinema Studio":0.75}
const NATIVE_AMBIENT = {"Noir":0.20,"Neon Soft":0.16,"Neon Vivid":0.12,"Cinema Studio":0.18}
var light_gain: float = 1.0
var color_gain: float = 1.0
var capture_click_armed: bool = false
var last_capture_click: int = -1000
var dirty: bool = true
var was_animated: bool = false
var breathing_enabled: bool = true
# Session-only diagnostic controls; never overwrite the creator's saved setup.
var shoulders_enabled: bool = true
var collar_enabled: bool = true
var facial_deformation_enabled: bool = true
var dynamic_shadows_enabled: bool = true
var diagnostic_checks: Dictionary = {}
var breath_mix: float = 0.0
var speech_breath_depth: float = 1.0
var breath_applied: float = 0.0
var breath_binding: Dictionary = {}
# OcNo high-resolution mesh has weighted torso/collar bones, but no breathing morph.
var skeletal_idle_motion: bool = false
const IDLE_BREATH_PITCH: float = 0.006
const IDLE_BREATH_LIFT: float = 0.0015
const IDLE_BREATH_FORWARD: float = 0.0007
const IDLE_COLLAR_LIMIT: float = 0.026
var idle_motion_dt: float = 0.0

# Secondary garment motion: critically damped spring in pose space, no rigid-body or cloth nodes.
var shoulder_bindings: Dictionary = {}
var secondary_position: Vector2 = Vector2.ZERO
var secondary_velocity: Vector2 = Vector2.ZERO
var collar_position_neg: Vector3 = Vector3.ZERO
var collar_velocity_neg: Vector3 = Vector3.ZERO
var collar_position_pos: Vector3 = Vector3.ZERO
var collar_velocity_pos: Vector3 = Vector3.ZERO

# Exact critically damped step for a fixed target over dt; stable even after a slow frame.
func _spring_scalar(x: float, v: float, target: float, rate: float, dt: float) -> Vector2:
    var t: float = clampf(dt,0.0,0.15)
    var d: float = x-target
    var k: float = v+rate*d
    var decay: float = exp(-rate*t)
    return Vector2(target+(d+k*t)*decay,(v-rate*k*t)*decay)

func _step_secondary(h: Vector3, dt: float, breath: float) -> void:
    var relative: Vector3 = h-body_rotation
    # Lift the shoulder toward the tilt/turn; breathing adds a tiny symmetrical lift.
    var asymmetry: float = clampf(relative.z*2.6+relative.y*0.72,-1.0,1.0)
    var inhale: float = clampf(breath,0.0,1.0)*0.16
    var pitch: float = clampf(absf(relative.x)*0.44,0.0,0.20)
    var target: Vector2 = Vector2(clampf(inhale+pitch+maxf(-asymmetry,0.0)*0.76,0.0,1.0),clampf(inhale+pitch+maxf(asymmetry,0.0)*0.76,0.0,1.0))
    var a: Vector2 = _spring_scalar(secondary_position.x,secondary_velocity.x,target.x,9.0,dt)
    var b: Vector2 = _spring_scalar(secondary_position.y,secondary_velocity.y,target.y,9.0,dt)
    secondary_position=Vector2(clampf(a.x,0.0,1.0),clampf(b.x,0.0,1.0))
    secondary_velocity=Vector2(a.y,b.y)
    if not shoulders_enabled:
        secondary_position = Vector2.ZERO
        secondary_velocity = Vector2.ZERO
    # The two collar panels follow head motion with a slight delay and separate outward flex.
    var base: Vector3 = relative*(0.065 if skeletal_idle_motion else 0.20)
    var neg: Vector3 = (base+Vector3(0.008*breath,0.0,-0.026*secondary_position.x)).clamp(Vector3(-0.075,-0.075,-0.075),Vector3(0.075,0.075,0.075))
    var pos: Vector3 = (base+Vector3(0.008*breath,0.0,0.026*secondary_position.y)).clamp(Vector3(-0.075,-0.075,-0.075),Vector3(0.075,0.075,0.075))
    if skeletal_idle_motion:
        # Gentle breathing opens the collar slightly; no rigid-body/cloth solver.
        var limit: Vector3 = Vector3.ONE*IDLE_COLLAR_LIMIT
        neg = (base+Vector3(0.004*breath,0.0,0.004*breath)).clamp(-limit,limit)
        pos = (base+Vector3(0.004*breath,0.0,-0.004*breath)).clamp(-limit,limit)
    for axis in range(3):
        var n: Vector2 = _spring_scalar(collar_position_neg[axis],collar_velocity_neg[axis],neg[axis],12.0,dt)
        var q: Vector2 = _spring_scalar(collar_position_pos[axis],collar_velocity_pos[axis],pos[axis],12.0,dt)
        collar_position_neg[axis]=clampf(n.x,-0.075,0.075)
        collar_velocity_neg[axis]=n.y
        collar_position_pos[axis]=clampf(q.x,-0.075,0.075)
        collar_velocity_pos[axis]=q.y
    if not collar_enabled:
        collar_position_neg = Vector3.ZERO
        collar_position_pos = Vector3.ZERO
        collar_velocity_neg = Vector3.ZERO
        collar_velocity_pos = Vector3.ZERO

func _apply_secondary() -> void:
    for key in shoulder_bindings:
        var entry: Dictionary = shoulder_bindings[key]
        var mesh: MeshInstance3D = entry["mesh"]
        var weight: float = (secondary_position.x if key == "ocnoshoulderneg2" else secondary_position.y) if shoulders_enabled else 0.0
        mesh.set_blend_shape_value(int(entry["index"]),weight)
    for entry in bones:
        var key: String = entry["key"]
        if key.begins_with("ocnocollar"):
            var sk: Skeleton3D = entry["skeleton"]
            var rest: Quaternion = entry["rotation"]
            var c: Vector3 = (collar_position_neg if key == "ocnocollarleft050" else collar_position_pos) if collar_enabled else Vector3.ZERO
            sk.set_bone_pose_rotation(int(entry["index"]),rest*Basis.from_euler(c).get_rotation_quaternion())
    if skeletal_idle_motion:
        _apply_skeletal_idle_pose()

# Compose respiration with the tracked torso pose, compensating head orientation.
# No nonuniform scale: face, oral components and head accessories remain rigidly aligned.
func _apply_skeletal_idle_pose() -> void:
    var b: float = clampf(breath_applied,0.0,1.0) if breathing_enabled else 0.0
    var torso_q: Quaternion = Basis.from_euler(body_rotation+Vector3(IDLE_BREATH_PITCH*b,0.0,0.0)).get_rotation_quaternion()
    for entry in bones:
        var key: String = entry["key"]
        var sk: Skeleton3D = entry["skeleton"]
        var i: int = entry["index"]
        var rest: Quaternion = entry["rotation"]
        if key == "head":
            sk.set_bone_pose_rotation(i,torso_q.inverse()*rest*Basis.from_euler(tracking.head).get_rotation_quaternion())
        elif key == "ocnotorso050":
            sk.set_bone_pose_rotation(i,rest*torso_q)
            var pos: Vector3 = entry["position"]
            var offset: Vector3 = tracking.position*Vector3(0.045,0.025,0.025)
            sk.set_bone_pose_position(i,pos+offset+Vector3(0.0,IDLE_BREATH_LIFT*b,IDLE_BREATH_FORWARD*b))


# Quiet breathing: short smooth inspiration, slower expiration, brief relaxed pause.
# Approximately 12.5 cycles per minute; not a cloth solver or a tracked respiration signal.
func _breath_cycle(seconds: float) -> float:
    var phase: float = fposmod(seconds,4.8)
    if phase < 1.8:
        return 0.5-0.5*cos(PI*phase/1.8)
    if phase < 4.5:
        return 0.5+0.5*cos(PI*(phase-1.8)/2.7)
    return 0.0

func _ready() -> void:
    # Load the bundled application icon directly; no Godot editor import required.
    if DisplayServer.get_name() != "headless":
        var app_icon := preload("res://portable_assets.gd").png("res://ui/laurel_wreath.png")
        if not app_icon.is_empty():
            DisplayServer.set_icon(app_icon)
    process_mode = Node.PROCESS_MODE_ALWAYS
    Engine.max_fps = 30
    get_window().title = "Avatar Engine | Studio · Character-Free" if high_fidelity_preview else "Avatar Engine | Studio · Character-Free"
    get_window().min_size = Vector2i(1080,720)
    get_tree().root.gui_embed_subwindows = false
    _load_settings()
    if high_fidelity_preview:
        zoom = 0.28
        pan = Vector2.ZERO
        output_roll = 0.0
    # The simplified interface always runs the enhanced face and idle breathing.
    tracking.anatomical_face = true
    breathing_enabled = true
    if OS.get_cmdline_user_args().has("--graphics-test") or OS.get_cmdline_user_args().has("--material-test") or OS.get_cmdline_user_args().has("--obs-test") or OS.get_cmdline_user_args().has("--self-test"):
        breathing_enabled = false
    _build_world()
    _build_ui()
    _apply_lighting()
    # Show the interface before synchronous GLB import.
    await get_tree().process_frame
    # The shared edition never imports a built-in or remembered character.
    var selected_path: String = OS.get_environment("OCNO_LIBRARY_MODEL")
    if not selected_path.is_empty():
        _load_character(selected_path)
        if not model_ok:
            var reason: String = status_model
            _clear_character()
            status_line.text = reason + " · no character loaded"
    if not model_ok:
        finish_button.disabled = true
        finish_button.text = "Surface: no character"
        finish_status.text = "Load a compatible rigged GLB first"
        for key in diagnostic_checks:
            diagnostic_checks[key].disabled = true
        dirty = true
    _sync_character_slots()
    if OS.get_cmdline_user_args().has("--empty-test"):
        var passed: bool = not model_ok and model == null and meshes.is_empty() and morphs.is_empty() and bones.is_empty() and not occultus_effects.initialized and vp != null and tracking != null
        if OS.has_feature("windows") and not OS.has_feature("editor"):
            var assets = preload("res://portable_assets.gd")
            for path in ["res://ui/laurel_wreath.png", "res://ui/ivory.png", "res://ui/gold.png", "res://effects/smoke.png", "res://effects/marble.png"]:
                passed = passed and not assets.png(path).is_empty()
            for path in ["res://effects/Sunglasses.glb", "res://effects/BOWBOW.mp3", "res://effects/confetti-pop.mp3"]:
                passed = passed and not assets.bytes(path).is_empty()
        print("EMPTY_STARTUP_PASS" if passed else "EMPTY_STARTUP_FAIL")
        get_tree().quit(0 if passed else 1)
        return
    if OS.get_cmdline_user_args().has("--self-test"):
        print("Build Studio · Character-Free native import: ",status_model,"; surfaces=",couture_count,"; meshes=",meshes.size(),"; morph bindings=",morphs.size(),"; bones=",bones.size())
        get_tree().quit(0 if model_ok and not morphs.is_empty() and not bones.is_empty() else 1)
    elif OS.get_cmdline_user_args().has("--slot-test"):
        await _test_character_slots()
    elif OS.get_cmdline_user_args().has("--material-test"):
        await _test_materials()
    elif OS.get_cmdline_user_args().has("--obs-test"):
        await _test_obs_alpha()
    elif OS.get_cmdline_user_args().has("--graphics-test"):
        await _test_graphics_motion()

# Graphics-runtime acceptance check: inspect the real shared viewport and its raw RGBA packet.
# Run with a graphical Godot backend; headless dummy rendering cannot validate alpha.
func _test_obs_alpha() -> void:
    if not model_ok:
        printerr("FAIL: character did not load")
        get_tree().quit(1)
        return
    # Wait for render submission, then sample the actual viewport texture.
    vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    for i in range(3):
        await RenderingServer.frame_post_draw
    var image = vp.get_texture().get_image()
    if image == null or image.is_empty():
        printerr("FAIL: viewport did not produce pixels")
        get_tree().quit(1)
        return
    var encoded: PackedByteArray = obs_feed._pack_frame(image,1)
    if encoded.size() != 12+image.get_width()*image.get_height()*4 or encoded.decode_u32(8) != 1:
        printerr("FAIL: OBS RGBA packet is malformed")
        get_tree().quit(1)
        return
    var decoded = Image.create_from_data(encoded.decode_u32(0),encoded.decode_u32(4),false,Image.FORMAT_RGBA8,encoded.slice(12))
    var clear_pixels: int = 0
    var opaque_pixels: int = 0
    for y in range(0,decoded.get_height(),4):
        for x in range(0,decoded.get_width(),4):
            var alpha: float = decoded.get_pixel(x,y).a
            if alpha <= 0.01:
                clear_pixels += 1
            elif alpha >= 0.99:
                opaque_pixels += 1
    print("OBS RGBA ",decoded.get_width()," x ",decoded.get_height(),"; transparent samples=",clear_pixels,"; opaque samples=",opaque_pixels)
    var passed: bool = clear_pixels > 0 and opaque_pixels > 0
    print("PASS: character and alpha background present" if passed else "FAIL: expected both character and transparent background")
    get_tree().quit(0 if passed else 1)

func _load_settings() -> void:
    if settings.load("user://studio.cfg") != OK:
        return
    var saved = str(settings.get_value("studio","lighting","Noir"))
    if LIGHTS.has(saved):
        lighting = saved
    var saved_size = int(settings.get_value("studio","resolution",768))
    if saved_size in [512,768,1024]:
        resolution = saved_size
    tracking.host = str(settings.get_value("studio","vts_host","127.0.0.1"))
    tracking.port = clampi(int(settings.get_value("studio","vts_port",8001)),1,65535)
    tracking.mouth_gain = clampf(float(settings.get_value("studio","mouth_gain",1.43)),0.5,2.0)
    tracking.vowel_amount = clampf(float(settings.get_value("studio","vowels",0.125)),0,1)
    cinematic_finish = bool(settings.get_value("studio","cinematic_finish",true))
    zoom = clampf(float(settings.get_value("studio","zoom",1.0)),0.5,2.5)
    var saved_pan = settings.get_value("studio","pan",Vector2.ZERO)
    if saved_pan is Vector2:
        pan = saved_pan.clamp(Vector2(-0.5,-1.0 if high_fidelity_preview else -0.5),Vector2(0.5,1.0 if high_fidelity_preview else 0.5))
    output_roll = clampf(float(settings.get_value("studio","output_roll_deg_r1",-5.0)),-15.0,15.0)
    capture_green = false
    light_gain = clampf(float(settings.get_value("studio","light_gain_build1",1.0)),0.05,2.0)
    color_gain = clampf(float(settings.get_value("studio","color_gain_build1",1.0)),0.0,1.25)
    light_side_custom = bool(settings.get_value("studio","light_side_custom",false))
    var saved_side: float = float(settings.get_value("studio","light_side_deg",0.0))
    light_side_deg = clampf(saved_side,-LIGHT_SIDE_LIMIT,LIGHT_SIDE_LIMIT) if is_finite(saved_side) else 0.0

func _schedule_save() -> void:
    # Comparison previews must not overwrite installed creator preferences.
    return

func _save() -> void:
    save_due = -1.0

func _build_world() -> void:
    vp = SubViewport.new()
    vp.name = "SingleCharacterRenderer"
    vp.size = Vector2i(resolution,resolution)
    vp.own_world_3d = true
    vp.transparent_bg = true
    vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    add_child(vp)
    world = Node3D.new()
    vp.add_child(world)
    env = Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("e9f1ff")
    env.ambient_light_energy = 0.15
    env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
    env.ambient_light_color = Color("f3f0ed")
    var we = WorldEnvironment.new()
    we.environment = env
    world.add_child(we)
    camera = Camera3D.new()
    camera.fov = 35
    camera.near = 0.02
    camera.far = 5.0
    world.add_child(camera)
    camera.current = true
    _frame()
    for i in range(3):
        var lamp = DirectionalLight3D.new()
        lamp.shadow_enabled = i == 0
        lamp.directional_shadow_max_distance = 3.0
        lamp.shadow_opacity = 0.65
        world.add_child(lamp)
        lamps.append(lamp)
    spot = SpotLight3D.new()
    spot.light_color = Color("fff6e8")
    spot.light_energy = 6.0
    spot.spot_angle = rad_to_deg(0.19)
    spot.spot_range = 3.0
    spot.spot_attenuation = 1.0
    spot.shadow_enabled = true
    world.add_child(spot)
    spot.position = SPOT_HOME
    spot.look_at(SPOT_TARGET,Vector3.UP)
    spot.hide()

func _frame() -> void:
    if camera == null:
        return
    var center = Vector3(pan.x,(0.0 if high_fidelity_preview else 0.69)+pan.y,0)
    camera.position = center+Vector3(0,0,0.98/zoom)
    camera.look_at(center,Vector3.UP)
    # Inverse camera roll rotates the shared rendered image without changing the rig.
    camera.rotate_object_local(Vector3(0,0,1),-deg_to_rad(output_roll))
    dirty = true

func _stabilize_surface(m: StandardMaterial3D, two_sided: bool = false) -> void:
    m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
    m.alpha_scissor_threshold = 0.0
    m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
    m.no_depth_test = false
    if two_sided:
        m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.albedo_color = Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, 1.0)
    m.roughness = maxf(m.roughness, 0.88)
    m.metallic = minf(m.metallic, 0.02)
    m.metallic_specular = minf(m.metallic_specular, 0.12)
    m.clearcoat_enabled = false
    if m.normal_enabled:
        m.normal_scale = minf(m.normal_scale, 0.18)

func _apply_couture(state: GLTFState) -> void:
    # Build 1.2 recovery strategy: preserve the GLB's original material-slot assignments.
    # The earlier fixes likely contaminated at least one coat surface by remapping a shared slot.
    # Here we avoid slot-specific texture replacement entirely and only stabilize imported materials.
    var materials = state.get_materials()
    if materials.is_empty():
        push_warning("No imported materials were found")
        return
    for m in materials:
        if not m is StandardMaterial3D:
            continue
        _stabilize_surface(m)
        if m.resource_name.begins_with("Chest pocket buttons") or CinematicMaterials.material_key(m.resource_name) == "jacket":
            m.vertex_color_use_as_albedo = true
        couture_count += 1

func _load_character(path: String = "") -> void:
    if path.is_empty():
        path = OS.get_environment("OCNO_MODEL")
    if path.is_empty() or not FileAccess.file_exists(path):
        _model_error("Verified character asset not found. Launch using the character registry.")
        return
    var import_started: int = Time.get_ticks_msec()
    var doc = GLTFDocument.new()
    var state = GLTFState.new()
    var err = doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state)
    if err != OK:
        _model_error("GLB import failed (Godot error "+str(err)+"). Original files unchanged.")
        return
    if not high_fidelity_preview:
        _apply_couture(state)
    var loaded = doc.generate_scene(state)
    if not loaded is Node3D:
        if loaded != null:
            loaded.free()
        _model_error("GLB generated no 3D scene")
        return
    model = loaded
    world.add_child(model)
    _collect(model)
    if meshes.is_empty() or morphs.is_empty() or bones.is_empty():
        _model_error("Character imported but mesh, facial targets or head rig could not be bound")
        return
    var head_found = false
    for entry in bones:
        if entry["key"] == "head":
            head_found = true
    if not head_found:
        _model_error("Character imported but Head bone is unavailable")
        return
    if high_fidelity_preview:
        shoulders_enabled = false
        skeletal_idle_motion = path.get_file() == "OcNo_textured_full_rigged.glb" and OS.get_environment("OCNO_LIBRARY_MODEL").is_empty()
        breathing_enabled = breathing_enabled and (skeletal_idle_motion or not breath_binding.is_empty())
        facial_deformation_enabled = true
        # Do not override the authentic embedded Meshy material or generate new texture maps.
        var torso_found: bool = false
        for entry in bones:
            if entry["key"] == "ocnotorso050":
                torso_found = true
        if not torso_found:
            _model_error("Merged character imported but torso bone could not be bound")
            return
        model_ok = true
        dirty = true
        var bound: Dictionary = {}
        for entry in morphs:
            bound[entry["key"]] = true
        for required in ["jawopen", "mouthsmileleft", "mouthsmileright", "browouterupleft", "browouterupright", "browinnerup", "eyeblinkleft", "eyeblinkright"]:
            if not bound.has(required):
                model_ok = false
                _model_error("Facial rig import incomplete: " + required)
                return
        status_model = "Custom character · %d expression bindings · original PBR" % bound.size()
        status_line.text = status_model
        if finish_button != null:
            finish_button.text = "Surface: original Meshy PBR"
            finish_button.disabled = true
        if finish_status != null:
            finish_status.text = "Original source textures + blended join"
        for effect in ["breath", "shoulders"]:
            if diagnostic_checks.has(effect):
                var check = diagnostic_checks[effect]
                if check is BaseButton:
                    var available: bool = effect == "breath" and (skeletal_idle_motion or not breath_binding.is_empty())
                    check.set_pressed_no_signal(available and breathing_enabled)
                    check.disabled = not available
        for entry in bones:
            if entry["key"] == "head":
                occultus_effects.bind(vp,model,entry["skeleton"],int(entry["index"]),"custom")
                break
        print("OCNO_HIFI_IMPORT_OK: ",status_model," · bound bones=",bones.size()," · import ms=",Time.get_ticks_msec()-import_started)
        return
    cinematic_materials.bind_meshes(meshes)
    _apply_finish()
    if breath_binding.is_empty():
        push_warning("Breathing morph not imported; idle breathing unavailable.")
    model_ok = true
    dirty = true
    status_model = "OcNo 053R3 loaded · %d material upgrades · %d facial bindings" % [couture_count,morphs.size()]
    status_line.text = status_model
    print(status_model," · import ms=",Time.get_ticks_msec()-import_started)

func _apply_finish() -> void:
    var count: int = cinematic_materials.bindings.size()
    var ready: bool = count == CinematicMaterials.EXPECTED_SURFACES and cinematic_materials.failures == 0
    cinematic_materials.apply(cinematic_finish and ready)
    var active: int = cinematic_materials.active_count()
    if cinematic_finish and ready and active != count:
        cinematic_materials.apply(false)
        ready = false
        active = cinematic_materials.active_count()
    if finish_button != null:
        finish_button.text = ("Surface: cinematic HD" if cinematic_finish else "Surface: classic") if ready else "Surface: classic (HD unavailable)"
    if finish_status != null:
        if ready and cinematic_finish:
            finish_status.text = "HD active: %d/%d surfaces" % [active,count]
        elif ready:
            finish_status.text = "Classic active · HD ready"
        else:
            finish_status.text = "HD unavailable: %d/%d bound" % [count,CinematicMaterials.EXPECTED_SURFACES]
        finish_status.tooltip_text = cinematic_materials.describe()
    print("Surface mode: requested HD=",cinematic_finish,"; active HD=",active,"; bound=",count,"; failures=",cinematic_materials.failures)
    dirty = true

func _toggle_finish() -> void:
    cinematic_finish = not cinematic_finish
    _apply_finish()
    _schedule_save()

# Graphical acceptance test: inspect the real viewport and allocated control rectangles.
# Never run with a headless dummy renderer; no tracking or OBS connection is required.
func _render_test_image() -> Image:
    for i in range(3):
        vp.render_target_update_mode = SubViewport.UPDATE_ONCE
        await RenderingServer.frame_post_draw
    return vp.get_texture().get_image()

func _image_difference(a: Image, b: Image) -> float:
    if a == null or b == null or a.is_empty() or b.is_empty() or a.get_size() != b.get_size():
        return -1.0
    var total: float = 0.0
    var samples: int = 0
    for y in range(0,a.get_height(),3):
        for x in range(0,a.get_width(),3):
            var p: Color = a.get_pixel(x,y)
            var q: Color = b.get_pixel(x,y)
            if p.a > 0.95 and q.a > 0.95:
                total += (absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b))/3.0
                samples += 1
    return total / float(samples) if samples > 0 else -1.0

func _test_materials() -> void:
    var passed: bool = model_ok and cinematic_materials.bindings.size() == CinematicMaterials.EXPECTED_SURFACES and cinematic_materials.failures == 0
    if not passed:
        printerr("FAIL: model or HD material bindings unavailable")
        get_tree().quit(1)
        return
    # Wait for the containers to resolve real sizes after model load.
    await get_tree().process_frame
    await get_tree().process_frame
    var visible_rect: Rect2 = get_viewport_rect()
    var stage_area = find_child("CharacterPreviewArea",true,false) as Control
    var level = find_child("OutputLevelSlider",true,false) as HSlider
    var light = find_child("LightDirectionSlider",true,false) as HSlider
    var angle = find_child("OutputLevelReadout",true,false) as Label
    var direction = find_child("LightDirectionReadout",true,false) as Label
    var layout_ok: bool = stage_area != null and level != null and light != null and angle != null and direction != null
    if layout_ok:
        for control in [stage_area,level,light,angle,direction]:
            layout_ok = layout_ok and visible_rect.encloses(control.get_global_rect())
        layout_ok = layout_ok and stage_area.size.y >= 270.0 and angle.size.y < 45.0 and direction.size.y < 45.0
        print("Layout: preview=",stage_area.size,"; level=",level.get_global_rect(),"; light=",light.get_global_rect(),"; readout heights=",angle.size.y,"/",direction.size.y)
    passed = passed and layout_ok
    cinematic_materials.apply(false)
    for binding in cinematic_materials.bindings:
        passed = passed and binding["mesh"].get_active_material(binding["surface"]) == binding["original"]
    var classic: Image = await _render_test_image()
    cinematic_materials.apply(true)
    passed = passed and cinematic_materials.active_count() == CinematicMaterials.EXPECTED_SURFACES
    var hd: Image = await _render_test_image()
    var hd_diff: float = _image_difference(classic,hd)
    # Exercise actual slider signal and renderer, not just the azimuth formula.
    if light != null:
        light.value = -75.0
        var left_image: Image = await _render_test_image()
        light.value = 75.0
        var right_image: Image = await _render_test_image()
        var light_diff: float = _image_difference(left_image,right_image)
        passed = passed and light_diff > 0.002
        print("Rendered light L/R mean RGB difference: ",light_diff)
        if left_image != null and right_image != null:
            left_image.save_png("user://visual_light_left.png")
            right_image.save_png("user://visual_light_right.png")
    passed = passed and hd_diff > 0.002
    # Render matched framing and resolution for the old and new light setups.
    # No extra renderer, no tracking or OBS connection and no setting persistence.
    spotlight_on = false
    light_gain = 1.0
    color_gain = 1.0
    light_side_custom = false
    lighting = "Noir"
    _apply_lighting()
    var noir_image: Image = await _render_test_image()
    lighting = "Cinema Studio"
    _apply_lighting()
    var cinema_image: Image = await _render_test_image()
    var cinema_diff: float = _image_difference(noir_image,cinema_image)
    passed = passed and cinema_diff > 0.002
    if noir_image != null and cinema_image != null:
        noir_image.save_png("user://visual_noir.png")
        cinema_image.save_png("user://visual_cinema_studio.png")
    print("Cinema vs Noir mean RGB difference: ",cinema_diff)
    if classic != null and hd != null:
        classic.save_png("user://visual_classic.png")
        hd.save_png("user://visual_hd.png")
    # Cancel any scheduled persistence from exercising the slider.
    save_due = -1.0
    print("Cinematic surfaces: ",cinematic_materials.active_count(),"/",CinematicMaterials.EXPECTED_SURFACES," active; HD mean RGB difference: ",hd_diff,"; layout: ",layout_ok,"; pass: ",passed)
    print("Comparison PNG directory: ",ProjectSettings.globalize_path("user://"))
    get_tree().quit(0 if passed else 1)

func _model_error(message: String) -> void:
    status_model = message
    status_line.text = message
    push_error(message)

func _norm(s: String) -> String:
    return s.to_lower().replace("_","").replace("-","").replace(" ","")

func _collect(node: Node) -> void:
    if node is MeshInstance3D and node.mesh != null:
        meshes.append(node)
        for i in range(node.get_blend_shape_count()):
            var key = _norm(str(node.mesh.get_blend_shape_name(i)))
            if key == "idlebreath124":
                breath_binding = {"mesh":node,"index":i}
            elif key in ["ocnoshoulderneg2","ocnoshoulderpos2"]:
                shoulder_bindings[key] = {"mesh":node,"index":i}
            else:
                morphs.append({"mesh":node,"index":i,"key":key})
    if node is Skeleton3D:
        for i in range(node.get_bone_count()):
            var key = _norm(str(node.get_bone_name(i)))
            if key in ["head","ocnotorso050","ocnocollarleft050","ocnocollarright050","ocnonegclavicle052","ocnoposclavicle052"]:
                bones.append({"skeleton":node,"index":i,"key":key,"rotation":node.get_bone_pose_rotation(i),"position":node.get_bone_pose_position(i)})
    for child in node.get_children():
        _collect(child)

# Absolute horizontal azimuth: negative = screen left, positive = screen right.
# Rotate the original vector rather than accumulating rotations. Keep elevation and
# distance unchanged. A preset reset returns the exact original vector.
func _light_azimuth(direction: Vector3) -> float:
    return rad_to_deg(atan2(direction.x,direction.z))

func _light_position(home: Vector3) -> Vector3:
    if not light_side_custom:
        return home
    return home.rotated(Vector3.UP,deg_to_rad(light_side_deg-_light_azimuth(home)))

func _current_light_side() -> float:
    if light_side_custom:
        return light_side_deg
    var home: Vector3 = SPOT_HOME if spotlight_on else LIGHTS[lighting]["directions"][0]
    return _light_azimuth(home)

func _sync_light_side_ui() -> void:
    if light_side_slider == null or light_side_label == null:
        return
    var degrees: float = _current_light_side()
    light_side_slider.set_value_no_signal(degrees)
    var side: String = "Center" if absf(degrees) < 0.5 else ("Left %.0f°" % absf(degrees) if degrees < 0.0 else "Right %.0f°" % degrees)
    light_side_label.text = side

func _set_light_side(degrees: float) -> void:
    if not is_finite(degrees):
        return
    light_side_custom = true
    light_side_deg = clampf(degrees,-LIGHT_SIDE_LIMIT,LIGHT_SIDE_LIMIT)
    _apply_lighting()
    _schedule_save()

func _reset_light_side() -> void:
    light_side_custom = false
    _apply_lighting()
    _schedule_save()

func _apply_lighting() -> void:
    dirty = true
    var p = LIGHTS[lighting]
    env.ambient_light_energy = (0.025 if spotlight_on else float(NATIVE_AMBIENT[lighting])) * light_gain
    var cinema: bool = lighting == "Cinema Studio" and not spotlight_on
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if cinema else Environment.TONE_MAPPER_LINEAR
    env.tonemap_exposure = 1.0
    var chroma = clampf(float(NATIVE_CHROMA[lighting])*color_gain,0.0,1.0)
    var gain = float(NATIVE_GAIN[lighting])*light_gain
    spot.light_energy = 0.75 * light_gain
    spot.position = _light_position(SPOT_HOME)
    spot.look_at(SPOT_TARGET,Vector3.UP)
    for i in range(3):
        var d: Vector3 = p["directions"][i]
        lamps[i].position = _light_position(d) if i == 0 else d
        lamps[i].look_at(Vector3.ZERO,Vector3.UP)
        lamps[i].light_energy = 0.0 if spotlight_on else float(p["energy"][i])*gain
        var original_color: Color = p["colors"][i]
        lamps[i].light_color = Color.WHITE.lerp(original_color,chroma)
        lamps[i].visible = not spotlight_on
    spot.visible = spotlight_on
    if preview_bg != null:
        preview_bg.color = Color("08080b") if spotlight_on else Color("292d33")
    for key in light_buttons:
        light_buttons[key].set_pressed_no_signal(key==lighting and not spotlight_on)
    if spot_button != null:
        spot_button.set_pressed_no_signal(spotlight_on)
    _sync_light_side_ui()

func _choose_light(name: String) -> void:
    lighting = name
    spotlight_on = false
    _apply_lighting()
    _schedule_save()

func _toggle_spot() -> void:
    spotlight_on = not spotlight_on
    _apply_lighting()

func _style(color: Color, border: Color, _radius: int = 0) -> StyleBoxFlat:
    var sb = StyleBoxFlat.new()
    sb.bg_color = color
    sb.border_color = border
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(0)
    sb.content_margin_left = 12
    sb.content_margin_right = 12
    sb.content_margin_top = 10
    sb.content_margin_bottom = 10
    return sb

func _raised_panel(_fill: Color, _edge: Color, _radius: int = 0) -> StyleBoxTexture:
    return AureateTheme.panel_skin()

func _section_rule(parent: Node) -> void:
    var sep := HSeparator.new()
    var line := StyleBoxLine.new()
    line.color = Color("d6c7aa")
    line.thickness = 1
    sep.add_theme_stylebox_override("separator",line)
    parent.add_child(sep)

func _label(parent: Node, value: String, size: int = 14, color: Color = Color("53452e")) -> Label:
    var label = Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size",size)
    label.add_theme_color_override("font_color",color)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    parent.add_child(label)
    return label

func _button(parent: Node, value: String, action: Callable, dark: bool = false) -> Button:
    var b = Button.new()
    b.text = value
    b.custom_minimum_size = Vector2(0,32)
    AureateTheme.button_style(b,dark)
    b.pressed.connect(action)
    parent.add_child(b)
    return b

func _panel(parent: Node, width: int) -> VBoxContainer:
    var panel = PanelContainer.new()
    panel.custom_minimum_size.x = width
    panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
    parent.add_child(panel)
    # Side panels scroll independently instead of setting the stage's minimum height.
    var scroll = ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    panel.add_child(scroll)
    var v = VBoxContainer.new()
    v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    v.add_theme_constant_override("separation",8)
    scroll.add_child(v)
    return v

# Separate framed sections, retaining the original controls and signal bindings.
func _gui_card(parent: VBoxContainer) -> VBoxContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel",AureateTheme.panel_skin())
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(panel)
    var contents := VBoxContainer.new()
    contents.add_theme_constant_override("separation",4)
    panel.add_child(contents)
    return contents

# Styled stage control: the user's protractor convention is the displayed value.
# The existing camera and preference use signed roll, so 185 degrees maps to -5.
func _level_track(color: Color, height: int) -> StyleBoxFlat:
    var style = StyleBoxFlat.new()
    style.bg_color = color
    style.set_corner_radius_all(4)
    style.content_margin_top = height * 0.5
    style.content_margin_bottom = height * 0.5
    return style

func _level_knob(fill: Color) -> ImageTexture:
    var image = Image.create_empty(20,20,false,Image.FORMAT_RGBA8)
    image.fill(Color(0,0,0,0))
    for y in range(20):
        for x in range(20):
            var distance: float = Vector2(float(x)-9.5,float(y)-9.5).length()
            if distance < 9.5:
                var pixel: Color = Color("715326") if distance > 7.5 else fill
                pixel.a = clampf(9.5-distance,0.0,1.0)
                image.set_pixel(x,y,pixel)
    return ImageTexture.create_from_image(image)

func _side_slider_style(control: HSlider) -> void:
    control.custom_minimum_size.y = 22
    control.add_theme_stylebox_override("slider",_level_track(Color("cfc4b1"),5))
    control.add_theme_stylebox_override("grabber_area",_level_track(Color("ad8b4e"),5))
    control.add_theme_stylebox_override("grabber_area_highlight",_level_track(Color("cfab65"),5))
    control.add_theme_icon_override("grabber",_level_knob(Color("e9ce8d")))
    control.add_theme_icon_override("grabber_highlight",_level_knob(Color("fff0c7")))

func _build_level_slider(parent: VBoxContainer) -> void:
    var panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel",AureateTheme.panel_skin())
    parent.add_child(panel)
    var section = VBoxContainer.new()
    section.add_theme_constant_override("separation",3)
    panel.add_child(section)
    var heading = HBoxContainer.new()
    section.add_child(heading)
    var caption = _label(heading,"OUTPUT LEVEL  /  ALIGNMENT",12,Color("806331"))
    caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    caption.autowrap_mode = TextServer.AUTOWRAP_OFF
    var angle_label = _label(heading,"%.1f°" % (180.0-output_roll),16,Color("6e4b1a"))
    angle_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    angle_label.custom_minimum_size.x = 76
    angle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    angle_label.name = "OutputLevelReadout"
    var roll_control = HSlider.new()
    roll_control.name = "OutputLevelSlider"
    roll_control.min_value = 165.0
    roll_control.max_value = 195.0
    roll_control.step = 0.1
    roll_control.value = 180.0-output_roll
    roll_control.custom_minimum_size.y = 24
    roll_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    roll_control.tooltip_text = "Chart alignment: 180° is neutral; 185° is the corrected default. Applies to preview and OBS."
    roll_control.add_theme_stylebox_override("slider",_level_track(Color("595044"),6))
    roll_control.add_theme_stylebox_override("grabber_area",_level_track(Color("b49550"),6))
    roll_control.add_theme_stylebox_override("grabber_area_highlight",_level_track(Color("e0bd70"),6))
    roll_control.add_theme_icon_override("grabber",_level_knob(Color("e9ce8d")))
    roll_control.add_theme_icon_override("grabber_highlight",_level_knob(Color("fff0c7")))
    section.add_child(roll_control)
    var ticks = HBoxContainer.new()
    section.add_child(ticks)
    for tick in ["165°","180°","195°"]:
        var tick_label = _label(ticks,tick,11,Color("806331"))
        tick_label.autowrap_mode = TextServer.AUTOWRAP_OFF
        tick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if tick == "165°" else (HORIZONTAL_ALIGNMENT_RIGHT if tick == "195°" else HORIZONTAL_ALIGNMENT_CENTER)
    roll_control.value_changed.connect(func(value: float):
        output_roll = 180.0-value
        angle_label.text = "%.1f°" % value
        _frame()
        _schedule_save())

func _build_light_side_slider(parent: VBoxContainer) -> void:
    var panel = PanelContainer.new()
    panel.add_theme_stylebox_override("panel",AureateTheme.panel_skin())
    parent.add_child(panel)
    var section = VBoxContainer.new()
    section.add_theme_constant_override("separation",3)
    panel.add_child(section)
    var heading = HBoxContainer.new()
    section.add_child(heading)
    var caption = _label(heading,"KEY LIGHT  /  DIRECTION",12,Color("806331"))
    caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    caption.autowrap_mode = TextServer.AUTOWRAP_OFF
    light_side_label = _label(heading,"",14,Color("6e4b1a"))
    light_side_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    light_side_label.custom_minimum_size.x = 82
    light_side_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    light_side_label.name = "LightDirectionReadout"
    var reset = Button.new()
    reset.name = "ResetLightDirection"
    reset.text = "Preset"
    reset.tooltip_text = "Restore this lighting preset's original light position"
    reset.add_theme_font_size_override("font_size",12)
    AureateTheme.button_style(reset,true,true)
    heading.add_child(reset)
    reset.pressed.connect(_reset_light_side)
    light_side_slider = HSlider.new()
    light_side_slider.name = "LightDirectionSlider"
    light_side_slider.min_value = -LIGHT_SIDE_LIMIT
    light_side_slider.max_value = LIGHT_SIDE_LIMIT
    light_side_slider.step = 1.0
    light_side_slider.custom_minimum_size.y = 24
    light_side_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    light_side_slider.tooltip_text = "Move the key light (or dramatic spotlight) across the character. Fill and rim stay fixed. Preview and OBS share this light."
    light_side_slider.add_theme_stylebox_override("slider",_level_track(Color("595044"),6))
    light_side_slider.add_theme_stylebox_override("grabber_area",_level_track(Color("b49550"),6))
    light_side_slider.add_theme_stylebox_override("grabber_area_highlight",_level_track(Color("e0bd70"),6))
    light_side_slider.add_theme_icon_override("grabber",_level_knob(Color("e9ce8d")))
    light_side_slider.add_theme_icon_override("grabber_highlight",_level_knob(Color("fff0c7")))
    section.add_child(light_side_slider)
    var ticks = HBoxContainer.new()
    section.add_child(ticks)
    for tick in ["LEFT","CENTER","RIGHT"]:
        var tick_label = _label(ticks,tick,11,Color("806331"))
        tick_label.autowrap_mode = TextServer.AUTOWRAP_OFF
        tick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if tick == "LEFT" else (HORIZONTAL_ALIGNMENT_RIGHT if tick == "RIGHT" else HORIZONTAL_ALIGNMENT_CENTER)
    _sync_light_side_ui()
    light_side_slider.value_changed.connect(_set_light_side)

func _build_ui() -> void:
    theme = AureateTheme.make()
    var bg = TextureRect.new()
    bg.texture = AureateTheme.art("canvas")
    bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bg.stretch_mode = TextureRect.STRETCH_SCALE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)
    var shell := Panel.new()
    shell.add_theme_stylebox_override("panel",AureateTheme.outer_skin())
    shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(shell)
    shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var margin = MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for k in ["margin_left","margin_right","margin_top","margin_bottom"]:
        margin.add_theme_constant_override(k,16)
    add_child(margin)
    var v = VBoxContainer.new()
    v.add_theme_constant_override("separation",6)
    margin.add_child(v)
    var header_frame := PanelContainer.new()
    header_frame.add_theme_stylebox_override("panel",AureateTheme.panel_skin())
    v.add_child(header_frame)
    var header := HBoxContainer.new()
    header_frame.add_child(header)
    var brand := VBoxContainer.new()
    brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(brand)
    _label(brand,"Avatar Engine  |  Studio",17,Color("392d20"))
    var centerpiece := VBoxContainer.new()
    centerpiece.custom_minimum_size.x = 270
    centerpiece.add_theme_constant_override("separation",0)
    header.add_child(centerpiece)
    var crest := Control.new()
    crest.name = "AureateCrest"
    crest.custom_minimum_size = Vector2(170,76)
    crest.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    centerpiece.add_child(crest)
    var laurel := TextureRect.new()
    laurel.texture = AureateTheme.art("white_laurel")
    laurel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    laurel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    laurel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crest.add_child(laurel)
    laurel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var monogram := Label.new()
    monogram.text = "AE"
    monogram.add_theme_font_size_override("font_size",40)
    monogram.add_theme_color_override("font_color",Color("a57a2c"))
    monogram.add_theme_color_override("font_shadow_color",Color("6c4f22"))
    monogram.add_theme_constant_override("shadow_offset_x",1)
    monogram.add_theme_constant_override("shadow_offset_y",2)
    monogram.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    monogram.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    monogram.mouse_filter = Control.MOUSE_FILTER_IGNORE
    crest.add_child(monogram)
    monogram.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var title_label := _label(centerpiece,"—  Avatar Engine  —",28,Color("8a6429"))
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var edition := VBoxContainer.new()
    edition.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(edition)
    var studio_label := _label(edition,"AUREATE / STUDIO",13,Color("806331"))
    studio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var version_label := _label(edition,"STUDIO · STARTER 1",12,Color("6e6251"))
    version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    status_line = _label(v,status_model,13,Color("6b5d49"))
    _section_rule(v)
    var row = HBoxContainer.new()
    row.size_flags_vertical = Control.SIZE_EXPAND_FILL
    row.add_theme_constant_override("separation",12)
    v.add_child(row)
    var left_column := _panel(row,274)
    var left := _gui_card(left_column)
    var character_anchor := _label(left,"Character",18,Color("503820"))
    _build_character_slots(left)
    left = _gui_card(left_column)
    var lighting_anchor := _label(left,"Lighting",18,Color("503820"))
    _section_rule(left)
    var light_grid := GridContainer.new()
    light_grid.columns = 2
    light_grid.add_theme_constant_override("h_separation",4)
    light_grid.add_theme_constant_override("v_separation",4)
    left.add_child(light_grid)
    for key in LIGHTS:
        var b = _button(light_grid,key,_choose_light.bind(key))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.toggle_mode = true
        if key == "Cinema Studio":
            b.tooltip_text = "Neutral cinematic key, soft fill and restrained rim light with filmic tone mapping. Same renderer and resolution."
        light_buttons[key] = b
    spot_button = _button(left,"Dramatic spotlight",_toggle_spot)
    spot_button.toggle_mode = true
    var tuning = HBoxContainer.new()
    left.add_child(tuning)
    var tune_button = Button.new()
    tune_button.text = "Light fine tuning"
    tune_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    AureateTheme.button_style(tune_button,false,true)
    tuning.add_child(tune_button)
    var tune_panel = VBoxContainer.new()
    tune_panel.hide()
    left.add_child(tune_panel)
    tune_button.pressed.connect(func(): tune_panel.visible = not tune_panel.visible)
    var brightness_label = _label(left,"Light strength · %d%%" % roundi(light_gain*100))
    var brightness = HSlider.new()
    _side_slider_style(brightness)
    brightness.min_value = 0.05
    brightness.max_value = 2.0
    brightness.step = 0.05
    brightness.value = light_gain
    left.add_child(brightness)
    brightness.value_changed.connect(func(value: float):
        light_gain = value
        brightness_label.text = "Light strength · %d%%" % roundi(value*100)
        _apply_lighting()
        _schedule_save())
    var color_label = _label(tune_panel,"Color strength · %d%%" % roundi(color_gain*100))
    var color_slider = HSlider.new()
    _side_slider_style(color_slider)
    color_slider.min_value = 0.0
    color_slider.max_value = 1.25
    color_slider.step = 0.05
    color_slider.value = color_gain
    tune_panel.add_child(color_slider)
    color_slider.value_changed.connect(func(value: float):
        color_gain = value
        color_label.text = "Color strength · %d%%" % roundi(value*100)
        _apply_lighting()
        _schedule_save())
    _button(tune_panel,"Reset light tuning",func():
        brightness.value = 1.0
        color_slider.value = 1.0)
    var effects_anchor: Control = _build_occultus_collection(left_column)
    var stage = PanelContainer.new()
    stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    stage.custom_minimum_size.x = 450
    stage.add_theme_stylebox_override("panel",AureateTheme.stage_skin())
    row.add_child(stage)
    var stage_v = VBoxContainer.new()
    stage.add_child(stage_v)
    _label(stage_v,"Character Preview",18,Color("503820"))
    var stage_area = Control.new()
    stage_area.name = "CharacterPreviewArea"
    stage_area.custom_minimum_size.y = 220
    stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
    stage_v.add_child(stage_area)
    preview_bg = ColorRect.new()
    preview_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    preview_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    stage_area.add_child(preview_bg)
    preview = _view_texture(stage_area)
    preview.mouse_filter = Control.MOUSE_FILTER_STOP
    preview.gui_input.connect(_preview_input)
    var frame_controls = HBoxContainer.new()
    stage_v.add_child(frame_controls)
    metrics = _label(frame_controls,"30 FPS target",12,Color("806331"))
    metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _build_light_side_slider(tune_panel)
    var right_column := _panel(row,274)
    var right := _gui_card(right_column)
    var tracking_anchor := _label(right,"Tracking",18,Color("503820"))
    _label(right,"VTube Studio",14,Color("3d3021"))
    _section_rule(right)
    _label(right,"VTube Studio IP address",13)
    var api_host = LineEdit.new()
    api_host.text = tracking.host
    api_host.placeholder_text = "127.0.0.1"
    right.add_child(api_host)
    api_host.text_changed.connect(func(value: String):
        tracking.host = value
        _schedule_save())
    _label(right,"VTube Studio API port",13)
    var api_port = SpinBox.new()
    api_port.min_value = 1
    api_port.max_value = 65535
    api_port.value = tracking.port
    right.add_child(api_port)
    api_port.value_changed.connect(func(value: float):
        tracking.port = int(value)
        _schedule_save())
    var connect_row := HBoxContainer.new()
    right.add_child(connect_row)
    _button(connect_row,"Connect",tracking.connect_vts,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _button(connect_row,"Disconnect",tracking.disconnect_vts).size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tracking_line = _label(right,"Disconnected",13,Color("6b5d49"))
    _section_rule(right)
    _button(right,"Recalibrate Tracking",tracking.recenter)
    var amount_label = _label(right,"Vowel strength · %.1f%%" % (tracking.vowel_amount*100))
    var slider = HSlider.new()
    _side_slider_style(slider)
    slider.min_value = 0
    slider.max_value = 1
    slider.step = 0.005
    slider.value = tracking.vowel_amount
    slider.value_changed.connect(func(value: float):
        tracking.vowel_amount = value
        amount_label.text = "Vowel strength · %.1f%%" % (value*100)
        _schedule_save())
    right.add_child(slider)
    var mouth_label = _label(right,"Mouth sensitivity · %d%%" % roundi(tracking.mouth_gain*100),13)
    var mouth_slider = HSlider.new()
    _side_slider_style(mouth_slider)
    mouth_slider.min_value = 0.5
    mouth_slider.max_value = 2.0
    mouth_slider.step = 0.01
    mouth_slider.value = tracking.mouth_gain
    right.add_child(mouth_slider)
    mouth_slider.value_changed.connect(func(value: float):
        tracking.mouth_gain = value
        mouth_label.text = "Mouth sensitivity · %d%%" % roundi(value*100)
        _schedule_save())
    right = _gui_card(right_column)
    _label(right,"Advanced",18,Color("503820"))
    _section_rule(right)
    finish_button = _button(right,"Surface: cinematic HD" if cinematic_finish else "Surface: classic",_toggle_finish,true)
    finish_button.custom_minimum_size.y = 34
    finish_button.tooltip_text = "Compare cinematic material detail with the original 1.19 look. No rig or lighting changes."
    finish_status = _label(right,"HD surfaces: waiting for model",12)
    finish_status.name = "SurfaceStatus"
    _build_render_diagnostics(right)
    right = _gui_card(right_column)
    var display_anchor := _label(right,"Display",18,Color("503820"))
    _section_rule(right)
    _label(right,"Render quality",14)
    var quality = OptionButton.new()
    for s in [512,768,1024]:
        quality.add_item(str(s)+" × "+str(s)+" / 30",s)
        if s == resolution:
            quality.select(quality.item_count-1)
    quality.item_selected.connect(func(i: int):
        resolution = quality.get_item_id(i)
        vp.size = Vector2i(resolution,resolution)
        dirty = true
        if output != null:
            output.size = vp.size
        _schedule_save())
    right.add_child(quality)
    _button(right,"Reset framing",func():
        pan=Vector2.ZERO
        zoom=_slot_default_zoom(active_character) if high_fidelity_preview else 1.0
        _frame()
        _schedule_save())
    _build_level_slider(right)
    right = _gui_card(right_column)
    var obs_anchor := _label(right,"OBS Output",18,Color("503820"))
    _section_rule(right)
    capture_button = _button(right,"Open output window",_toggle_output,true)
    # No keyboard/controller activation, focus, or automatic reopen.
    capture_button.pressed.disconnect(_toggle_output)
    capture_button.focus_mode = Control.FOCUS_NONE
    capture_button.shortcut = null
    capture_button.gui_input.connect(_capture_pointer)
    capture_button.mouse_exited.connect(func(): capture_click_armed = false)
    _button(right,"Copy transparent OBS URL",func():
        if obs_feed.running:
            DisplayServer.clipboard_set(obs_feed.URL)
            capture_line.text = "Copied · OBS Browser source · no chroma key"
        else:
            capture_line.text = "OBS feed unavailable · close other instances and relaunch")
    capture_line = _label(right,"OBS Browser source · transparent\nhttp://127.0.0.1:8765/",13)
    var test_args = OS.get_cmdline_user_args()
    var feed_error = OK if test_args.has("--self-test") or test_args.has("--obs-test") or test_args.has("--material-test") or test_args.has("--graphics-test") or test_args.has("--slot-test") or test_args.has("--empty-test") else obs_feed.start()
    if feed_error != OK:
        capture_line.text = "OBS port 8765 unavailable. Close other Avatar Engine instances."
    # Navigation only: these jump to existing controls, never fake engine capabilities.
    var toolbar := HBoxContainer.new()
    toolbar.name = "AureateToolbar"
    toolbar.add_theme_constant_override("separation",6)
    var toolbar_frame := PanelContainer.new()
    toolbar_frame.add_theme_stylebox_override("panel",AureateTheme.panel_skin())
    v.add_child(toolbar_frame)
    toolbar_frame.add_child(toolbar)
    var left_scroll := left_column.get_parent() as ScrollContainer
    var right_scroll := right_column.get_parent() as ScrollContainer
    for entry in [
        ["Characters",left_scroll,character_anchor],
        ["Tracking",right_scroll,tracking_anchor],
        ["Lighting",left_scroll,lighting_anchor],
        ["Effects",left_scroll,effects_anchor],
        ["Display",right_scroll,display_anchor],
        ["OBS",right_scroll,obs_anchor]
    ]:
        var target_scroll: ScrollContainer = entry[1]
        var target: Control = entry[2]
        var nav := _button(toolbar,entry[0],func(): target_scroll.ensure_control_visible(target))
        nav.custom_minimum_size.y = 56
        nav.add_theme_font_size_override("font_size",16)
        nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var calibration := _button(toolbar,"Recalibrate Tracking",tracking.recenter,true)
    calibration.custom_minimum_size.y = 56
    calibration.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _label(v,"PRIVATE LOCAL APPLICATION  ·  30 FPS TARGET  ·  DRAG TO PAN / SCROLL TO ZOOM",12,Color("96733c"))
    # Application-only footer: outside the shared character/OBS viewport.
    var scripture_footer := VBoxContainer.new()
    scripture_footer.name = "ScriptureFooter"
    scripture_footer.add_theme_constant_override("separation",2)
    v.add_child(scripture_footer)
    var scripture_reference := _label(scripture_footer,"John 3:16 ESV",12,Color("806331"))
    scripture_reference.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    scripture_reference.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var scripture_verse := _label(scripture_footer,"“For God so loved the world, that he gave his only Son, that whoever believes in him should not perish but have eternal life.”",14,Color("53452e"))
    scripture_verse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    scripture_verse.mouse_filter = Control.MOUSE_FILTER_IGNORE

# Persistent full-width effect dock, outside both independently scrolling panels.

func _slot_path(id: String) -> String:
    var primary: String = OS.get_environment("OCNO_MODEL")
    return primary if id == "ocno" else primary.get_base_dir().path_join("characters/chibi.glb")

func _slot_default_zoom(id: String) -> float:
    return 0.30 if id == "chibi" else 0.28

func _build_character_slots(left: VBoxContainer) -> void:
    _label(left,"Custom character library",15,Color("3d3021"))
    _label(left,"Register a rigged GLB using README.txt. No built-in character.",12)
    _sync_character_slots()

func _sync_character_slots() -> void:
    for id in character_buttons:
        var b: Button = character_buttons[id]
        b.set_pressed_no_signal(id == active_character)
        b.disabled = switching_character or not model_ok or id == "reserved" or not OS.get_environment("OCNO_LIBRARY_MODEL").is_empty() or (id == "chibi" and not FileAccess.file_exists(_slot_path("chibi")))

func _clear_character() -> void:
    model_ok = false
    occultus_effects.unbind()
    morphs.clear()
    bones.clear()
    meshes.clear()
    breath_binding.clear()
    shoulder_bindings.clear()
    chibi_face.clear()
    chibi_skeleton = null
    chibi_head = -1
    chibi_torso = -1
    skeletal_idle_motion = false
    if is_instance_valid(model):
        world.remove_child(model)
        model.free()
    model = null
    body_rotation = Vector3.ZERO
    body_velocity = Vector3.ZERO
    chibi_body = Vector3.ZERO
    secondary_position = Vector2.ZERO
    secondary_velocity = Vector2.ZERO
    collar_position_neg = Vector3.ZERO
    collar_position_pos = Vector3.ZERO
    collar_velocity_neg = Vector3.ZERO
    collar_velocity_pos = Vector3.ZERO
    breath_applied = 0.0
    breath_mix = 0.0

func _load_chibi(path: String) -> void:
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    var err: Error = doc.append_from_buffer(FileAccess.get_file_as_bytes(path),"",state)
    if err != OK:
        _model_error("Chibi import failed: " + str(err))
        return
    var loaded: Node = doc.generate_scene(state)
    if not loaded is Node3D:
        if loaded != null:
            loaded.free()
        _model_error("Chibi scene unavailable")
        return
    model = loaded as Node3D
    world.add_child(model)
    var skeletons: Array[Node] = model.find_children("*","Skeleton3D",true,false)
    if model is Skeleton3D:
        skeletons.push_front(model)
    for child in skeletons:
        var sk := child as Skeleton3D
        var head_idx: int = sk.find_bone("ChibiHead")
        var torso_idx: int = sk.find_bone("ChibiTorso")
        if head_idx >= 0 and torso_idx >= 0:
            chibi_skeleton = sk
            chibi_head = head_idx
            chibi_torso = torso_idx
            break
    if chibi_skeleton == null:
        _model_error("Independent chibi rig not found")
        return
    chibi_head_rest = chibi_skeleton.get_bone_pose_rotation(chibi_head)
    chibi_torso_rest = chibi_skeleton.get_bone_pose_rotation(chibi_torso)
    chibi_torso_position = chibi_skeleton.get_bone_pose_position(chibi_torso)
    var expressions_ok: bool = chibi_face.bind(model)
    model_ok = true
    status_model = "Chibi OcNo · independent head/body + illustrated expressions" if expressions_ok else "Chibi OcNo · expression material unavailable"
    status_line.text = status_model
    finish_button.text = "Surface: original Meshy PBR"
    finish_button.disabled = true
    finish_status.text = "Original textures · independent facial artwork"
    for key in diagnostic_checks:
        diagnostic_checks[key].disabled = key not in ["shadows","breath"]
    occultus_effects.bind(vp,model,chibi_skeleton,chibi_head,"chibi")
    _apply_chibi_motion(0.033)
    dirty = true

func _apply_chibi_motion(dt: float) -> void:
    if not is_instance_valid(chibi_skeleton):
        return
    var h: Vector3 = tracking.head
    h = Vector3(clampf(h.x,-0.42,0.42),clampf(h.y,-0.58,0.58),clampf(h.z,-0.35,0.35))
    var target: Vector3 = h * Vector3(0.30,0.34,0.35)
    chibi_body = chibi_body.lerp(target,1.0-exp(-maxf(dt,0.0)/0.10))
    var b: float = _breath_cycle(elapsed)*0.002 if breathing_enabled else 0.0
    var q: Quaternion = Basis.from_euler(chibi_body+Vector3(b,0,0)).get_rotation_quaternion()
    chibi_skeleton.set_bone_pose_rotation(chibi_torso,chibi_torso_rest*q)
    chibi_skeleton.set_bone_pose_position(chibi_torso,chibi_torso_position+tracking.position*Vector3(0.045,0.025,0.025))
    chibi_skeleton.set_bone_pose_rotation(chibi_head,q.inverse()*chibi_head_rest*Basis.from_euler(h).get_rotation_quaternion())

func _switch_character(id: String) -> void:
    if switching_character or id == active_character or id not in ["ocno","chibi"] or not model_ok or not OS.get_environment("OCNO_LIBRARY_MODEL").is_empty():
        _sync_character_slots()
        return
    if not FileAccess.file_exists(_slot_path(id)):
        status_line.text = "Character file missing · current character retained"
        _sync_character_slots()
        return
    switching_character = true
    _sync_character_slots()
    var previous: String = active_character
    var previous_breathing: bool = breathing_enabled
    slot_frames[previous] = {"zoom":zoom,"pan":pan}
    if previous == "ocno":
        ocno_diagnostics = {"face":facial_deformation_enabled,"collar":collar_enabled,"shoulders":shoulders_enabled}
    obs_feed.set_hold(true)
    vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
    status_line.text = "Switching character…"
    await get_tree().process_frame
    await get_tree().process_frame
    _clear_character()
    # Free old scene and references before importing the next dense GLB.
    await get_tree().process_frame
    active_character = id
    _activate_slot(id)
    if not model_ok:
        _clear_character()
        await get_tree().process_frame
        active_character = previous
        _activate_slot(previous)
        if model_ok:
            status_line.text = "Switch failed · previous character restored"
    breathing_enabled = previous_breathing
    if diagnostic_checks.has("breath"):
        diagnostic_checks["breath"].set_pressed_no_signal(breathing_enabled)
    if active_character == "ocno":
        for key in ocno_diagnostics:
            _set_diagnostic_effect(key,bool(ocno_diagnostics[key]))
            diagnostic_checks[key].set_pressed_no_signal(bool(ocno_diagnostics[key]))
    var framing: Dictionary = slot_frames.get(active_character,{"zoom":_slot_default_zoom(active_character),"pan":Vector2.ZERO})
    zoom = float(framing["zoom"])
    pan = framing["pan"]
    _frame()
    _apply_lighting()
    vp.render_target_update_mode = SubViewport.UPDATE_ONCE
    await get_tree().process_frame
    await get_tree().process_frame
    obs_feed.set_hold(false)
    switching_character = false
    dirty = true
    _sync_character_slots()

func _activate_slot(id: String) -> void:
    if id == "chibi":
        _load_chibi(_slot_path(id))
    else:
        for key in diagnostic_checks:
            diagnostic_checks[key].disabled = false
        _load_character(_slot_path(id))

func _build_occultus_collection(parent: VBoxContainer) -> Control:
    var dock := PanelContainer.new()
    dock.name = "OccultusEffectsDock"
    dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    dock.size_flags_vertical = Control.SIZE_FILL
    var dock_style := _raised_panel(Color("f9f4e8"),Color("bda579"),12)
    dock_style.content_margin_top = 9
    dock_style.content_margin_bottom = 9
    dock.add_theme_stylebox_override("panel",dock_style)
    parent.add_child(dock)
    var section := VBoxContainer.new()
    section.add_theme_constant_override("separation",4)
    dock.add_child(section)
    _label(section,"Fun Effects",18,Color("503820"))
    _section_rule(section)
    var buttons_row := GridContainer.new()
    buttons_row.columns = 2
    buttons_row.name = "EffectsButtons"
    buttons_row.add_theme_constant_override("h_separation",4)
    buttons_row.add_theme_constant_override("v_separation",4)
    section.add_child(buttons_row)
    var controls: Dictionary = {}
    var names: Dictionary = {"aviators":"Golden aviators","party_hat":"Party hat","confetti":"Confetti burst","reality":"Reality distortion","void":"Marble void","aura":"White aura energy","smoke":"Smoke: disappear"}
    var short_names: Dictionary = {"aviators":"Aviators","party_hat":"Party hat","confetti":"Confetti","reality":"Distortion","void":"Marble void","aura":"White aura","smoke":"Smoke"}
    for key in ["aviators","party_hat","confetti","reality","void","aura","smoke"]:
        var button: Button = _button(buttons_row,short_names[key],_trigger_occultus.bind(key))
        button.custom_minimum_size.y = 30
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size",12)
        AureateTheme.button_style(button,false,true)
        button.tooltip_text = names[key]
        button.toggle_mode = key in ["aviators","party_hat","void","aura","smoke"]
        controls[key] = button
    occultus_effects.set_buttons(controls)
    return dock

# Live isolation controls. They never alter tracking inputs or model resources.

func _trigger_occultus(key: String) -> void:
    if occultus_effects.trigger(key):
        dirty = true

func _set_diagnostic_effect(key: String, enabled: bool) -> void:
    match key:
        "breath":
            breathing_enabled = enabled
            if not enabled:
                breath_mix = 0.0
                breath_applied = 0.0
                if not breath_binding.is_empty():
                    var mesh: MeshInstance3D = breath_binding["mesh"]
                    mesh.set_blend_shape_value(int(breath_binding["index"]),0.0)
        "shoulders":
            shoulders_enabled = enabled
            if not enabled:
                secondary_position = Vector2.ZERO
                secondary_velocity = Vector2.ZERO
                for entry in bones:
                    if str(entry["key"]).ends_with("clavicle052"):
                        var sk: Skeleton3D = entry["skeleton"]
                        sk.set_bone_pose_rotation(int(entry["index"]),entry["rotation"])
                _apply_secondary()
        "collar":
            collar_enabled = enabled
            if not enabled:
                collar_position_neg = Vector3.ZERO
                collar_position_pos = Vector3.ZERO
                collar_velocity_neg = Vector3.ZERO
                collar_velocity_pos = Vector3.ZERO
                _apply_secondary()
        "face":
            facial_deformation_enabled = enabled
            if not enabled:
                for entry in morphs:
                    entry["mesh"].set_blend_shape_value(int(entry["index"]),0.0)
        "shadows":
            dynamic_shadows_enabled = enabled
            for i in range(lamps.size()):
                lamps[i].shadow_enabled = enabled and i == 0
            if spot != null:
                spot.shadow_enabled = enabled
    dirty = true

func _diagnostic_check(parent: VBoxContainer, key: String, caption: String) -> void:
    var c := CheckButton.new()
    c.text = caption
    c.button_pressed = true
    for color_key in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
        c.add_theme_color_override(color_key,Color("292016"))
    c.toggled.connect(func(enabled: bool): _set_diagnostic_effect(key,enabled))
    diagnostic_checks[key] = c
    parent.add_child(c)

func _build_render_diagnostics(parent: VBoxContainer) -> void:
    var panel := VBoxContainer.new()
    var reveal := _button(parent,"Rendering diagnostics",func(): panel.visible = not panel.visible)
    reveal.custom_minimum_size.y = 34
    reveal.tooltip_text = "Temporarily isolate effects to investigate flickering."
    parent.add_child(panel)
    panel.hide()
    _label(panel,"Live effect isolation · resets on restart",12)
    _diagnostic_check(panel,"breath","Breathing")
    _diagnostic_check(panel,"shoulders","Shoulder motion")
    _diagnostic_check(panel,"collar","Collar motion")
    _diagnostic_check(panel,"face","Facial deformation")
    _diagnostic_check(panel,"shadows","Dynamic shadows")
    var reset := _button(panel,"Restore all effects",func():
        for key in diagnostic_checks:
            if diagnostic_checks[key].disabled:
                continue
            diagnostic_checks[key].set_pressed_no_signal(true)
            _set_diagnostic_effect(str(key),true))
    reset.custom_minimum_size.y = 34

func _view_texture(parent: Node) -> TextureRect:
    var tex = TextureRect.new()
    tex.texture = vp.get_texture()
    tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    parent.add_child(tex)
    return tex

func _preview_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            zoom = clampf(zoom*1.08,0.25 if high_fidelity_preview else 0.5,2.5)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            zoom = clampf(zoom/1.08,0.25 if high_fidelity_preview else 0.5,2.5)
        else:
            return
        _frame()
        _schedule_save()
    elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
        pan += Vector2(-event.relative.x,event.relative.y).rotated(-deg_to_rad(output_roll))*0.0015/zoom
        pan=pan.clamp(Vector2(-0.5,-1.0 if high_fidelity_preview else -0.5),Vector2(0.5,1.0 if high_fidelity_preview else 0.5))
        _frame()
        _schedule_save()

func _capture_pointer(event: InputEvent) -> void:
    if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
        return
    var inside = Rect2(Vector2.ZERO,capture_button.size).has_point(event.position)
    if event.pressed:
        capture_click_armed = inside and not event.double_click
    else:
        var deliberate = capture_click_armed and inside
        capture_click_armed = false
        if deliberate and Time.get_ticks_msec()-last_capture_click >= 450:
            last_capture_click = Time.get_ticks_msec()
            _toggle_output()
    capture_button.accept_event()

func _toggle_output() -> void:
    if output != null:
        _close_output()
        return
    if not model_ok:
        capture_line.text = "Character must load successfully first."
        return
    output = Window.new()
    output.name = "OcNoCapture"
    output.title = "Avatar Engine — Character Output"
    output.size = Vector2i(resolution,resolution)
    output.visible = false
    output.transparent_bg = true
    output.borderless = false
    output.unfocusable = true
    add_child(output)
    output.close_requested.connect(_close_output)
    output_bg = ColorRect.new()
    output_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    output.add_child(output_bg)
    _view_texture(output)
    _output_background()
    # Only this explicit user-click path may show the capture window.
    output.show()
    dirty = true
    capture_button.text = "Close output window"
    capture_line.text = "Optional output window · OBS Browser source preferred"

func _output_background() -> void:
    if output == null:
        return
    output.transparent_bg = not capture_green
    output.transparent = not capture_green
    output_bg.color = Color("00ff00") if capture_green else Color(0,0,0,0)

func _close_output() -> void:
    if output != null:
        output.hide()
        output.queue_free()
    output=null
    output_bg=null
    capture_button.text="Open output window"
    capture_line.text="Output closed · no second 3D renderer"

func _process(dt: float) -> void:
    elapsed += dt
    tracking.tick(dt)
    if tracking_line != null:
        tracking_line.text = tracking.status
    if switching_character:
        return
    if active_character == "chibi" and model_ok:
        _apply_chibi_motion(dt)
        var fresh_face: bool = tracking.stage == "live" and tracking.face_found and Time.get_ticks_msec()-tracking.last_frame < 250 and not tracking.neutral.is_empty()
        if chibi_face.tick(tracking.pose,fresh_face,dt):
            dirty = true
    var animated = tracking.stage == "live" or tracking.head.length() > 0.0005 or tracking.position.length() > 0.0005 or body_rotation.length() > 0.0005 or body_velocity.length() > 0.001
    for weight in tracking.pose.values():
        if absf(float(weight)) > 0.0005:
            animated = true
            break
    # Read the previously rendered frame, only if a consumer is waiting.
    obs_feed.tick(vp, model_ok, animated or was_animated or occultus_effects.active())
    var previously_frozen: bool = occultus_effects.frozen()
    var effect_frame: bool = occultus_effects.step(dt)
    var frozen: bool = occultus_effects.frozen()
    if model_ok and active_character == "ocno" and not frozen and (animated or was_animated or dirty or previously_frozen):
        # Keep jaw sensitivity and the tracking subsystem unchanged. Reduce competing lip shapes during smiles.
        for entry in morphs:
            var morph_key: String = entry["key"]
            var morph_weight: float = float(tracking.pose.get(morph_key,0))
            if morph_key.begins_with("mouthsmile"):
                morph_weight = clampf(morph_weight * 1.30, 0.0, 1.0)
            if morph_key.begins_with("mouthstretch") or morph_key.begins_with("mouthupperup") or morph_key.begins_with("mouthlowerdown"):
                var side: String = "left" if morph_key.ends_with("left") else "right"
                var smile_weight: float = clampf(float(tracking.pose.get("mouthsmile"+side,0)),0.0,1.0)
                var jaw_weight: float = clampf(float(tracking.pose.get("jawopen",0)),0.0,1.0)
                if morph_key.begins_with("mouthstretch"):
                    morph_weight *= 1.0-0.35*smile_weight
                else:
                    morph_weight *= 1.0-0.30*smile_weight*(1.0-jaw_weight)
            entry["mesh"].set_blend_shape_value(entry["index"],morph_weight if facial_deformation_enabled else 0.0)
        var h: Vector3 = tracking.head
        var body_target = Vector3(clampf(h.x*0.45,-0.140,0.140),clampf(h.y*0.48,-0.245,0.245),clampf(h.z*0.45,-0.140,0.140))
        if skeletal_idle_motion:
            # Damped pose-space inertia; no additional physics world or collision bodies.
            for axis in range(3):
                var response: Vector2 = _spring_scalar(body_rotation[axis],body_velocity[axis],body_target[axis],9.0,dt)
                var bound: float = 0.245 if axis == 1 else 0.140
                body_rotation[axis] = clampf(response.x,-bound,bound)
                body_velocity[axis] = response.y if absf(response.x) <= bound else 0.0
            if body_target.length() < 0.0001 and body_rotation.length() < 0.0005 and body_velocity.length() < 0.001:
                body_rotation = Vector3.ZERO
                body_velocity = Vector3.ZERO
        else:
            body_rotation = body_rotation.lerp(body_target,1.0-exp(-dt/0.22))
        for entry in bones:
            var sk: Skeleton3D = entry["skeleton"]
            var i: int = entry["index"]
            var rest: Quaternion = entry["rotation"]
            var key: String = entry["key"]
            var torso_q = Basis.from_euler(body_rotation).get_rotation_quaternion()
            if key == "head" and not skeletal_idle_motion:
                sk.set_bone_pose_rotation(i,torso_q.inverse()*rest*Basis.from_euler(h).get_rotation_quaternion())
            elif key == "ocnotorso050" and not skeletal_idle_motion:
                sk.set_bone_pose_rotation(i,rest*torso_q)
                var pos: Vector3 = entry["position"]
                var offset: Vector3 = tracking.position*Vector3(0.045,0.025,0.025)
                sk.set_bone_pose_position(i,pos+offset)
            elif key.ends_with("clavicle052"):
                var s = clampf(h.z*0.065+h.y*0.018,-0.01745,0.01745)
                sk.set_bone_pose_rotation(i,rest*Quaternion(Vector3.FORWARD,s if shoulders_enabled else 0.0))
    # High-resolution OcNo uses a few existing bone poses, not a new dense blend shape.
    # Untracked idle renders at 15 Hz, tracked animation keeps its existing 30 Hz target.
    var previous_mix: float = breath_mix
    breath_mix = move_toward(breath_mix,1.0 if breathing_enabled else 0.0,dt*1.25)
    var breath_running: bool = model_ok and (skeletal_idle_motion or not breath_binding.is_empty()) and (breath_mix > 0.0 or previous_mix > 0.0)
    idle_motion_dt += dt
    var motion_frame: bool = animated or was_animated or dirty or int(elapsed*15.0) != int((elapsed-dt)*15.0) or (previous_mix > 0.0 and breath_mix == 0.0)
    var motion_dt: float = minf(idle_motion_dt,0.15)
    if motion_frame:
        idle_motion_dt = 0.0
    var breath_frame: bool = breath_running and motion_frame
    if breath_frame and not frozen:
        var voiced: float = 0.0
        if tracking.anatomical_face and tracking.stage == "live" and tracking.face_found and Time.get_ticks_msec()-tracking.last_frame < 250 and tracking.raw.has("VoiceSilence") and tracking.raw.has("VoiceVolume"):
            voiced = clampf((float(tracking.raw["VoiceVolume"])-0.015)/0.10,0.0,1.0)*clampf(1.0-float(tracking.raw["VoiceSilence"]),0.0,1.0)
        var depth_target: float = _motion_speech_breath_target(float(tracking.pose.get("jawopen",0.0)),voiced)
        speech_breath_depth = lerpf(speech_breath_depth,depth_target,1.0-exp(-motion_dt/0.6))
        var weight: float = breath_mix*_breath_cycle(elapsed)*speech_breath_depth
        if skeletal_idle_motion:
            breath_applied = clampf(weight,0.0,1.0)
        elif not breath_binding.is_empty():
            var breath_mesh: MeshInstance3D = breath_binding["mesh"]
            breath_mesh.set_blend_shape_value(int(breath_binding["index"]),weight)
            breath_applied = breath_mesh.get_blend_shape_value(int(breath_binding["index"]))
    # Update secondary motion independently of face weights; continue through neutral settling.
    var secondary_frame: bool = model_ok and active_character == "ocno" and motion_frame and (animated or was_animated or dirty or breath_frame or secondary_position.length()>0.0001 or collar_position_neg.length()>0.0001 or collar_position_pos.length()>0.0001 or secondary_velocity.length()>0.0001 or collar_velocity_neg.length()>0.0001 or collar_velocity_pos.length()>0.0001)
    if secondary_frame and not frozen:
        _step_secondary(tracking.head,motion_dt,breath_applied if breathing_enabled else 0.0)
        _apply_secondary()
    if vp != null and (dirty or animated or was_animated or breath_frame or secondary_frame or effect_frame or (model_ok and active_character == "chibi" and motion_frame)):
        vp.render_target_update_mode = SubViewport.UPDATE_ONCE
        dirty = false
    was_animated = animated
    if metrics != null and int(elapsed*2.0) != int((elapsed-dt)*2.0):
        metrics.text = "%d app FPS · %d × %d · %s" % [Engine.get_frames_per_second(),resolution,resolution,"3D active" if animated else ("Idle breathing" if breath_running else "3D standby")]
        if obs_feed.active:
            metrics.text += "\nOBS capture %.0f FPS · readback %.1f ms" % [obs_feed.capture_fps,obs_feed.readback_ms]
    if save_due >= 0 and elapsed >= save_due:
        _save()

func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST:
        if not OS.get_cmdline_user_args().has("--material-test") and not OS.get_cmdline_user_args().has("--graphics-test"):
            _save()
        obs_feed.stop()
        tracking.disconnect_vts()

func _exit_tree() -> void:
    obs_feed.stop()

# BEGIN_LOCAL_BREATH_FORMULA
# Artistic respiratory coordination, not measured respiration. Keep at least
# 72% of quiet breathing depth even during a sustained spoken vowel.
func _motion_speech_breath_target(jaw: float, voice: float) -> float:
    return 1.0-0.28*smoothstep(0.0,1.0,clampf((jaw-0.08)/0.42,0.0,1.0))*clampf(voice,0.0,1.0)
# END_LOCAL_BREATH_FORMULA

# Real graphical capture, not a headless numerical assertion. Review the resulting PNGs.
func _test_graphics_motion() -> void:
    set_process(false)
    if not model_ok or breath_binding.is_empty():
        printerr("Graphics capture: missing character or breathing binding")
        get_tree().quit(1)
        return
    var directory: String = ProjectSettings.globalize_path("user://graphics_2_1A4")
    if DirAccess.make_dir_recursive_absolute(directory) != OK:
        printerr("Cannot create graphics capture directory")
        get_tree().quit(1)
        return
    var mesh: MeshInstance3D = breath_binding["mesh"]
    var index: int = int(breath_binding["index"])
    var weights: Array[float] = [0.0,0.25,0.5,0.75,1.0,0.75,0.5,0.25,0.0]
    for preset in ["Noir","Cinema Studio"]:
        lighting = preset
        spotlight_on = false
        _apply_lighting()
        for variant in ["combined","breath_only","garment_only"]:
            secondary_position = Vector2.ZERO
            secondary_velocity = Vector2.ZERO
            collar_position_neg = Vector3.ZERO
            collar_position_pos = Vector3.ZERO
            collar_velocity_neg = Vector3.ZERO
            collar_velocity_pos = Vector3.ZERO
            _apply_secondary()
            for phase in range(weights.size()):
                var weight: float = weights[phase]
                mesh.set_blend_shape_value(index,0.0 if variant == "garment_only" else weight)
                if variant != "breath_only":
                    for i in range(24):
                        _step_secondary(Vector3.ZERO,0.033,weight)
                    _apply_secondary()
                var img: Image = await _render_test_image()
                var file_name: String = preset.replace(" ","_")+"_"+str(variant)+"_%02d.png" % phase
                if img == null or img.is_empty() or img.save_png(directory.path_join(file_name)) != OK:
                    printerr("Graphics capture failed")
                    get_tree().quit(1)
                    return
    print("OCNO_GRAPHICS_CAPTURE_COMPLETE: ",directory)
    print("54 actual rendered pose images saved. Visual inspection required; no automated artifact-free claim.")
    get_tree().quit(0)

# Native smoke test: run with -- --slot-test using the verified OCNO_MODEL environment.
func _test_character_slots() -> void:
    var shared_viewport: SubViewport = vp
    var shared_tracker = tracking
    var old_model = weakref(model)
    var passed: bool = model_ok and not morphs.is_empty()
    for i in range(2):
        await _switch_character("chibi")
        passed = passed and model_ok and active_character == "chibi" and morphs.is_empty() and is_instance_valid(chibi_skeleton) and old_model.get_ref() == null
        old_model = weakref(model)
        await _switch_character("ocno")
        passed = passed and model_ok and active_character == "ocno" and not morphs.is_empty() and old_model.get_ref() == null and vp == shared_viewport and tracking == shared_tracker and not obs_feed.hold_frame
        old_model = weakref(model)
    print("DUAL_CHARACTER_NATIVE_TEST ", "PASS" if passed else "FAIL")
    get_tree().quit(0 if passed else 1)
