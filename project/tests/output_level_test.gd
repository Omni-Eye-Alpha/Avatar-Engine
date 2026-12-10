extends SceneTree
const Studio = preload("res://studio.gd")
var checks: int = 0
var failures: int = 0
func check(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL: ",message)
    else:
        print("PASS: ",message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    # Do not attach Studio to the tree: no settings, OBS or model import side effects.
    var studio = Studio.new()
    studio.camera = Camera3D.new()
    root.add_child(studio.camera)
    check(is_equal_approx(studio.output_roll,-5.0),"default correction is negative five degrees")
    for angle in [-15.0,-5.0,0.0,5.0,15.0]:
        studio.output_roll = angle
        studio._frame()
        var image_x = studio.camera.basis.inverse()*Vector3.RIGHT
        check(absf(rad_to_deg(atan2(image_x.y,image_x.x))-angle)<0.001,"rendered sign and angle: " + str(angle))
        var before = studio.camera.basis
        studio._frame()
        check(studio.camera.basis.is_equal_approx(before),"no accumulating rotation: " + str(angle))
    studio.output_roll = -5.0
    studio.pan = Vector2(0.1,-0.2)
    studio.zoom = 1.5
    studio._frame()
    var zoomed_image_x = studio.camera.basis.inverse()*Vector3.RIGHT
    check(absf(rad_to_deg(atan2(zoomed_image_x.y,zoomed_image_x.x))+5.0)<0.001,"pan and zoom preserve leveling")
    var host = VBoxContainer.new()
    root.add_child(host)
    studio._build_level_slider(host)
    var level = host.find_child("OutputLevelSlider",true,false) as HSlider
    check(level != null,"actual stage control is a horizontal slider")
    if level != null:
        check(is_equal_approx(level.value,185.0),"saved negative five degrees displays chart 185")
        check(is_equal_approx(level.min_value,165.0) and is_equal_approx(level.max_value,195.0) and is_equal_approx(level.step,0.1),"actual slider chart range and precision")
        for angle in [165.0,180.0,185.0,195.0]:
            level.value = angle
            check(is_equal_approx(studio.output_roll,180.0-angle),"slider changes signed camera roll: " + str(angle))
    host.free()
    studio.camera.free()
    studio.free()
    print("Output level native checks: ",checks-failures,"/",checks)
    quit(0 if failures==0 else 1)
