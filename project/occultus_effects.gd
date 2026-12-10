extends RefCounted
# All seven approved effects; independent of core tracking and character data.
const Particles = preload("res://effects/particles.gd")
const TransformShader = preload("res://effects/transform.gdshader")
const KEYS = ["aviators","party_hat","confetti","reality","void","aura","smoke"]
const MarbleShader = preload("res://effects/marble.gdshader")
var marble_bindings: Array[Dictionary] = []
var confetti_audio: AudioStreamPlayer
var aviators_audio: AudioStreamPlayer
var anchor: BoneAttachment3D
var props: Dictionary = {}
var viewport: SubViewport
var avatar: Node3D
var overlay: ColorRect
var shader_material: ShaderMaterial
var particles
var buttons: Dictionary = {}
var enabled: Dictionary = {"aviators":false,"party_hat":false,"void":false,"aura":false,"smoke":false}
var timed_mode: int = 0
var timed_age: float = 0.0
var timed_duration: float = 0.0
var clock: float = 0.0
var smoke_target: bool = false
var smoke_transition: bool = false
var smoke_age: float = 0.0
var smoke_swapped: bool = false
var fit_supported: bool = false
var character_profile: String = "ocno"
var initialized: bool = false
var last_mode: int = -1

func bind(vp: SubViewport, character: Node3D, skeleton: Skeleton3D, head_index: int, fit_profile: String = "ocno") -> void:
    viewport = vp
    avatar = character
    character_profile = fit_profile
    fit_supported = fit_profile in ["ocno","chibi"]
    anchor = BoneAttachment3D.new()
    anchor.name = "OccultusAccessoryAnchor"
    skeleton.add_child(anchor)
    anchor.bone_idx = head_index
    var layer := CanvasLayer.new()
    layer.layer = 10
    viewport.add_child(layer)
    overlay = ColorRect.new()
    overlay.name = "OccultusTransformation"
    overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    overlay.size = Vector2(viewport.size)
    shader_material = ShaderMaterial.new()
    shader_material.shader = TransformShader
    overlay.material = shader_material
    overlay.hide()
    layer.add_child(overlay)
    # Draw after the transformation overlay so smoke stays white and confetti retains color.
    var front := CanvasLayer.new()
    front.layer = 11
    viewport.add_child(front)
    particles = Particles.new()
    front.add_child(particles)
    confetti_audio = _make_audio_player("res://effects/confetti-pop.mp3", "ConfettiAudio")
    aviators_audio = _make_audio_player("res://effects/BOWBOW.mp3", "AviatorsAudio")
    initialized = true
    _sync_buttons()

# Read original MP3 bytes directly: the preview does not require an editor import.
func _make_audio_player(path: String, player_name: String) -> AudioStreamPlayer:
    var player := AudioStreamPlayer.new()
    player.name = player_name
    player.volume_db = -5.0
    player.max_polyphony = 1
    var data := preload("res://portable_assets.gd").bytes(path)
    if not data.is_empty():
        var sound := AudioStreamMP3.new()
        sound.data = data
        sound.loop = false
        player.stream = sound
    else:
        push_warning("Missing effect audio: " + path)
    viewport.add_child(player)
    return player


# Release all per-character nodes and material references before the next GLB import.
func unbind() -> void:
    initialized = false
    if is_instance_valid(aviators_audio):
        aviators_audio.stop()
        aviators_audio.free()
    if is_instance_valid(confetti_audio):
        confetti_audio.stop()
        confetti_audio.free()
    if is_instance_valid(overlay):
        overlay.get_parent().free()
    if is_instance_valid(particles):
        particles.get_parent().free()
    if is_instance_valid(anchor):
        anchor.free()
    props.clear()
    marble_bindings.clear()
    avatar = null
    anchor = null
    overlay = null
    shader_material = null
    particles = null
    confetti_audio = null
    aviators_audio = null
    fit_supported = false
    character_profile = "ocno"
    enabled = {"aviators":false,"party_hat":false,"void":false,"aura":false,"smoke":false}
    timed_mode = 0
    timed_age = 0.0
    timed_duration = 0.0
    clock = 0.0
    smoke_target = false
    smoke_transition = false
    smoke_age = 0.0
    smoke_swapped = false
    last_mode = -1
    _sync_buttons()

