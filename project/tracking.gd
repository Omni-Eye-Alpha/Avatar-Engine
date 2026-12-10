extends RefCounted
# Native read-only VTube Studio desktop API. No HTTP server or camera access.
const API = "VTubeStudioPublicAPI"
const PLUGIN = {"pluginName":"OcNo Avatar Engine", "pluginDeveloper":"Avatar Engine"}
const Discovery = preload("res://vts_discovery.gd")
var discovery = Discovery.new()
var smile_gate = preload("res://smile_gate.gd").new()
var anatomical_face: bool = true
var socket: WebSocketPeer
var status: String = "Disconnected"
var stage: String = "off"
var pending: Dictionary = {}
var sequence: int = 0
var deadline: int = 0
var next_poll: int = 0
var face_found: bool = false
var poll_face: Variant = null
var poll_values: Variant = null
var poll_values_received: bool = false
var raw: Dictionary = {}
var neutral: Dictionary = {}
var eye_seen: Dictionary = {}
var independent_brows: bool = false
const UPPER_KEYS = ["Brows", "BrowLeftY", "BrowRightY", "EyeOpenLeft", "EyeOpenRight"]
const LOWER_KEYS = ["MouthOpen", "MouthX", "CheekPuff"]
# Optional explicit capture bridge. Not provided by ordinary VTube Studio tracking.
const DETAIL_KEYS = ["OcNoSmileLeft","OcNoSmileRight","OcNoPressLeft","OcNoPressRight","OcNoSneerLeft","OcNoSneerRight","OcNoDimpleLeft","OcNoDimpleRight","OcNoRollUpper","OcNoRollLower"]
var detail_heartbeat: float = -1.0
var detail_seen_at: int = -100000
var upper_neutral: Dictionary = {}
var upper_frames: Array[Dictionary] = []
var last_frame: int = -100000
var pose: Dictionary = {}
var head: Vector3 = Vector3.ZERO
var head_target: Vector3 = Vector3.ZERO
var position: Vector3 = Vector3.ZERO
var position_target: Vector3 = Vector3.ZERO
var vowel_amount: float = 0.125
var mouth_gain: float = 1.43
var jaw_span: float = 0.14
var jaw_samples: Array[float] = []
var jaw_report_at: int = 0
var jaw_window_peak: float = 0.0
var jaw_window_floor: float = 0.0
var active_port: int = 8001
var host: String = "127.0.0.1"
var active_host: String = "127.0.0.1"
var retry_at: int = 0
var retry_count: int = 0
var desired: bool = false
var auth_key: String = ""

func _report(message: String) -> void:
    status = message
    print("VTS: ", message)

var failure: String = ""
var port: int = 8001
var token_cache = ConfigFile.new()
var using_cached_token: bool = false
var candidate_token: String = ""
var auth_recovery_used: bool = false

func _request_token() -> void:
    using_cached_token = false
    stage = "permission"
    _report("Approve OcNo Avatar Engine in VTube Studio")
    _send("AuthenticationTokenRequest", PLUGIN, 90000)

func _authenticate(token: String) -> void:
    candidate_token = token
    stage = "auth"
    _report("Authenticating with VTube Studio…")
    var credentials = PLUGIN.duplicate()
    credentials["authenticationToken"] = token
    _send("AuthenticationRequest", credentials, 10000)

func connect_vts() -> void:
    if stage != "off" and stage != "retry":
        return
    if stage == "off":
        retry_count = 0
    _open_connection()

func _open_connection() -> void:
    var saved_count = retry_count
    disconnect_vts()
    retry_count = saved_count
    active_port = port
    active_host = host.strip_edges()
    if active_host.is_empty() or (not active_host.is_valid_ip_address() and active_host != "localhost"):
        _report("Enter a VTube Studio IP address or localhost")
        return
    desired = true
    failure = ""
    stage = "discovering"
    discovery.start(active_host, active_port)
    _report(discovery.status)

func _accept_discovery() -> void:
    if discovery.selected == null:
        _fail(discovery.status, not discovery.disabled_seen or discovery.active_advertised)
        return
    active_host = discovery.selected_host
    active_port = discovery.selected_port
    socket = discovery.take_socket()
    auth_key = str(active_port) if active_host in ["127.0.0.1", "localhost", "::1"] or IP.get_local_addresses().has(active_host) else active_host + ":" + str(active_port)
    _report(discovery.status)
    _begin_auth(discovery.selected_data)

func _begin_auth(data: Dictionary) -> void:
    if data.get("active") != true:
        _fail("Enable Plugin API access in VTube Studio desktop")
        return
    if data.get("currentSessionAuthenticated") == true:
        stage = "live"
        retry_count = 0
        next_poll = 0
        _report("Connected · waiting for face")
        return
    token_cache = ConfigFile.new()
    token_cache.load("user://vts_auth.cfg")
    var cached = str(token_cache.get_value("auth", auth_key, ""))
    # Local VTS may move ports after restart. Reuse the last approved local token;
    # never reuse a local credential on an explicitly remote host.
    if cached.is_empty() and auth_key == str(active_port):
        cached = str(token_cache.get_value("auth", "local_last", ""))
        if cached.is_empty():
            cached = str(token_cache.get_value("auth", "8001", ""))
    if not cached.is_empty():
        using_cached_token = true
        _authenticate(cached)
    else:
        _request_token()

