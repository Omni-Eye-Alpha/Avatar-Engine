extends SceneTree
# Run under Godot 4.4+ with an isolated user data directory and a mock VTS server.
const Tracking = preload("res://tracking.gd")
var t = Tracking.new()
var start: int
var scenario: String
func _initialize() -> void:
    start = Time.get_ticks_msec()
    t.port = int(OS.get_environment("OCNO_TEST_PORT"))
    scenario = OS.get_environment("OCNO_TEST_CASE")
    if scenario == "cached_rejected":
        var cfg = ConfigFile.new()
        cfg.set_value("auth", str(t.port), "expired-test-token")
        cfg.save("user://vts_auth.cfg")
    if scenario == "alternate":
        t.port = 8001
    t.connect_vts()
func _process(delta: float) -> bool:
    t.tick(delta)
    if scenario == "error51" and t.stage == "off" and t.failure.contains("51"):
        print("PASS: no duplicate authorization request")
        quit(0)
    elif scenario == "disabled" and t.stage == "off" and t.failure.contains("disabled"):
        print("PASS: disabled API detected before authentication")
        quit(0)
    elif t.stage == "live" and t.face_found and t.raw.has("MouthOpen"):
        var cfg = ConfigFile.new()
        if cfg.load("user://vts_auth.cfg") == OK and cfg.get_value("auth",str(t.active_port),"") == "test-granted-token":
            print("PASS: native authentication, persisted credential, and tracking inputs")
            t.disconnect_vts()
            quit(0)
        else:
            quit(1)
    elif Time.get_ticks_msec()-start > 26000:
        printerr("FAIL: ",t.status)
        quit(1)
    return false
