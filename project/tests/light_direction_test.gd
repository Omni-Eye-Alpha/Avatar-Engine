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
    # No actual tracking, OBS network or persistent settings involved.
    var studio = Studio.new()
    studio.env = Environment.new()
    var rig = Node3D.new()
    root.add_child(rig)
    for i in range(3):
        var lamp = DirectionalLight3D.new()
        rig.add_child(lamp)
        studio.lamps.append(lamp)
    studio.spot = SpotLight3D.new()
    rig.add_child(studio.spot)
    var host = VBoxContainer.new()
    root.add_child(host)
    studio._build_light_side_slider(host)
    var slider = host.find_child("LightDirectionSlider",true,false) as HSlider
    check(slider != null,"real horizontal slider exists")
    check(is_equal_approx(slider.min_value,-75.0) and is_equal_approx(slider.max_value,75.0),"slider spans both sides")
    for preset in Studio.LIGHTS:
        studio._choose_light(preset)
        studio._reset_light_side()
        var home: Vector3 = Studio.LIGHTS[preset]["directions"][0]
        var fill: Vector3 = Studio.LIGHTS[preset]["directions"][1]
        var rim: Vector3 = Studio.LIGHTS[preset]["directions"][2]
        check(studio.lamps[0].position == home,"exact preset default: "+preset)
        var energy: float = studio.lamps[0].light_energy
        var color: Color = studio.lamps[0].light_color
        for angle in [-75.0,-30.0,0.0,30.0,75.0]:
            slider.value = angle
            var actual: Vector3 = studio.lamps[0].position
            check(absf(studio._light_azimuth(actual)-angle)<0.001,"azimuth: "+preset+" "+str(angle))
            check(is_equal_approx(actual.y,home.y) and is_equal_approx(actual.length(),home.length()),"height and radius retained")
            check(studio.lamps[1].position == fill and studio.lamps[2].position == rim,"fill and rim unchanged")
            check(is_equal_approx(studio.lamps[0].light_energy,energy) and studio.lamps[0].light_color == color,"strength and color unchanged")
            var facing: Vector3 = -studio.lamps[0].basis.z
            check(facing.is_equal_approx(-actual.normalized()),"key aims at model")
        studio._apply_lighting()
        check(absf(studio._light_azimuth(studio.lamps[0].position)-75.0)<0.001,"reapply does not accumulate")
        studio._toggle_spot()
        check(studio.spot.visible and not studio.lamps[0].visible,"spot mode preserved")
        for angle in [-75.0,0.0,75.0]:
            slider.value = angle
            check(absf(studio._light_azimuth(studio.spot.position)-angle)<0.001,"spot direction: "+str(angle))
            var direction: Vector3 = (Studio.SPOT_TARGET-studio.spot.position).normalized()
            check((-studio.spot.basis.z).is_equal_approx(direction),"spot target stays fixed")
        studio._reset_light_side()
        check(studio.spot.position == Studio.SPOT_HOME,"spot preset reset exact")
    check(studio.dirty and studio.save_due >= 0.0,"UI changes trigger redraw and save")
    host.free()
    rig.free()
    studio.free()
    print("Native light direction checks: ",checks-failures,"/",checks)
    quit(0 if failures==0 else 1)