func _save_credential(token: String) -> void:
    token_cache.set_value("auth", auth_key, token)
    if auth_key == str(active_port):
        token_cache.set_value("auth", "local_last", token)
    if token_cache.save("user://vts_auth.cfg") != OK:
        push_warning("Could not save VTube Studio permission token")

func disconnect_vts() -> void:
    desired = false
    discovery.stop()
    retry_at = 0
    if socket != null:
        socket.close()
    socket = null
    stage = "off"
    candidate_token = ""
    auth_recovery_used = false
    using_cached_token = false
    pending.clear()
    raw.clear()
    neutral.clear()
    jaw_span = 0.14
    jaw_samples.clear()
    jaw_window_peak = 0.0
    jaw_window_floor = 0.0
    jaw_report_at = Time.get_ticks_msec()+5000
    detail_heartbeat = -1.0
    detail_seen_at = -100000
    smile_gate.begin_calibration()
    upper_neutral.clear()
    upper_frames.clear()
    eye_seen.clear()
    independent_brows = false
    last_frame = -100000
    face_found = false
    poll_face = null
    poll_values = null
    poll_values_received = false
    head_target = Vector3.ZERO
    position_target = Vector3.ZERO
    status = "Disconnected"

func _fail(message: String, transient: bool = false) -> void:
    var retry = transient and desired
    disconnect_vts()
    failure = message
    if retry:
        desired = true
        retry_count += 1
        var delay = mini(30, 2 * retry_count)
        retry_at = Time.get_ticks_msec() + delay * 1000
        stage = "retry"
        _report(message + " · retry in " + str(delay) + "s")
    else:
        _report(message)

func _send(kind: String, data: Dictionary = {}, timeout: int = 3000) -> void:
    if socket == null or socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
        _fail("VTube Studio connection closed", stage != "permission")
        return
    sequence += 1
    var id = "ocno-native-" + str(sequence)
    pending[id] = {"type":kind.replace("Request", "Response"), "deadline":Time.get_ticks_msec()+timeout}
    var message = {"apiName":API,"apiVersion":"1.0","requestID":id,"messageType":kind,"data":data}
    if socket.send_text(JSON.stringify(message)) != OK:
        _fail("VTube Studio send failed", stage in ["live", "api", "auth"])

func _receive(msg: Dictionary) -> void:
    if msg.get("apiName") != API or msg.get("apiVersion") != "1.0":
        return
    var id = str(msg.get("requestID", ""))
    if not pending.has(id):
        return
    var kind = str(msg.get("messageType", ""))
    if kind != pending[id]["type"] and kind != "APIError":
        return
    pending.erase(id)
    var data = msg.get("data", {})
    if not data is Dictionary:
        _fail("Invalid VTube Studio response")
        return
    match kind:
        "APIError":
            if int(data.get("errorID",0)) == 51:
                _fail("VTube Studio already has an authorization window open (51). Close or resolve that prompt, then click Connect once. No duplicate request sent.")
                return
            # Only an explicit invalid-token response triggers a new permission request.
            # Unrelated API errors must never open another authorization popup.
            _fail("VTube Studio API error " + str(data.get("errorID", "unknown")) + ": " + str(data.get("message", "")))
        "APIStateResponse":
            _begin_auth(data)
        "AuthenticationTokenResponse":
            var token = data.get("authenticationToken", "")
            if not token is String or token.length() == 0 or token.length() > 128:
                _fail("Invalid authentication token")
                return
            # VTS grants the reusable credential in this response, not the later session response.
            # Persist immediately so a dropped connection cannot discard an approved token.
            _save_credential(token)
            _authenticate(token)
        "AuthenticationResponse":
            if data.get("authenticated") != true:
                if using_cached_token and not auth_recovery_used:
                    auth_recovery_used = true
                    if token_cache.has_section_key("auth", auth_key):
                        token_cache.erase_section_key("auth", auth_key)
                    if auth_key == str(active_port) and token_cache.get_value("auth", "local_last", "") == candidate_token:
                        token_cache.erase_section_key("auth", "local_last")
                    if auth_key == str(active_port) and token_cache.get_value("auth", "8001", "") == candidate_token:
                        token_cache.erase_section_key("auth", "8001")
                    token_cache.save("user://vts_auth.cfg")
                    _request_token()
                    return
                _fail("VTube Studio authorization refused: " + str(data.get("reason", "token rejected")))
                return
            _save_credential(candidate_token)
            using_cached_token = false
            stage = "live"
            retry_count = 0
            status = "Connected · waiting for face"
            next_poll = 0
        "FaceFoundResponse":
            poll_face = data.get("found") == true
            _finish_poll()
        "InputParameterListResponse":
            poll_values = _with_detail(data.get("defaultParameters", []),data.get("customParameters", []))
            poll_values_received = true
            _finish_poll()

