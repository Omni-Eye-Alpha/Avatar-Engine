extends SceneTree
const Studio = preload("res://studio.gd")

func _initialize() -> void:
    call_deferred("_run")

# Measure the actual imported blend-shape values after the production frame loop.
func _bound(studio, key: String) -> float:
    var result: float = 0.0
    for entry in studio.morphs:
        if entry["key"] == key:
            var mesh: MeshInstance3D = entry["mesh"]
            result = maxf(result,mesh.get_blend_shape_value(int(entry["index"])))
    return result

func _drive(studio, values: Dictionary, frames: int) -> void:
    var data: Array = []
    for key in values:
        data.append({"name":key,"value":values[key]})
    for i in range(frames):
        studio.tracking._ingest(data)
        studio._process(0.033)

# Replay normal VTube Studio API response pairs through the real receive handler.
func _drive_vts(studio, values: Dictionary, frames: int) -> void:
    var data: Array = []
    for key in values:
        data.append({"name":key,"value":values[key]})
    var t = studio.tracking
    for i in range(frames):
        t.pending["test-face"] = {"type":"FaceFoundResponse","deadline":Time.get_ticks_msec()+3000}
        t.pending["test-values"] = {"type":"InputParameterListResponse","deadline":Time.get_ticks_msec()+3000}
        t._receive({"apiName":"VTubeStudioPublicAPI","apiVersion":"1.0","requestID":"test-face","messageType":"FaceFoundResponse","data":{"found":true}})
        t._receive({"apiName":"VTubeStudioPublicAPI","apiVersion":"1.0","requestID":"test-values","messageType":"InputParameterListResponse","data":{"defaultParameters":data,"customParameters":[]}})
        studio._process(0.033)

