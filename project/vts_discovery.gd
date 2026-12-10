extends RefCounted
# In-process, read-only VTube Studio discovery. Never sends credentials.
const API = "VTubeStudioPublicAPI"
const REQUEST_ID = "ocno-discover"
var udp: PacketPeerUDP
var peers: Array[Dictionary] = []
var seen: Dictionary = {}
var local_ips: PackedStringArray = []
var until: int = 0
var disabled_seen: bool = false
var active_advertised: bool = false
var done: bool = false
var selected: WebSocketPeer
var selected_host: String = ""
var selected_port: int = 0
var selected_data: Dictionary = {}
var status: String = ""

func start(host: String, port: int) -> void:
    stop()
    done = false
    disabled_seen = false
    active_advertised = false
    selected_host = ""
    selected_port = 0
    selected_data = {}
    local_ips = IP.get_local_addresses()
    until = Time.get_ticks_msec() + 5500
    status = "Finding VTube Studio…"
    _add(host, port)
    if host in ["127.0.0.1", "localhost", "::1"]:
        # Bounded scan of the default and common alternate ports; no LAN sweep.
        for p in range(8001, 8011):
            _add("127.0.0.1", p)
            _add("::1", p)
        udp = PacketPeerUDP.new()
        if udp.bind(47779, "0.0.0.0") != OK:
            udp = null # Default port scan still works if another plugin owns UDP port.
    else:
        # An explicitly configured remote endpoint is not silently replaced.
        until = Time.get_ticks_msec() + 10000

func _add(host: String, port: int) -> void:
    if port < 1 or port > 65535 or seen.size() >= 32:
        return
    var key = host + ":" + str(port)
    if seen.has(key):
        return
    seen[key] = true
    var peer = WebSocketPeer.new()
    peer.inbound_buffer_size = 262144
    peer.outbound_buffer_size = 65536
    var address = "[" + host + "]" if host.contains(":") else host
    if peer.connect_to_url("ws://" + address + ":" + str(port)) != OK:
        return
    peers.append({"peer":peer,"host":host,"port":port,"sent":false})

func _read_broadcasts() -> void:
    if udp == null:
        return
    for i in range(mini(32, udp.get_available_packet_count())):
        var packet = udp.get_packet()
        var sender = udp.get_packet_ip()
        if packet.size() > 8192 or (not local_ips.has(sender) and sender not in ["127.0.0.1", "::1"]):
            continue
        var message: Variant = JSON.parse_string(packet.get_string_from_utf8())
        if not message is Dictionary or message.get("apiName") != API or message.get("apiVersion") != "1.0" or message.get("messageType") != "VTubeStudioAPIStateBroadcast":
            continue
        var data: Variant = message.get("data")
        if not data is Dictionary or not data.get("active") is bool:
            continue
        var p: Variant = data.get("port")
        if not (p is int or p is float) or p < 1 or p > 65535 or float(p) != floorf(float(p)):
            continue
        if data["active"]:
            active_advertised = true
            _add("127.0.0.1", int(p))
            _add("::1", int(p))
            _add(sender, int(p))
        else:
            disabled_seen = true

func tick() -> void:
    if done:
        return
    _read_broadcasts()
    for i in range(peers.size()):
        var entry: Dictionary = peers[i]
        var peer: WebSocketPeer = entry["peer"]
        peer.poll()
        if peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
            continue
        if not entry["sent"]:
            var msg = {"apiName":API,"apiVersion":"1.0","requestID":REQUEST_ID,"messageType":"APIStateRequest"}
            if peer.send_text(JSON.stringify(msg)) != OK:
                peer.close()
                continue
            entry["sent"] = true
        for j in range(mini(peer.get_available_packet_count(), 8)):
            var packet = peer.get_packet()
            if packet.size() > 262144:
                continue
            var response: Variant = JSON.parse_string(packet.get_string_from_utf8())
            if not response is Dictionary or response.get("apiName") != API or response.get("apiVersion") != "1.0" or response.get("requestID") != REQUEST_ID or response.get("messageType") != "APIStateResponse":
                continue
            var data: Variant = response.get("data")
            if not data is Dictionary or not data.get("active") is bool:
                continue
            if data["active"]:
                selected = peer
                selected_host = entry["host"]
                selected_port = entry["port"]
                selected_data = data
                done = true
                status = "VTube Studio API verified at " + selected_host + ":" + str(selected_port)
                _close_others(peer)
                return
            disabled_seen = true
            peer.close()
    if Time.get_ticks_msec() >= until:
        done = true
        if active_advertised:
            status = "VTube Studio announces an active API, but its WebSocket is unreachable"
        elif disabled_seen:
            status = "VTube Studio detected · Plugin API is disabled"
        else:
            status = "No VTube Studio API response · desktop server may be stopped or unreachable"
        _close_others(null)

func _close_others(keep: WebSocketPeer) -> void:
    if udp != null:
        udp.close()
        udp = null
    for entry in peers:
        var peer: WebSocketPeer = entry["peer"]
        if peer != keep:
            peer.close()
    peers.clear()
    seen.clear()

func take_socket() -> WebSocketPeer:
    var result = selected
    selected = null
    return result

func stop() -> void:
    _close_others(null)
    if selected != null:
        selected.close()
        selected = null
    done = true