# Read-only bridge: named normalized custom coefficients plus changing heartbeat.
# Expired or absent data is never carried forward from an earlier packet.
func _with_detail(defaults: Variant, custom: Variant) -> Variant:
    if not defaults is Array or not custom is Array or custom.size() > 1024:
        return defaults
    var values: Dictionary = {}
    for item in custom:
        if not item is Dictionary or not item.get("name") is String:
            continue
        var k: String = item["name"]
        if k != "OcNoFaceHeartbeat" and not DETAIL_KEYS.has(k):
            continue
        var v = item.get("value")
        if (v is float or v is int) and is_finite(float(v)) and float(v) >= 0.0 and float(v) <= 1.0:
            values[k] = float(v)
    if not values.has("OcNoFaceHeartbeat"):
        detail_seen_at = -100000
        return defaults
    var heartbeat: float = values["OcNoFaceHeartbeat"]
    if heartbeat != detail_heartbeat:
        detail_heartbeat = heartbeat
        detail_seen_at = Time.get_ticks_msec()
    if Time.get_ticks_msec()-detail_seen_at >= 250:
        return defaults
    var merged: Array = defaults.duplicate()
    for k in DETAIL_KEYS:
        if values.has(k):
            merged.append({"name":k,"value":values[k]})
    return merged

func _finish_poll() -> void:
    if poll_face == null or not poll_values_received:
        return
    face_found = bool(poll_face)
    if face_found:
        _ingest(poll_values)
        # Schedule from request dispatch, not response completion. Keep one pair in flight.
    else:
        smile_gate.interrupt()
        status = "Connected · waiting for tracked face"
        next_poll = Time.get_ticks_msec()+100
    poll_face = null
    poll_values = null
    poll_values_received = false

func _ingest(values: Variant) -> void:
    if not values is Array or values.size() > 1024:
        smile_gate.interrupt()
        last_frame = -100000
        return
    var p: Dictionary = {}
    for v in values:
        if v is Dictionary and v.get("name") is String:
            var x = v.get("value")
            if (x is float or x is int) and is_finite(float(x)):
                p[v["name"]] = clampf(float(x), -1000.0, 1000.0)
    var missing: Array[String] = []
    for k in ["FaceAngleX","FaceAngleY","FaceAngleZ","MouthOpen","MouthSmile"]:
        if not p.has(k):
            missing.append(k)
    if not missing.is_empty():
        smile_gate.interrupt()
        last_frame = -100000
        status = "API connected · missing face inputs: " + ", ".join(missing)
        return
    # The combined brow input is optional on some tracking configurations.
    if not p.has("Brows") and p.has("BrowLeftY") and p.has("BrowRightY"):
        p["Brows"] = (float(p["BrowLeftY"]) + float(p["BrowRightY"])) * 0.5
    raw = p
    for k in ["EyeOpenLeft", "EyeOpenRight"]:
        if p.has(k) and p[k] > 0.08:
            eye_seen[k] = true
            if not neutral.has(k):
                neutral[k] = p[k]
    if p.has("BrowLeftY") and p.has("BrowRightY") and absf(p["BrowLeftY"]-p["BrowRightY"]) > 0.05:
        independent_brows = true
    if neutral.is_empty() or not neutral.has("MouthOpen"):
        recenter()
    if not smile_gate.ready:
        # Match the same rolling window used for stable MouthSmile calibration.
        if smile_gate.samples.is_empty():
            upper_frames.clear()
        var upper_frame: Dictionary = {}
        for k in UPPER_KEYS + LOWER_KEYS + DETAIL_KEYS:
            if p.has(k):
                upper_frame[k] = p[k]
        upper_frames.append(upper_frame)
        if upper_frames.size() > smile_gate.CALIBRATION_SAMPLES:
            upper_frames.pop_front()
    var upper: Vector2 = _upper_activity(p)
    # Optional brow/eye channels must never prevent valid mouth evidence.
    smile_gate.sample(float(p["MouthSmile"]),upper.x,upper.y,_bilateral_cheek_support(p))
    if smile_gate.ready and not upper_frames.is_empty():
        for k in UPPER_KEYS:
            var observations: Array[float] = []
            for frame in upper_frames:
                if frame.has(k):
                    observations.append(float(frame[k]))
            if observations.size() == upper_frames.size():
                var span: float = float(observations.max())-float(observations.min())
                var limit: float = 0.18 if k.begins_with("EyeOpen") else 0.09
                if span > limit:
                    # An unstable optional channel is not a reason to reset mouth calibration.
                    continue
                upper_neutral[k] = smile_gate._median(observations)
        if smile_gate.ready and anatomical_face:
            var lower_centers: Dictionary = {}
            for k in LOWER_KEYS + DETAIL_KEYS:
                var readings: Array[float] = []
                for frame in upper_frames:
                    if frame.has(k):
                        readings.append(float(frame[k]))
                if readings.size() == upper_frames.size():
                    if float(readings.max())-float(readings.min()) <= 0.10 and (not DETAIL_KEYS.has(k) or float(readings.max()) <= 0.25):
                        lower_centers[k] = smile_gate._median(readings)
            if smile_gate.ready:
                for k in lower_centers:
                    # Mouth neutral belongs to recenter, not smile calibration.
                    if k != "MouthOpen":
                        neutral[k] = lower_centers[k]
        if smile_gate.ready:
            # Align the existing eye/brow rendering neutral to the same stable window.
            for k in upper_neutral:
                neutral[k] = upper_neutral[k]
        upper_frames.clear()
    _observe_jaw_range()
    last_frame = Time.get_ticks_msec()
    status = "Tracking active · VTube Studio" if smile_gate.ready else "Face active · calibrating smile"

