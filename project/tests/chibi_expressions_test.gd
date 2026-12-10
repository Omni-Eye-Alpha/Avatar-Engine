extends SceneTree
const Expressions = preload("res://chibi/expressions.gd")
func _initialize() -> void:
    var e = Expressions.new()
    var cases: Array = [
        [{},Vector2i(0,0)],
        [{"jawopen":0.3},Vector2i(0,1)],
        [{"mouthsmileleft":0.7,"jawopen":0.5},Vector2i(1,2)],
        [{"eyewideleft":0.8,"jawopen":0.8},Vector2i(2,3)],
        [{"browdownleft":0.7,"browdownright":0.7},Vector2i(3,4)],
        [{"browouterupright":0.8},Vector2i(4,0)],
        [{"mouthsmileleft":0.8},Vector2i(1,5)],
        [{"eyeblinkleft":0.9,"eyeblinkright":0.9},Vector2i(5,0)]
    ]
    for case in cases:
        if e.choose(case[0]) != case[1]:
            push_error("Chibi expression mismatch: " + str(case))
            quit(1)
            return
    e.tick({"jawopen":0.5},true,0.033)
    e.tick({"jawopen":0.5},true,0.033)
    if e.mouth_state != 1:
        quit(1)
        return
    e.tick({},false,0.033)
    if e.mouth_state != 0:
        quit(1)
        return
    # A real native material with only an albedo map must retain that map.
    var root := Node3D.new()
    var mesh := MeshInstance3D.new()
    var primitive := BoxMesh.new()
    var source := StandardMaterial3D.new()
    var image := Image.create(2,2,false,Image.FORMAT_RGBA8)
    image.fill(Color.WHITE)
    source.albedo_texture = ImageTexture.create_from_image(image)
    source.roughness = 0.37
    primitive.material = source
    mesh.mesh = primitive
    root.add_child(mesh)
    if not e.bind(root):
        root.free()
        quit(1)
        return
    var base := mesh.get_active_material(0) as StandardMaterial3D
    if base == null or base.albedo_texture != source.albedo_texture or base.roughness != source.roughness or not base.next_pass is ShaderMaterial or source.next_pass != null:
        root.free()
        quit(1)
        return
    root.free()
    e.clear()
    print("CHIBI_EXPRESSION_TEST_OK")
    quit(0)