func set_buttons(value: Dictionary) -> void:
    buttons = value
    _sync_buttons()

func _sync_buttons() -> void:
    for key in buttons:
        var button: Button = buttons[key]
        var wearable: bool = key == "aviators" or key == "party_hat"
        button.disabled = not initialized or (wearable and not fit_supported) or (key == "smoke" and smoke_transition)
        if key == "smoke":
            button.text = "Smoke: reappear" if enabled["smoke"] else "Smoke: disappear"
        if button.toggle_mode:
            button.set_pressed_no_signal(bool(enabled.get(key,false)))

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    m.metallic = metallic
    m.roughness = roughness
    return m

func _part(parent: Node3D, geometry: Mesh, material: StandardMaterial3D, pos: Vector3) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    item.mesh = geometry
    item.material_override = material
    item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    item.position = pos
    parent.add_child(item)
    return item

func _wearable_fit(key: String) -> Dictionary:
    if character_profile == "chibi":
        if key == "aviators":
            return {"position":Vector3(0.0,0.268,0.076),"scale":Vector3(0.33825,0.264,0.33825),"roll":0.0}
        return {"position":Vector3(0.016,0.824,0.060),"scale":Vector3(1.55,1.55,1.55),"roll":-7.0}
    if key == "aviators":
        return {"position":Vector3(0.0,0.103,0.039),"scale":Vector3(0.095,0.075,0.095),"roll":0.0}
    return {"position":Vector3(0.015,0.248,0.036),"scale":Vector3.ONE,"roll":-5.0}