func _upper_activity(p: Dictionary) -> Vector2:
    var activity: Vector2 = Vector2.ZERO
    for k in UPPER_KEYS:
        if not p.has(k):
            continue
        var center: float = float(upper_neutral.get(k,neutral.get(k,p[k])))
        var change: float = maxf(0.0,float(p[k])-center)
        if k.begins_with("EyeOpen"):
            activity.y = maxf(activity.y,change)
        else:
            activity.x = maxf(activity.x,change)
    return activity

# Require two valid partly narrowed eyes. Missing input, unilateral winks,
# full blinks, and widened eyes cannot corroborate mouth evidence.
func _bilateral_cheek_support(p: Dictionary) -> bool:
    for k in ["EyeOpenLeft","EyeOpenRight"]:
        if not p.has(k) or not upper_neutral.has(k):
            return false
        var rest: float = float(upper_neutral[k])
        if rest < 0.15:
            return false
        var closure: float = (rest-float(p[k]))/rest
        if closure < 0.15 or closure > 0.62:
            return false
    return true

func calibrate_smile() -> void:
    if stage != "live" or not face_found or Time.get_ticks_msec()-last_frame >= 250:
        smile_gate.fit_note = "Connect tracking first"
        return
    smile_gate.begin_fit()

func calibrate_isolation() -> void:
    if stage != "live" or not face_found or Time.get_ticks_msec()-last_frame >= 250:
        smile_gate.isolation_note = "Connect tracking first"
        return
    smile_gate.begin_isolation()

func recenter() -> void:
    jaw_span = 0.14
    jaw_samples.clear()
    jaw_window_peak = 0.0
    jaw_window_floor = 0.0
    jaw_report_at = Time.get_ticks_msec()+5000
    smile_gate.begin_calibration()
    upper_neutral.clear()
    upper_frames.clear()
    if not raw.is_empty():
        neutral = raw.duplicate()
        head_target = Vector3.ZERO
        position_target = Vector3.ZERO

func _unit(v: float) -> float:
    return clampf(v, 0.0, 1.0)

func _delta(k: String) -> float:
    if not raw.has(k) or not neutral.has(k):
        return 0.0
    return float(raw[k])-float(neutral[k])

