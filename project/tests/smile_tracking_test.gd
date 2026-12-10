extends SceneTree
# Native regression against the actual production tracking and expression solver.
const Tracking = preload("res://tracking.gd")
var t = Tracking.new()
var checks: int = 0
var failures: int = 0

func check(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        printerr("FAIL: ",message)
    else:
        print("PASS: ",message)

func packet(smile: float, jaw: float = 0.0, voice: bool = false, brow: float = 0.0, eye: float = 0.0) -> void:
    var data: Array = []
    var values: Dictionary = {"FaceAngleX":0.0,"FaceAngleY":0.0,"FaceAngleZ":0.0,"MouthOpen":jaw,"MouthSmile":smile,"Brows":brow,"BrowLeftY":brow,"BrowRightY":brow,"EyeOpenLeft":0.8+eye,"EyeOpenRight":0.8+eye}
    if voice:
        values.merge({"VoiceA":0.2,"VoiceI":0.9,"VoiceU":0.1,"VoiceE":0.3,"VoiceO":0.1,"VoiceSilence":0.0,"VoiceVolume":0.2})
    for k in values:
        data.append({"name":k,"value":values[k]})
    t._ingest(data)

func _initialize() -> void:
    t.stage = "live"
    t.face_found = true
    packet(0.20)
    check(not t.smile_gate.ready and t._solve()["mouthsmileleft"] == 0.0,"startup suppresses smile during calibration")
    for i in range(15):
        packet(0.20+float(i%3-1)*0.004)
    check(t.smile_gate.ready and absf(t.smile_gate.baseline-0.20)<0.005,"16-frame neutral calibration")
    for i in range(30):
        packet(0.20+float(i%5)*0.01,0.0)
    check(t._solve()["mouthsmileleft"]==0.0,"ordinary neutral drift does not smile")
    packet(0.55)
    packet(0.20)
    check(t._solve()["mouthsmileleft"]==0.0,"isolated spikes rejected")
    for i in range(30):
        packet(0.22,0.65,true)
    var talk: Dictionary = t._solve()
    check(talk["jawopen"]>0.3 and talk["mouthstretchleft"]>0.0 and talk["mouthsmileleft"]==0.0 and talk["correctsmilejawleft"]==0.0,"speech and jaw open without smiling")
    for i in range(3):
        packet(0.35)
    var smile: Dictionary = t._solve()
    check(smile["mouthsmileleft"]>0.4 and smile["mouthsmileleft"]==smile["mouthsmileright"],"sustained real smile engages both sides")
    for i in range(6):
        packet(0.55,0.65,true)
        t.tick(0.033)
    var laugh: Dictionary = t._solve()
    check(laugh["mouthsmileleft"]>0.95 and laugh["jawopen"]>0.3 and laugh["correctsmilejawleft"]>0.3,"laughing combines smile with open jaw")
    t.mouth_gain=0.5
    check(t._solve()["mouthsmileleft"]>0.95,"smile independent of jaw gain")
    t.mouth_gain=2.0
    check(t._solve()["mouthsmileleft"]>0.95,"high jaw gain does not change smile")
    packet(0.255)
    check(t._solve()["mouthsmileleft"]==0.0 and t._solve()["correctsmilejawleft"]==0.0,"release target goes exactly to zero")
    for i in range(12):
        t.tick(0.033)
    check(float(t.pose.get("mouthsmileleft",1.0))==0.0,"rendered smile settles to exact zero")
    for i in range(3):
        packet(0.55)
    t.face_found=false
    t.tick(0.033)
    check(t.smile_gate.weight==0.0 and not t.smile_gate.active,"face loss cancels expression")
    t.face_found=true
    packet(0.55)
    check(t._solve()["mouthsmileleft"]==0.0,"reacquisition needs new sustained evidence")
    packet(0.55)
    packet(0.55)
    check(t._solve()["mouthsmileleft"]>0.95,"smile works again after face reacquisition")
    t._ingest([])
    check(t.smile_gate.weight==0.0,"missing tracking parameters clear smile")
    t.recenter()
    check(not t.smile_gate.ready and t.smile_gate.weight==0.0,"manual recenter clears smile")
    for i in range(16):
        packet(-0.10)
    check(t.smile_gate.ready and t._solve()["mouthsmileleft"]==0.0,"new negative neutral baseline works")
    for i in range(3):
        packet(0.25)
    t.last_frame=Time.get_ticks_msec()-500
    t.tick(0.033)
    check(t.smile_gate.weight==0.0,"stale input clears expression")
    t.disconnect_vts()
    check(not t.smile_gate.ready and t.smile_gate.weight==0.0,"disconnect resets calibration")
    # Exercise the entire ingest/solve chain, not just the mathematical gate.
    t.stage = "live"
    t.face_found = true
    for i in range(16):
        packet(0.20)
    check(t.smile_gate.ready and t.upper_neutral.has("Brows") and t.upper_neutral.has("EyeOpenLeft"),"upper face baseline captured from neutral window")
    for i in range(30):
        packet(0.23,0.0,false,0.35,0.0)
    var brow_pose: Dictionary = t._solve()
    check(brow_pose["browouterupleft"]>0.0 and brow_pose["mouthsmileleft"]==0.0 and brow_pose["cheeksquintleft"]==0.0,"brows with small correlated mouth error stay neutral")
    for i in range(3):
        packet(0.55,0.0,false,0.25,0.1)
    check(t._solve()["mouthsmileleft"]>0.9 and t._solve()["cheeksquintleft"]>0.65,"smile and cheek lift survive combined expression")
    packet(0.2)
    check(t._solve()["mouthsmileleft"]==0.0,"mouth release clears smile")
    var lower_only: Array = [{"name":"FaceAngleX","value":0.0},{"name":"FaceAngleY","value":0.0},{"name":"FaceAngleZ","value":0.0},{"name":"MouthOpen","value":0.0},{"name":"MouthSmile","value":0.30}]
    for i in range(3):
        t._ingest(lower_only)
    check(t._solve()["mouthsmileleft"]>0.3 and t._solve()["cheeksquintleft"]>0.3,"optional upper channels cannot freeze mouth or cheeks")
    t.recenter()
    for i in range(16):
        packet(0.2,0.0,false,0.0 if i%2==0 else 0.5,0.0)
    check(t.smile_gate.ready,"unstable eyebrow does not restart smile calibration")
    print("Smile tracking native regression: ",checks-failures,"/",checks," passed")
    quit(0 if failures==0 else 1)
