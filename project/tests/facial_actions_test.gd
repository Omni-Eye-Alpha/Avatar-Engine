extends SceneTree
const Tracking = preload("res://tracking.gd")
var t = Tracking.new()
var failures: int = 0
func check(ok: bool, message: String) -> void:
    print("PASS: " if ok else "FAIL: ",message)
    if not ok:
        failures += 1
func packet(extra: Dictionary = {}, omit: Array = []) -> void:
    var values: Dictionary = {"FaceAngleX":0.0,"FaceAngleY":0.0,"FaceAngleZ":0.0,"MouthOpen":0.0,"MouthSmile":0.20,"Brows":0.0,"BrowLeftY":0.0,"BrowRightY":0.0,"EyeOpenLeft":0.8,"EyeOpenRight":0.8,"MouthX":0.0,"CheekPuff":0.0}
    values.merge(extra,true)
    for k in omit:
        values.erase(k)
    var data: Array = []
    for k in values:
        data.append({"name":k,"value":values[k]})
    t._ingest(data)
func _initialize() -> void:
    t.stage = "live"
    t.face_found = true
    # Regression: unstable smile calibration must not freeze the entire face.
    packet()
    for i in range(20):
        packet({"MouthSmile":0.4 if i%2==0 else -0.2,"MouthOpen":0.65,"EyeOpenLeft":0.0,"BrowLeftY":0.35})
        t.tick(0.033)
    check(not t.smile_gate.ready,"unstable smile remains uncalibrated")
    check(float(t.pose.get("jawopen",0.0))>0.3,"jaw remains active during smile calibration")
    check(float(t.pose.get("eyeblinkleft",0.0))>0.5,"blink remains active during smile calibration")
    check(float(t.pose.get("browouterupleft",0.0))>0.1,"brow remains active during smile calibration")
    check(float(t.pose.get("mouthsmileleft",0.0))==0.0,"uncalibrated smile stays neutral")
    t.last_frame=Time.get_ticks_msec()-1000
    for i in range(30):
        t.tick(0.033)
    check(float(t.pose.get("jawopen",0.0))==0.0,"stale tracking returns jaw to neutral")
    t.disconnect_vts()
    t.stage="live"
    t.face_found=true
    for i in range(16):
        packet()
    check(t.smile_gate.ready,"neutral calibration completes")
    packet({"EyeOpenLeft":0.4})
    var q: Dictionary = t._solve()
    check(q["eyeblinkleft"]>0.4 and q["eyesquintleft"]>0.1 and q["eyeblinkright"]==0.0,"partial unilateral closure")
    check(q["cheeksquintleft"]>0.08 and q["cheeksquintright"]==0.0 and q["mouthsmileleft"]==0.0,"partial squint recruits cheek without a smile")
    packet({"EyeOpenLeft":0.0})
    q=t._solve()
    check(q["eyeblinkleft"]==1.0 and q["eyesquintleft"]==0.0,"wink closes without extra squint")
    packet({"BrowLeftY":0.04})
    q=t._solve()
    check(q["browouterupleft"]>0.0 and q["browouterupright"]==0.0,"small independent brow motion")
    packet({"MouthOpen":0.8})
    q=t._solve()
    check(q["jawopen"]>0.5 and q["cheeksquintleft"]==0.0 and q["mouthsmileleft"]==0.0,"jaw alone does not smile or raise cheeks")
    packet({"CheekPuff":0.8})
    check(t._solve()["cheekpuff"]>0.5,"explicit calibrated cheek puff")
    packet({"CheekPuff":0.8,"MouthOpen":0.9})
    check(t._solve()["cheekpuff"]<0.1,"open jaw suppresses puff")
    packet({},["CheekPuff","MouthX"])
    check(not t._solve().has("cheekpuff") and t._delta("MouthX")==0.0,"missing optional channels cannot create expressions")
    t._ingest([])
    check(t.last_frame<0,"malformed sample invalidates freshness")
    t.recenter()
    for i in range(16):
        packet({"MouthOpen":0.5 if i%2==0 else 0.0})
    check(t.smile_gate.ready,"moving jaw does not block mouth smile calibration")
    for i in range(16):
        packet()
    check(t.smile_gate.ready,"stable neutral recovers")
    packet({"MouthOpen":0.015})
    q=t._solve()
    check(q["correctlipseal"]>0.0 and q["mouthsmileleft"]==0.0,"small jaw uses lip seal without grin")
    packet({"MouthOpen":0.7,"VoiceA":0.0,"VoiceI":0.0,"VoiceU":1.0,"VoiceE":0.0,"VoiceO":0.0,"VoiceVolume":0.2,"VoiceSilence":0.0})
    q=t._solve()
    check(q["mouthpucker"]>0.05 and q["mouthsmileleft"]==0.0,"U vowel rounds lips without activating smile")
    packet({"MouthOpen":0.0,"VoiceA":0.0,"VoiceI":0.0,"VoiceU":1.0,"VoiceE":0.0,"VoiceO":0.0,"VoiceVolume":0.2,"VoiceSilence":0.0})
    q=t._solve()
    check(q["mouthpucker"]==0.0 and q["correctlipseal"]==0.0,"camera-closed mouth remains closed despite background audio")
    var custom: Array = [{"name":"OcNoFaceHeartbeat","value":0.1},{"name":"OcNoSmileLeft","value":0.7},{"name":"OcNoSmileRight","value":0.0}]
    check(t._with_detail([],custom).size()==2,"fresh explicit bridge channels read")
    t.detail_seen_at=Time.get_ticks_msec()-300
    check(t._with_detail([],custom).is_empty(),"unchanged stale bridge rejected")
    custom[0]["value"]=0.2
    check(t._with_detail([],custom).size()==2,"changed heartbeat refreshes bridge")
    t.neutral["OcNoSmileLeft"]=0.0
    t.neutral["OcNoSmileRight"]=0.0
    t.raw["OcNoSmileLeft"]=0.7
    t.raw["OcNoSmileRight"]=0.0
    t.smile_gate.weight=0.6
    q=t._solve()
    check(q["mouthsmileleft"]>0.5 and q["mouthsmileright"]==0.0,"explicit independent smile distributes gated expression")
    t.smile_gate.weight=0.0
    q=t._solve()
    check(q["mouthsmileleft"]==0.0 and q["mouthsmileright"]==0.0,"bridge cannot bypass smile guard")
    t.detail_seen_at=Time.get_ticks_msec()-300
    check(not t._detail_available("OcNoSmileLeft"),"stale detail not consumed by solver")
    t.anatomical_face=false
    packet({"MouthOpen":0.8})
    check(t._solve()["cheeksquintleft"]==0.0,"legacy jaw-only motion does not raise cheeks")
    for i in range(3):
        packet({"MouthSmile":0.55})
    check(t._solve()["cheeksquintleft"]>0.65 and t._solve()["mouthsmileleft"]>0.9,"legacy mode also uses restored smile and cheeks")
    quit(0 if failures==0 else 1)