func _solve() -> Dictionary:
    # Native migration of neutral-relative tracking, not a byte-identical port of the 049 solver.
    var result: Dictionary = {}
    var jaw: float = _motion_speech_jaw(_delta("MouthOpen"),float(neutral.get("MouthOpen",0.0)),mouth_gain)
    result["jawopen"] = jaw
    var smile_delta: float = clampf(float(raw.get("MouthSmile",0.0)),-1.0,1.0)-smile_gate.baseline if smile_gate.ready else 0.0
    var smile: float = smile_gate.weight if smile_gate.ready else 0.0
    var frown = 0.0
    if smile_gate.ready and not smile_gate.upper_active and not smile_gate.isolation_running and float(raw.get("MouthSmile",0)) < -0.035 and smile_delta < -0.035:
        frown = 0.65*pow(_unit((-smile_delta-0.035)/0.50), 0.9)
    var brow = _delta("Brows")
    var l_brow = _delta("BrowLeftY") if independent_brows and raw.has("BrowLeftY") else brow
    var r_brow = _delta("BrowRightY") if independent_brows and raw.has("BrowRightY") else brow
    if anatomical_face:
        # Use independently calibrated channels even for subtle unilateral movement.
        l_brow = _delta("BrowLeftY") if raw.has("BrowLeftY") and neutral.has("BrowLeftY") else brow
        r_brow = _delta("BrowRightY") if raw.has("BrowRightY") and neutral.has("BrowRightY") else brow
    for side in ["left", "right"]:
        var cap = side.capitalize()
        var d = l_brow if side == "left" else r_brow
        var b = signf(d)*pow(_unit((absf(d)-0.004)/0.69), 0.65)
        result["browouterup"+side] = maxf(0,b)
        result["browdown"+side] = maxf(0,-b)
        result["mouthsmile"+side] = smile
        result["mouthfrown"+side] = frown
        result["cheeksquint"+side] = _motion_cheek_lift(smile,jaw,frown)
        result["mouthlowerdown"+side] = minf(0.62, (0.53*jaw+0.06*smile)*1.35)
        result["mouthupperup"+side] = minf(0.38, (0.24*jaw+0.10*smile)*1.35)
        result["mouthstretch"+side] = minf(0.32, (0.17*jaw+0.15*smile)*1.35)
        var eye_key = "EyeOpen"+cap
        if eye_seen.has(eye_key) and raw.has(eye_key) and neutral.has(eye_key):
            var x = clampf(float(raw[eye_key])/2.0, 0, 1)
            var n = clampf(float(neutral[eye_key])/2.0, 0, 1)
            var relative = smoothstep(0.0, 1.0, _unit((0.82-_unit(x/maxf(0.075,n)))/0.72))
            var absolute = smoothstep(0.0, 1.0, _unit((0.14-x)/0.115))
            var blink = 1.0 if x <= 0.025 and n >= 0.075 else relative*absolute
            result["eyeblink"+side] = blink
            result["eyewide"+side] = pow(_unit((x-n-0.002)/0.138), 0.65)*(1.0-blink)
            var lid: Dictionary = _motion_eyelid(float(raw[eye_key]),float(neutral[eye_key]))
            result["cheeksquint"+side] = maxf(float(result["cheeksquint"+side]),_motion_squint_cheek(float(lid["squint"]),float(lid["blink"])))
            if anatomical_face:
                result["eyeblink"+side] = lid["blink"]
                result["eyesquint"+side] = lid["squint"]
                result["eyewide"+side] = lid["wide"]
    result["browinnerup"] = minf(result["browouterupleft"],result["browouterupright"])*0.85
    if raw.has("MouthX"):
        var x = clampf(_delta("MouthX")*mouth_gain,-1,1)
        result["mouthleft"] = maxf(0,-x)*0.65
        result["mouthright"] = maxf(0,x)*0.65
        if anatomical_face:
            var shift: float = _motion_mouth_shift(_delta("MouthX"),mouth_gain)
            result["mouthleft"] = maxf(0,-shift)
            result["mouthright"] = maxf(0,shift)
    if raw.has("CheekPuff") and neutral.has("CheekPuff"):
        result["cheekpuff"] = _motion_cheek_puff(_delta("CheekPuff"),jaw,smile)
    _voice(result)
    if anatomical_face:
        _refine_oral(result,jaw,smile,frown)
        # VTS MouthX measures the lips, not the mandible. Recruit a small
        # compatible jaw component only for an open, shifted mouth. Voice
        # rounding supplies a similarly bounded forward articulation estimate.
        var lateral: float = float(result.get("mouthright",0.0))-float(result.get("mouthleft",0.0))
        var rounding: float = float(result.get("mouthpucker",0.0))+float(result.get("mouthfunnel",0.0))
        var coupled: Dictionary = _motion_jaw_coupling(jaw,lateral,rounding,smile)
        result["jawleft"] = coupled["left"]
        result["jawright"] = coupled["right"]
        result["jawforward"] = coupled["forward"]
    for side in ["left","right"]:
        result["correctsmilejaw"+side] = float(result["mouthsmile"+side])*float(result["jawopen"])
        result["correctbrowraise"+side] = float(result["browinnerup"])*float(result["browouterup"+side])
    result["correctbrowpinch"] = float(result["browdownleft"])*float(result["browdownright"])
    result["correctglabella"] = result["correctbrowpinch"]
    result["correctforeheadraise"] = pow(maxf(result["browinnerup"],minf(result["browouterupleft"],result["browouterupright"])),1.5)
    return result

func _detail_available(k: String) -> bool:
    return smile_gate.ready and Time.get_ticks_msec()-detail_seen_at < 250 and raw.has(k) and neutral.has(k)

func _refine_oral(out: Dictionary, jaw: float, smile: float, frown: float) -> void:
    # _voice supplies the existing audio shapes. Only its added spread is used,
    # not the legacy jaw-driven stretch already in the result.
    var speech_spread: float = float(out.get("speechspread125",0.0))
    out.erase("speechspread125")
    var pucker: float = float(out.get("mouthpucker",0.0))
    var funnel: float = float(out.get("mouthfunnel",0.0))
    var motion: Dictionary = _motion_oral(jaw,smile,frown,pucker,funnel,speech_spread)
    out["mouthpucker"] = motion["pucker"]
    out["mouthfunnel"] = motion["funnel"]
    out["correctlipseal"] = motion["seal"]
    var detail_smile: bool = _detail_available("OcNoSmileLeft") and _detail_available("OcNoSmileRight")
    for side in ["left","right"]:
        var cap: String = side.capitalize()
        var other: String = "Right" if side == "left" else "Left"
        var side_smile: float = smile
        if detail_smile:
            side_smile = _motion_smile_side(smile,maxf(0.0,_delta("OcNoSmile"+cap)),maxf(0.0,_delta("OcNoSmile"+other)))
        out["mouthsmile"+side] = side_smile
        out["cheeksquint"+side] = maxf(_motion_cheek_lift(side_smile,jaw,frown),_motion_squint_cheek(float(out.get("eyesquint"+side,0.0)),float(out.get("eyeblink"+side,0.0))))
        out["mouthstretch"+side] = motion["stretch"]
        out["mouthlowerdown"+side] = motion["lower"]
        out["mouthupperup"+side] = motion["upper"]
        var press_key: String = "OcNoPress"+cap
        var sneer_key: String = "OcNoSneer"+cap
        var dimple_key: String = "OcNoDimple"+cap
        if _detail_available(press_key):
            out["mouthpress"+side] = _motion_measured(_delta(press_key),0.55)*(1.0-jaw)*(1.0-side_smile)*(1.0-float(motion["pucker"]))
        if _detail_available(sneer_key):
            out["nosesneer"+side] = _motion_measured(_delta(sneer_key),0.65)*(1.0-0.65*side_smile)
        if _detail_available(dimple_key):
            out["mouthdimple"+side] = _motion_measured(_delta(dimple_key),0.45)*(1.0-side_smile)*(1.0-jaw)
    for side in ["Upper","Lower"]:
        var roll_key: String = "OcNoRoll"+side
        if _detail_available(roll_key):
            out["mouthroll"+side.to_lower()] = _motion_measured(_delta(roll_key),0.45)*(1.0-jaw)*(1.0-smile)*(1.0-float(motion["pucker"]))
    # The horizontal mouth shift is measured, but must not compete at full
    # strength with rounding or a very wide jaw.
    var shift_room: float = (1.0-0.75*clampf(float(motion["pucker"])+float(motion["funnel"]),0.0,1.0))*(1.0-0.50*jaw)
    for k in ["mouthleft","mouthright"]:
        if out.has(k):
            out[k] = float(out[k])*shift_room

