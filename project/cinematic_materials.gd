extends RefCounted
# Only known material names are eligible. Eyes and oral surfaces are untouched.
const EXPECTED_SURFACES = 11
const PROFILES = {
    "face": [0.42, 0.32], "skin": [0.38, 0.30],
    "jacket": [0.64, 0.38], "shirt": [0.14, 0.12],
    "pants": [0.32, 0.12], "boots": [0.55, 0.18],
    "belt": [0.32, 0.25], "hardware": [0.20, 0.48], "coated": [0.0, 0.42]
}
var bindings: Array = []
var cache: Dictionary = {}
var texture_cache: Dictionary = {}
var failures: int = 0

static func material_key(name: String) -> String:
    var clean := name.to_lower().replace(" ", "").replace("|", "").replace("_", "").replace("-", "")
    if clean == "chestpocketbuttonsglossywhitecoatedmetal048":
        return "coated"
    for key in PROFILES:
        if clean == str(key) + "referencematerial":
            return str(key)
    return ""

func _texture(key: String, suffix: String) -> Texture2D:
    var texture_key: String = key + "_" + suffix
    if texture_cache.has(texture_key):
        return texture_cache[texture_key] as Texture2D
    var image := preload("res://portable_assets.gd").png("res://cinematic_maps/" + texture_key + ".png")
    if image.is_empty():
        return null
    if image.generate_mipmaps(suffix == "normal") != OK:
        return null
    var texture := ImageTexture.create_from_image(image)
    texture_cache[texture_key] = texture
    return texture

func _enhance(original: StandardMaterial3D, key: String) -> StandardMaterial3D:
    var enhanced := original.duplicate() as StandardMaterial3D
    enhanced.clearcoat_enabled = false
    if key not in ["hardware", "coated"]:
        var base: Texture2D = original.albedo_texture if key == "shirt" and original.albedo_texture != null else _texture(key, "base")
        var normal := _texture(key, "normal")
        var rough := _texture(key, "rough")
        if base == null or normal == null or rough == null:
            return null
        enhanced.albedo_texture = base
        enhanced.normal_enabled = true
        enhanced.normal_texture = normal
        enhanced.roughness_texture = rough
        enhanced.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
        enhanced.roughness = 1.0
        enhanced.metallic = 0.0
        if key in ["face", "skin"]:
            enhanced.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
        if key == "jacket":
            enhanced.clearcoat_enabled = false
            enhanced.vertex_color_use_as_albedo = true
    elif key == "hardware":
        # Imported ORM stores metallic in B and roughness in G.
        enhanced.metallic = 0.72
        enhanced.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
        enhanced.roughness = 0.76
        enhanced.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
    else:
        # Zipper, fasteners and white buttons share this slot. Preserve vertex colors.
        # A restrained coated finish avoids turning the white buttons into bare metal.
        enhanced.vertex_color_use_as_albedo = true
        enhanced.metallic = 0.16
        enhanced.roughness = 0.48
        enhanced.normal_enabled = false
    enhanced.normal_scale = float(PROFILES[key][0])
    enhanced.metallic_specular = float(PROFILES[key][1])
    enhanced.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    return enhanced

func bind_meshes(meshes: Array) -> void:
    bindings.clear()
    cache.clear()
    texture_cache.clear()
    failures = 0
    for mesh: MeshInstance3D in meshes:
        if mesh.material_override != null:
            continue
        for i in range(mesh.mesh.get_surface_count()):
            var original := mesh.get_active_material(i) as StandardMaterial3D
            if original == null:
                continue
            var key := material_key(original.resource_name)
            if key.is_empty():
                continue
            # Cache per material object, not per arbitrary surface slot.
            var id := original.get_instance_id()
            if not cache.has(id):
                cache[id] = _enhance(original, key)
            var enhanced = cache[id]
            if enhanced == null:
                failures += 1
                continue
            bindings.append({"mesh": mesh, "surface": i, "original_override": mesh.get_surface_override_material(i), "original": original, "enhanced": enhanced, "key": key})

func apply(enabled: bool) -> void:
    for binding in bindings:
        binding["mesh"].set_surface_override_material(binding["surface"], binding["enhanced"] if enabled else binding["original_override"])

# Count the actual currently selected resources, not the number of candidate maps.
func active_count() -> int:
    var count: int = 0
    for binding in bindings:
        var mesh: MeshInstance3D = binding["mesh"]
        var m: StandardMaterial3D = binding["enhanced"]
        if mesh.get_active_material(binding["surface"]) != m:
            continue
        if binding["key"] not in ["hardware", "coated"] and (m.albedo_texture == null or m.normal_texture == null or m.roughness_texture == null or not m.normal_enabled):
            continue
        count += 1
    return count

func describe() -> String:
    var lines: PackedStringArray = []
    for binding in bindings:
        var mesh: MeshInstance3D = binding["mesh"]
        var m: StandardMaterial3D = mesh.get_active_material(binding["surface"]) as StandardMaterial3D
        if m == null:
            continue
        var mode: String = "HD" if m == binding["enhanced"] else "Classic"
        var dimensions: String = str(m.albedo_texture.get_size()) if m.albedo_texture != null else "no base map"
        lines.append(str(binding["key"]) + " · " + mode + " · " + dimensions)
    return "\n".join(lines)