func _run() -> void:
    # Synthetic inputs only: no camera, network, settings, or renderer changes.
    var studio = Studio.new()
    # Load the actual installed GLB and bind its real deformation targets.
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    var path: String = OS.get_environment("OCNO_MODEL")
    if path.is_empty() or doc.append_from_buffer(FileAccess.get_file_as_bytes(path), "", state) != OK:
        printerr("Native motion asset import failed")
        studio.free()
        quit(1)
        return
    var loaded = doc.generate_scene(state)
    if not loaded is Node3D:
        printerr("Native motion asset has no scene")
        if loaded != null:
            loaded.free()
        studio.free()
        quit(1)
        return
    root.add_child(loaded)
    studio._collect(loaded)
    studio.model_ok = not studio.breath_binding.is_empty() and not studio.morphs.is_empty() and not studio.bones.is_empty()
    var t = studio.tracking
    t.stage = "live"
    t.face_found = true
    t.anatomical_face = true
    var neutral: Dictionary = {"FaceAngleX":0.0,"FaceAngleY":0.0,"FaceAngleZ":0.0,"MouthOpen":0.0,"MouthSmile":0.2,"BrowLeftY":0.0,"BrowRightY":0.0,"EyeOpenLeft":0.8,"EyeOpenRight":0.8,"CheekPuff":0.0,"MouthX":0.0}
    var packet: Array = []
    for k in neutral:
        packet.append({"name":k,"value":neutral[k]})
    for i in range(16):
        t._ingest(packet)
    var active: Dictionary = neutral.duplicate()
    active.merge({"FaceAngleX":20.0,"MouthOpen":0.65,"EyeOpenLeft":0.0,"BrowLeftY":0.35},true)
    packet.clear()
    for k in active:
        packet.append({"name":k,"value":active[k]})
    t._ingest(packet)
    # Execute the actual main animation loop, not just isolated helper calls.
    for i in range(8):
        t._ingest(packet)
        studio._process(0.033)
    var depth: float = studio._motion_speech_breath_target(1.0,1.0)
    var passed: bool = absf(t.head.y)>0.1 and float(t.pose.get("jawopen",0.0))>0.3 and float(t.pose.get("eyeblinkleft",0.0))>0.5 and float(t.pose.get("browouterupleft",0.0))>0.1 and absf(depth-0.72)<0.001
    # Verify the actual imported morph values, not just the scalar formulas.
    active = neutral.duplicate()
    active.merge({"EyeOpenLeft":0.4,"CheekPuff":0.8},true)
    packet.clear()
    for k in active:
        packet.append({"name":k,"value":active[k]})
    t._ingest(packet)
    studio.elapsed = 1.5
    for i in range(9):
        t._ingest(packet)
        studio._process(0.033)
    var cheek: float = 0.0
    var puff: float = 0.0
    for entry in studio.morphs:
        var mesh: MeshInstance3D = entry["mesh"]
        if entry["key"] == "cheeksquintleft":
            cheek = maxf(cheek,mesh.get_blend_shape_value(int(entry["index"])))
        if entry["key"] == "cheekpuff":
            puff = maxf(puff,mesh.get_blend_shape_value(int(entry["index"])))
    passed = passed and studio.model_ok and cheek > 0.08 and puff > 0.30 and studio.breath_applied > 0.5
    print("Native bound motion weights: cheek=",cheek," puff=",puff," breath=",studio.breath_applied)
    # Exercise neutral, a normal smile, brow-only contamination, a natural
    # combined smile, and a fitted low-amplitude smile in the real model.
    _drive(studio,neutral,16)
    var normal_smile: Dictionary = neutral.duplicate()
    normal_smile["MouthSmile"] = 0.55
    _drive(studio,normal_smile,12)
    var smile_l: float = _bound(studio,"mouthsmileleft")
    var smile_r: float = _bound(studio,"mouthsmileright")
    var cheek_l: float = _bound(studio,"cheeksquintleft")
    var cheek_r: float = _bound(studio,"cheeksquintright")
    passed = passed and smile_l > 0.80 and smile_r > 0.80 and cheek_l > 0.65 and cheek_r > 0.65
    print("Native ordinary smile L/R=",smile_l,"/",smile_r," cheek L/R=",cheek_l,"/",cheek_r)
    _drive(studio,neutral,16)
    var brow_only: Dictionary = neutral.duplicate()
    brow_only.merge({"MouthSmile":0.23,"BrowLeftY":0.25,"BrowRightY":0.25},true)
    _drive(studio,brow_only,12)
    passed = passed and _bound(studio,"mouthsmileleft") < 0.01 and _bound(studio,"cheeksquintleft") < 0.01
    var combined: Dictionary = neutral.duplicate()
    combined.merge({"MouthSmile":0.55,"BrowLeftY":0.12,"BrowRightY":0.12,"EyeOpenLeft":0.85,"EyeOpenRight":0.85},true)
    _drive(studio,combined,12)
    passed = passed and _bound(studio,"mouthsmileleft") > 0.80 and _bound(studio,"mouthsmileright") > 0.80 and _bound(studio,"cheeksquintleft") > 0.65 and _bound(studio,"cheeksquintright") > 0.65
    print("Native combined smile L/R=",_bound(studio,"mouthsmileleft"),"/",_bound(studio,"mouthsmileright"))
    _drive(studio,neutral,16)
    var small_smile: Dictionary = neutral.duplicate()
    small_smile["MouthSmile"] = 0.30
    small_smile.erase("BrowLeftY")
    small_smile.erase("EyeOpenLeft")
    _drive(studio,small_smile,12)
    passed = passed and _bound(studio,"mouthsmileleft") > 0.35 and _bound(studio,"mouthsmileright") > 0.35 and _bound(studio,"cheeksquintleft") > 0.30 and _bound(studio,"cheeksquintright") > 0.30
    print("Native small smile without optional channels L/R=",_bound(studio,"mouthsmileleft"),"/",_bound(studio,"mouthsmileright"))
    _drive(studio,neutral,24)
    passed = passed and _bound(studio,"mouthsmileleft") < 0.01 and _bound(studio,"mouthsmileright") < 0.01 and _bound(studio,"cheeksquintleft") < 0.01 and _bound(studio,"cheeksquintright") < 0.01
    # Modest speech input, not only a near-maximum jaw pose, must reach real morphs.
    var speech: Dictionary = neutral.duplicate()
    t.mouth_gain = 1.0
    t.vowel_amount = 0.20
    speech.merge({"MouthOpen":0.20,"VoiceA":0.0,"VoiceI":0.0,"VoiceU":1.0,"VoiceE":0.0,"VoiceO":0.0,"VoiceVolume":0.15,"VoiceSilence":0.0},true)
    _drive(studio,speech,12)
    passed = passed and _bound(studio,"jawopen") > 0.35 and _bound(studio,"mouthpucker") > 0.30
    print("Native modest speech: jaw=",_bound(studio,"jawopen")," U=",_bound(studio,"mouthpucker"))
    speech["VoiceU"] = 0.0
    speech["VoiceI"] = 1.0
    _drive(studio,speech,12)
    passed = passed and _bound(studio,"mouthstretchleft") > 0.25 and _bound(studio,"mouthstretchright") > 0.25 and _bound(studio,"mouthpucker") < 0.01
    speech["MouthOpen"] = 0.0
    _drive(studio,speech,18)
    passed = passed and _bound(studio,"jawopen") < 0.01 and _bound(studio,"mouthstretchleft") < 0.01
    # Exercise standard VTS inputs through the real API response handler and model bindings.
    var articulation: Dictionary = neutral.duplicate()
    articulation.merge({"MouthOpen":0.55,"MouthX":0.80,"VoiceA":0.0,"VoiceI":0.0,"VoiceU":1.0,"VoiceE":0.0,"VoiceO":0.0,"VoiceVolume":0.15,"VoiceSilence":0.0,"FaceAngleX":28.0,"FaceAngleY":-12.0,"FaceAngleZ":24.0},true)
    _drive_vts(studio,articulation,24)
    var right: float = _bound(studio,"jawright")
    var forward: float = _bound(studio,"jawforward")
    passed = passed and right > 0.10 and _bound(studio,"jawleft") < 0.01 and forward > 0.05 and _bound(studio,"mouthpucker") > 0.30
    articulation["MouthX"] = -0.80
    _drive_vts(studio,articulation,16)
    passed = passed and _bound(studio,"jawleft") > 0.10 and _bound(studio,"jawright") < 0.01
    print("Native VTS jaw coupling: right=",right," left=",_bound(studio,"jawleft")," forward=",forward)
    var shoulder_max: float = 0.0
    var shoulder_min: float = 1.0
    for key in studio.shoulder_bindings:
        var entry: Dictionary = studio.shoulder_bindings[key]
        var garment: MeshInstance3D = entry["mesh"]
        var value: float = garment.get_blend_shape_value(int(entry["index"]))
        shoulder_max = maxf(shoulder_max,value)
        shoulder_min = minf(shoulder_min,value)
    var collar_count: int = 0
    var collar_angle: float = 0.0
    for entry in studio.bones:
        if str(entry["key"]).begins_with("ocnocollar"):
            var sk: Skeleton3D = entry["skeleton"]
            var rest: Quaternion = entry["rotation"]
            collar_count += 1
            collar_angle = maxf(collar_angle,rest.angle_to(sk.get_bone_pose_rotation(int(entry["index"]))))
    passed = passed and studio.shoulder_bindings.size()==2 and shoulder_max>0.30 and shoulder_max-shoulder_min>0.20 and collar_count==2 and collar_angle>0.025
    print("Native VTS garment: shoulder max/min=",shoulder_max,"/",shoulder_min," collar radians=",collar_angle)
    studio._set_diagnostic_effect("breath",false)
    studio._set_diagnostic_effect("shoulders",false)
    studio._set_diagnostic_effect("collar",false)
    studio._set_diagnostic_effect("face",false)
    _drive_vts(studio,articulation,12)
    var disabled_ok: bool = absf(studio.breath_applied) < 0.001 and _bound(studio,"jawopen") < 0.001
    for key in studio.shoulder_bindings:
        var entry: Dictionary = studio.shoulder_bindings[key]
        var garment: MeshInstance3D = entry["mesh"]
        disabled_ok = disabled_ok and absf(garment.get_blend_shape_value(int(entry["index"]))) < 0.001
    for entry in studio.bones:
        if str(entry["key"]).begins_with("ocnocollar") or str(entry["key"]).ends_with("clavicle052"):
            var sk: Skeleton3D = entry["skeleton"]
            var rest: Quaternion = entry["rotation"]
            disabled_ok = disabled_ok and rest.angle_to(sk.get_bone_pose_rotation(int(entry["index"]))) < 0.002
    passed = passed and disabled_ok
    studio._set_diagnostic_effect("breath",true)
    studio._set_diagnostic_effect("shoulders",true)
    studio._set_diagnostic_effect("collar",true)
    studio._set_diagnostic_effect("face",true)
    _drive_vts(studio,articulation,20)
    passed = passed and _bound(studio,"jawopen") > 0.2 and studio.secondary_position.length() > 0.1
    print("Native diagnostic motion isolation: ",disabled_ok)
    _drive_vts(studio,neutral,24)
    passed = passed and _bound(studio,"jawleft")<0.01 and _bound(studio,"jawright")<0.01 and _bound(studio,"jawforward")<0.01
    # Verify breathing actually returns to rest after switching it off.
    studio.breathing_enabled = false
    for i in range(40):
        studio._process(0.033)
    passed = passed and absf(studio.breath_applied) < 0.001
    t.stage = "off"
    for i in range(100):
        studio._process(0.033)
    passed = passed and studio.secondary_position.length()<0.015 and studio.collar_position_neg.length()<0.015 and studio.collar_position_pos.length()<0.015
    studio.free()
    loaded.free()
    if passed:
        print("OCNO_NATIVE_RECOVERY_PASS")
    else:
        printerr("Synthetic head/face/breath runtime check failed")
    quit(0 if passed else 1)