func _voice(out: Dictionary) -> void:
    var v: Array[float] = []
    for k in ["VoiceA","VoiceI","VoiceU","VoiceE","VoiceO"]:
        if not raw.has(k):
            return
        v.append(_unit(float(raw[k])))
    if not raw.has("VoiceSilence") or not raw.has("VoiceVolume"):
        return
    var floor_value = float(v.min())
    var span = float(v.max())-floor_value
    if span < 0.05 or float(raw["VoiceVolume"]) < 0.015:
        return
    var sum = 0.0
    for i in range(5):
        v[i] = pow(_unit((v[i]-floor_value)/span),1.65)
        sum += v[i]
    if sum <= 0.001:
        return
    var amount: float = _motion_vowel_strength(vowel_amount,float(raw["VoiceVolume"]),float(raw["VoiceSilence"]))
    for i in range(5):
        v[i] /= sum
    out["mouthpucker"] = amount*(v[2]+0.04*v[4])
    out["mouthfunnel"] = amount*0.96*v[4]
    if anatomical_face:
        out["speechspread125"] = amount*(0.12*v[0]+v[1]+0.66*v[3])
    else:
        for side in ["left","right"]:
            var k = "mouthstretch"+side
            out[k] = lerpf(float(out.get(k,0)),0.12*v[0]+v[1]+0.66*v[3],amount)