# Load the supplied textured GLB on first activation, without an editor import.
# All geometry, UVs and PBR materials in the supplied file remain intact.
func _make_aviators() -> Node3D:
    var data := preload("res://portable_assets.gd").bytes("res://effects/Sunglasses.glb")
    if data.is_empty():
        push_warning("Sunglasses GLB missing.")
        return null
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    if doc.append_from_buffer(data, "", state) != OK:
        push_warning("Sunglasses GLB import failed.")
        return null
    var loaded := doc.generate_scene(state)
    if not loaded is Node3D:
        if loaded != null:
            loaded.free()
        push_warning("Sunglasses GLB did not generate a 3D scene.")
        return null
    var root := Node3D.new()
    root.name = "SuppliedSunglasses"
    var fit := _wearable_fit("aviators")
    root.position = fit["position"]
    root.scale = fit["scale"]
    root.add_child(loaded)
    if loaded is MeshInstance3D:
        (loaded as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    for child in root.find_children("*", "MeshInstance3D", true, false):
        (child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return root

func _make_hat() -> Node3D:
    var root := Node3D.new()
    root.name = "PartyHat"
    var fit := _wearable_fit("party_hat")
    root.position = fit["position"]
    root.scale = fit["scale"]
    root.rotation.z = deg_to_rad(float(fit["roll"]))
    var cone := CylinderMesh.new()
    cone.top_radius = 0.003
    cone.bottom_radius = 0.043
    cone.height = 0.116
    cone.radial_segments = 24
    cone.rings = 1
    _part(root,cone,_material(Color("8551c8"),0.0,0.72),Vector3(0,0.058,0))
    var band := CylinderMesh.new()
    band.top_radius = 0.042
    band.bottom_radius = 0.044
    band.height = 0.008
    band.radial_segments = 24
    band.rings = 1
    _part(root,band,_material(Color("e6bf57"),0.35,0.42),Vector3(0,0.004,0))
    var pom := SphereMesh.new()
    pom.radius = 0.010
    pom.height = 0.020
    pom.radial_segments = 16
    pom.rings = 8
    _part(root,pom,_material(Color("f2d36d"),0.0,0.85),Vector3(0,0.120,0))
    return root

func trigger(key: String) -> bool:
    if not initialized or not KEYS.has(key):
        return false
    if key == "aviators" or key == "party_hat":
        if not fit_supported:
            return false
        if not props.has(key):
            var prop: Node3D = _make_aviators() if key == "aviators" else _make_hat()
            if prop == null:
                _sync_buttons()
                return false
            anchor.add_child(prop)
            props[key] = prop
        enabled[key] = not bool(enabled[key])
        props[key].visible = enabled[key]
        if key == "aviators":
            aviators_audio.stop()
            if bool(enabled[key]) and aviators_audio.stream != null:
                aviators_audio.play()
    elif key == "confetti":
        particles.burst()
        confetti_audio.stop()
        if confetti_audio.stream != null:
            confetti_audio.play()
    elif key == "reality":
        timed_mode = 1
        timed_age = 0.0
        timed_duration = 1.6
    elif key == "aura":
        enabled[key] = not bool(enabled[key])
    elif key == "void":
        enabled[key] = not bool(enabled[key])
        if not _set_marble(bool(enabled[key])):
            enabled[key] = false
    elif key == "smoke":
        if smoke_transition or particles.smoke_texture == null:
            return false
        smoke_target = not bool(enabled["smoke"])
        smoke_transition = true
        smoke_swapped = false
        smoke_age = 0.0
        particles.smoke()
    _sync_buttons()
    _apply_overlay()
    return true

func frozen() -> bool:
    return false

func active() -> bool:
    return initialized and (timed_mode != 0 or bool(enabled["aura"]) or smoke_transition or particles.confetti_age >= 0.0 or particles.smoke_age >= 0.0)

func _set_marble(value: bool) -> bool:
    if value and marble_bindings.is_empty():
        var image := preload("res://portable_assets.gd").png("res://effects/marble.png")
        if image.is_empty():
            return false
        image.generate_mipmaps()
        var stone := ImageTexture.create_from_image(image)
        for child in avatar.find_children("*","MeshInstance3D",true,false):
            var mesh := child as MeshInstance3D
            if mesh.mesh == null or (anchor != null and anchor.is_ancestor_of(mesh)):
                continue
            for index in range(mesh.mesh.get_surface_count()):
                var active_material := mesh.get_active_material(index)
                var source := active_material as StandardMaterial3D
                if source == null or source.albedo_texture == null:
                    continue
                # Only the original textured surfaces, not teeth, cavity or props.
                var material := ShaderMaterial.new()
                material.shader = MarbleShader
                material.set_shader_parameter("marble_texture",stone)
                material.set_shader_parameter("original_albedo",source.albedo_texture)
                var binding := {"mesh":mesh,"surface":index,"previous":mesh.get_surface_override_material(index),"stone":material}
                var face_pass := source.next_pass as ShaderMaterial
                if face_pass != null and face_pass.shader == preload("res://chibi/face.gdshader"):
                    face_pass.set_shader_parameter("marble_texture",stone)
                    material.next_pass = face_pass
                    binding["chibi_material"] = face_pass
                marble_bindings.append(binding)
    for binding in marble_bindings:
        if binding.has("chibi_material"):
            binding["chibi_material"].set_shader_parameter("marble_enabled",value)
        var mesh: MeshInstance3D = binding["mesh"]
        mesh.set_surface_override_material(int(binding["surface"]),binding["stone"] if value else binding["previous"])
    return not marble_bindings.is_empty()

func _apply_overlay() -> void:
    var mode: int = 0 if enabled["smoke"] else timed_mode
    var aura: bool = bool(enabled["aura"]) and not bool(enabled["smoke"])
    overlay.visible = mode != 0 or aura
    if overlay.visible:
        overlay.size = Vector2(viewport.size)
        shader_material.set_shader_parameter("effect_mode",mode)
        shader_material.set_shader_parameter("aura_enabled",aura)
        shader_material.set_shader_parameter("phase",clock)
        shader_material.set_shader_parameter("strength",clampf((timed_duration-timed_age)*5.0,0.0,1.0))

func step(dt: float) -> bool:
    if not initialized:
        return false
    var changed: bool = active()
    if not changed:
        return false
    clock = fmod(clock+dt,1000.0)
    if timed_mode != 0:
        timed_age += dt
        if timed_age >= timed_duration:
            timed_mode = 0
    if smoke_transition:
        smoke_age += dt
        if not smoke_swapped and smoke_age >= 0.76:
            smoke_swapped = true
            enabled["smoke"] = smoke_target
            avatar.visible = not smoke_target
        if smoke_age >= 2.0:
            smoke_transition = false
            _sync_buttons()
    particles.step(dt)
    _apply_overlay()
    return changed
