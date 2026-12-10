extends RefCounted
# Discrete art states only; the realistic OcNo tracking solver is not changed.
const FACE_SHADER = preload("res://chibi/face.gdshader")
var materials: Array[ShaderMaterial] = []
var eye_state: int = 0
var mouth_state: int = 0
var pending_eye: int = 0
var pending_mouth: int = 0
var eye_age: float = 0.0
var mouth_age: float = 0.0

func bind(character: Node3D) -> bool:
    clear()
    var atlas := Image.new()
    if atlas.load_png_from_buffer(preload("res://portable_assets.gd").bytes("res://chibi/expressions.png")) != OK:
        return false
    var atlas_tex := ImageTexture.create_from_image(atlas)
    for child in character.find_children("*","MeshInstance3D",true,false):
        var mesh := child as MeshInstance3D
        if mesh.mesh == null:
            continue
        for i in range(mesh.mesh.get_surface_count()):
            var source := mesh.get_active_material(i) as StandardMaterial3D
            if source == null or source.albedo_texture == null:
                continue
            # Keep native glTF material and every original PBR texture/channel.
            # Only the facial ink is a separate transparent render pass.
            var base := source.duplicate() as StandardMaterial3D
            var mat := ShaderMaterial.new()
            mat.shader = FACE_SHADER
            mat.set_shader_parameter("expressions",atlas_tex)
            base.next_pass = mat
            mesh.set_surface_override_material(i,base)
            materials.append(mat)
    return not materials.is_empty()

func clear() -> void:
    materials.clear()
    eye_state = 0
    mouth_state = 0
    pending_eye = 0
    pending_mouth = 0
    eye_age = 0.0
    mouth_age = 0.0

func choose(p: Dictionary) -> Vector2i:
    var jaw: float = float(p.get("jawopen",0.0))
    var smile: float = maxf(float(p.get("mouthsmileleft",0.0)),float(p.get("mouthsmileright",0.0)))
    var frown: float = maxf(float(p.get("mouthfrownleft",0.0)),float(p.get("mouthfrownright",0.0)))
    var left_up: float = float(p.get("browouterupleft",0.0))
    var right_up: float = float(p.get("browouterupright",0.0))
    var down: float = minf(float(p.get("browdownleft",0.0)),float(p.get("browdownright",0.0)))
    var wide: float = maxf(float(p.get("eyewideleft",0.0)),float(p.get("eyewideright",0.0)))
    var blink: float = minf(float(p.get("eyeblinkleft",0.0)),float(p.get("eyeblinkright",0.0)))
    var eye: int = 0
    if blink > 0.72 or (eye_state == 5 and blink > 0.42):
        eye = 5
    elif down > 0.32 or frown > 0.35:
        eye = 3
    elif smile > (0.18 if eye_state == 1 else 0.28):
        eye = 1
    elif absf(left_up-right_up) > 0.30 and maxf(left_up,right_up) > 0.38:
        eye = 4
    elif wide > 0.45 or minf(left_up,right_up) > 0.42:
        eye = 2
    var mouth: int = 0
    var speaking: bool = jaw > (0.035 if mouth_state in [1,2,3] else 0.065)
    if eye == 3 and (down > 0.42 or frown > 0.35):
        mouth = 4
    elif speaking:
        if smile > 0.26 and jaw > 0.22:
            mouth = 2
        elif eye == 2 and jaw > 0.45:
            mouth = 3
        else:
            mouth = 1
    elif smile > 0.23:
        mouth = 5
    return Vector2i(eye,mouth)

func tick(p: Dictionary, fresh: bool, dt: float) -> bool:
    var target := choose(p) if fresh else Vector2i.ZERO
    if target.x != pending_eye:
        pending_eye = target.x
        eye_age = 0.0
    else:
        eye_age += dt
    if target.y != pending_mouth:
        pending_mouth = target.y
        mouth_age = 0.0
    else:
        mouth_age += dt
    var changed: bool = false
    if eye_state != pending_eye and (eye_age >= 0.035 or pending_eye == 5 or eye_state == 5 or not fresh):
        eye_state = pending_eye
        changed = true
    if mouth_state != pending_mouth and (mouth_age >= 0.020 or not fresh):
        mouth_state = pending_mouth
        changed = true
    if changed:
        for mat in materials:
            mat.set_shader_parameter("eye_state",eye_state)
            mat.set_shader_parameter("mouth_state",mouth_state)
    return changed