func tick(dt: float) -> void:
    var now = Time.get_ticks_msec()
    if stage == "retry" and desired and now >= retry_at:
        _open_connection()
    if stage == "discovering":
        discovery.tick()
        if discovery.done:
            _accept_discovery()
    if socket != null:
        socket.poll()
        var state = socket.get_ready_state()
        if state == WebSocketPeer.STATE_OPEN:
            var count = 0
            while socket != null and socket.get_available_packet_count() > 0 and count < 32:
                var bytes = socket.get_packet()
                count += 1
                if bytes.size() <= 262144:
                    var msg = JSON.parse_string(bytes.get_string_from_utf8())
                    if msg is Dictionary:
                        _receive(msg)
            for id in pending.keys():
                if now > int(pending[id]["deadline"]):
                    _fail("VTube Studio request timed out: " + str(pending[id]["type"]), stage in ["live", "api", "auth"])
                    break
            if stage == "live" and pending.is_empty() and now >= next_poll:
                next_poll = now+33
                _send("FaceFoundRequest")
                if stage == "live":
                    _send("InputParameterListRequest")
        elif state == WebSocketPeer.STATE_CLOSED:
            var previous_stage = stage
            var detail = str(socket.get_close_code()) if state == WebSocketPeer.STATE_CLOSED else "timeout"
            _fail("VTS " + previous_stage + " at " + active_host + ":" + str(active_port) + " · " + detail, previous_stage in ["opening", "api", "auth", "live"])
    var fresh = stage == "live" and face_found and now-last_frame < 250 and not neutral.is_empty()
    var head_fresh = stage == "live" and now-last_frame < 900 and not neutral.is_empty()
    if not fresh:
        smile_gate.interrupt()
    # The smile gate controls only smile-dependent motion, never the entire face.
    var target = _solve() if fresh else {}
    if head_fresh:
        head_target = Vector3(deg_to_rad(clampf(-_delta("FaceAngleY")*1.12,-50,50)),deg_to_rad(clampf(_delta("FaceAngleX")*1.12,-70,70)),deg_to_rad(clampf(_delta("FaceAngleZ")*1.10,-45,45)))
        position_target = Vector3(clampf(_delta("FacePositionX")*0.125,-1,1),clampf(_delta("FacePositionY")*0.125,-1,1),clampf(_delta("FacePositionZ")*0.125,-1,1))
    else:
        head_target = Vector3.ZERO
        position_target = Vector3.ZERO
    var blend = 1.0-exp(-minf(dt,0.15)/0.065)
    # Separate motion response from facial smoothing. Faster following, gentle loss recovery.
    var head_tau: float = 0.035 if head_fresh else 0.12
    var position_tau: float = 0.09 if head_fresh else 0.20
    head = head.lerp(head_target,1.0-exp(-minf(dt,0.15)/head_tau))
    position = position.lerp(position_target,1.0-exp(-minf(dt,0.15)/position_tau))
    for k in target:
        if not pose.has(k):
            pose[k] = 0.0
    for k in pose.keys():
        var mouth_key: String = str(k)
        var mouth_blend = 1.0-exp(-minf(dt,0.15)/0.038)
        var is_mouth = mouth_key.begins_with("mouth") or mouth_key.begins_with("jaw") or mouth_key.begins_with("correctsmile") or mouth_key == "correctlipseal"
        var action_blend: float = mouth_blend if is_mouth else blend
        if mouth_key.begins_with("cheeksquint"):
            action_blend = mouth_blend
        if anatomical_face and mouth_key.begins_with("eye"):
            var tau: float = 0.025 if float(target.get(k,0)) > float(pose[k]) else 0.045
            action_blend = 1.0-exp(-minf(dt,0.15)/tau)
        if anatomical_face and is_mouth:
            var mouth_tau: float = 0.010 if float(target.get(k,0)) > float(pose[k]) else 0.018
            action_blend = 1.0-exp(-minf(dt,0.15)/mouth_tau)
            if mouth_key.begins_with("mouthsmile") or mouth_key.begins_with("correctsmile"):
                action_blend = mouth_blend
        pose[k] = lerpf(float(pose[k]),float(target.get(k,0)),action_blend)
        if anatomical_face and float(target.get(k,0)) == 0.0 and absf(float(pose[k])) < 0.001:
            pose[k] = 0.0
        if (mouth_key.begins_with("mouthsmile") or mouth_key.begins_with("correctsmile")) and float(target.get(k,0)) == 0.0 and absf(float(pose[k])) < 0.001:
            pose[k] = 0.0

    if anatomical_face:
        # Bound the corrective against the *rendered* jaw, including after
        # tracking loss or rapid vowel transitions. No residual lip closure.
        if pose.has("correctlipseal"):
            pose["correctlipseal"] = minf(float(pose["correctlipseal"]),1.10*float(pose.get("jawopen",0.0)))
        for side in ["left","right"]:
            var blink: float = float(pose.get("eyeblink"+side,0.0))
            if pose.has("eyewide"+side):
                pose["eyewide"+side] = minf(float(pose["eyewide"+side]),1.0-blink)
            if pose.has("eyesquint"+side):
                pose["eyesquint"+side] = minf(float(pose["eyesquint"+side]),0.85*(1.0-blink))

# BEGIN_LOCAL_FACE_FORMULAS
func _motion_unit(x: float) -> float:
    return clampf(x, 0.0, 1.0)

func _motion_ease(x: float) -> float:
    var u: float = _motion_unit(x)
    return u*u*(3.0-2.0*u)

func _motion_eyelid(current: float, rest: float) -> Dictionary:
    var x: float = clampf(current, 0.0, 2.0)
    var n: float = clampf(rest, 0.0, 2.0)
    if n < 0.15:
        return {"blink":0.0,"squint":0.0,"wide":0.0}
    var closure: float = _motion_unit((n-x)/n)
    var blink: float = _motion_ease((closure-0.10)/0.80)
    if x <= 0.05:
        blink = 1.0
    # A small extra lower-lid compression at partial closure, not a second full blink.
    var squint: float = minf(0.28, 0.85*closure*(1.0-blink)) if closure > 0.10 else 0.0
    var wide: float = pow(_motion_unit((x-n-0.035)/0.276),0.75)*(1.0-blink)
    return {"blink":blink,"squint":squint,"wide":wide}

func _motion_cheek_lift(smile: float, jaw: float, frown: float) -> float:
    # A jaw opening alone does not justify activation of the cheek-raising target.
    return minf(0.96, (1.15*pow(_motion_unit(smile),0.8)+0.10*jaw*smile)*(1.0-0.65*frown))

func _motion_squint_cheek(squint: float, blink: float) -> float:
    # Partial eye compression recruits the cheek without manufacturing a smile.
    # Fully closed eyes do not activate this contribution.
    return minf(0.42,1.65*_motion_unit(squint)*(1.0-_motion_unit(blink)))

func _motion_cheek_puff(change: float, jaw: float, smile: float) -> float:
    # Only an explicit calibrated CheekPuff channel can activate this shape.
    return 0.75*_motion_ease((change-0.06)/0.64)*(1.0-_motion_unit(jaw))*(1.0-_motion_unit(smile))

func _motion_mouth_shift(change: float, gain: float) -> float:
    var magnitude: float = _motion_unit((absf(change)-0.025)*gain)
    return signf(change)*magnitude*0.65

# Adapt only to real positive camera excursions, never silence or audio.
# Bounded span and dead zone avoid promoting neutral noise to speech.
func _observe_jaw_range() -> void:
    var excursion: float = _delta("MouthOpen")
    jaw_window_peak = maxf(jaw_window_peak,excursion)
    jaw_window_floor = minf(jaw_window_floor,excursion)
    if Time.get_ticks_msec() >= jaw_report_at:
        jaw_report_at = Time.get_ticks_msec()+5000
        print("Mouth calibration: neutral=%.3f delta_range=[%.3f,%.3f] span=%.3f gain=%.2f peak_pose=%.3f" % [float(neutral.get("MouthOpen",0.0)),jaw_window_floor,jaw_window_peak,jaw_span,mouth_gain,_motion_speech_jaw(jaw_window_peak,0.0,mouth_gain)])
        jaw_window_peak = 0.0
        jaw_window_floor = 0.0
    if excursion < 0.012 or excursion > 1.5:
        return
    jaw_samples.append(excursion)
    if jaw_samples.size() > 120:
        jaw_samples.pop_front()
    if jaw_samples.size() < 8:
        return
    var sorted_samples: Array[float] = jaw_samples.duplicate()
    sorted_samples.sort()
    var index: int = int(floor(float(sorted_samples.size()-1)*0.90))
    var target: float = clampf(sorted_samples[index]*1.15,0.055,0.45)
    jaw_span = lerpf(jaw_span,target,0.12 if target < jaw_span else 0.035)

func _motion_speech_jaw(change: float, rest: float, gain: float) -> float:
    var travel: float = clampf(jaw_span,0.055,0.45)
    var normalized: float = _motion_unit((change-0.006)/travel)
    return _motion_unit(clampf(gain,0.5,2.0)*pow(normalized,0.70))

func _motion_vowel_strength(amount: float, volume: float, silence: float) -> float:
    return pow(_motion_unit(amount),0.65)*pow(_motion_unit((volume-0.015)/0.10)*_motion_unit(1.0-silence),0.5)

# Enhanced lower-face solver. Camera jaw remains authoritative; audio only shapes a
# visibly active mouth. Rounded and spread shapes share a finite motion budget.
func _motion_oral(jaw: float, smile: float, frown: float, pucker: float, funnel: float, speech_spread: float) -> Dictionary:
    var j: float = _motion_unit(jaw)
    var s: float = _motion_unit(smile)
    var f: float = _motion_unit(frown)
    var aperture: float = _motion_ease(j/0.12)
    var room: float = (1.0-0.75*s)*(1.0-0.60*f)
    var budget: float = maxf(1.0,_motion_unit(pucker)+_motion_unit(funnel))
    var p: float = _motion_unit(pucker)*aperture*room/budget
    var o: float = _motion_unit(funnel)*aperture*room/budget
    var roundness: float = _motion_unit(p+o)
    var spread: float = minf(0.36, (0.075*j+0.2025*s+0.85*_motion_unit(speech_spread)*aperture)*(1.0-0.85*roundness)*(1.0-0.5*f))
    var lower: float = minf(0.55, (0.20*j+0.081*s)*(1.0-0.72*roundness))
    var upper: float = minf(0.32, (0.12*j+0.135*s)*(1.0-0.70*roundness))
    # Existing corrective closes the inner lip seam, not the jaw. Only use it
    # in the small-aperture range, with weight bounded relative to jaw opening.
    var seal: float = minf(0.025,0.18*j*(1.0-_motion_ease(j/0.20)))*(1.0-0.90*s)*(1.0-0.90*roundness)*(1.0-0.75*f)
    return {"pucker":p,"funnel":o,"stretch":spread,"lower":lower,"upper":upper,"seal":seal}

# Two measured independent smile channels can distribute, but never activate,
# the existing gated smile. No MouthX or brow heuristic is used for smirking.
func _motion_smile_side(gated: float, side: float, other: float) -> float:
    var peak: float = maxf(side,other)
    return _motion_unit(gated)*_motion_unit(side/maxf(peak,0.06)) if peak > 0.06 else _motion_unit(gated)

func _motion_measured(change: float, cap: float) -> float:
    return _motion_unit(cap)*_motion_ease((change-0.035)/0.70)
# Conservative secondary articulation, not independently measured jaw direction.
func _motion_jaw_coupling(jaw: float, lateral: float, rounding: float, smile: float) -> Dictionary:
    var aperture: float = _motion_ease((jaw-0.05)/0.30)
    var room: float = aperture*(1.0-0.80*_motion_unit(smile))
    var shift: float = clampf(lateral,-0.65,0.65)*room*0.48
    var forward: float = 0.27*_motion_unit(rounding)*room*(1.0-0.50*absf(shift)/0.312)
    return {"left":maxf(0.0,-shift),"right":maxf(0.0,shift),"forward":forward}
# END_LOCAL_FACE_FORMULAS
