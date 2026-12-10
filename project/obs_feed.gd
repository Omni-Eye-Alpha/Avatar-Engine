extends RefCounted
# Local, demand-driven RGBA transport. The networking worker never touches the scene/GPU.
const PORT = 8765
const URL = "http://127.0.0.1:8765/"
const PAGE = """<!doctype html><html><head><meta charset='utf-8'><style>html,body{margin:0;width:100%;height:100%;overflow:hidden;background:transparent!important}canvas{width:100%;height:100%;object-fit:contain;display:block}</style></head><body><canvas id='c'></canvas><script>
const c=document.getElementById('c'),ctx=c.getContext('2d',{alpha:true});
let after=-1,lastGood=0;
async function tick(){let controller=new AbortController(),timeout=setTimeout(()=>controller.abort(),1200),delay=0;
try{let r=await fetch('/frame.rgba?after='+after,{cache:'no-store',signal:controller.signal});if(!r.ok)throw Error('no frame');
let b=await r.arrayBuffer();if(b.byteLength<12)throw Error('header');let d=new DataView(b),w=d.getUint32(0,true),h=d.getUint32(4,true),seq=d.getUint32(8,true);
if(w<1||h<1||w>1024||h>1024||b.byteLength!==12+w*h*4)throw Error('size');
if(c.width!==w||c.height!==h){c.width=w;c.height=h}ctx.putImageData(new ImageData(new Uint8ClampedArray(b,12),w,h),0,0);if(after===seq)delay=80;after=seq;lastGood=performance.now();
}catch(e){after=-1;if(performance.now()-lastGood>1000)ctx.clearRect(0,0,c.width,c.height);delay=120}finally{clearTimeout(timeout)}setTimeout(tick,delay)}tick();
</script></body></html>"""
var server = TCPServer.new()
var worker: Thread = null
var mutex = Mutex.new()
var running: bool = false
var hold_frame: bool = false
# Mutex-protected mailbox: one latest immutable packet, no queued frames.
var latest = PackedByteArray()
var latest_ms: int = -10000
var sequence: int = 0
var demand_ms: int = -10000
# Highest request ticket still waiting for a fresh frame; zero means none.
var pending_ticket: int = 0
var served_ticket: int = 0
# Main-thread metrics.
var last_frame_ms: int = -1000
var readback_ms: float = 0.0
var capture_fps: float = 0.0
var capture_count: int = 0
var metric_ms: int = 0
var active: bool = false

func _pack_frame(image: Image, seq: int) -> PackedByteArray:
    if image.get_format() != Image.FORMAT_RGBA8:
        image.convert(Image.FORMAT_RGBA8)
    var packet = PackedByteArray()
    packet.resize(12)
    packet.encode_u32(0,image.get_width())
    packet.encode_u32(4,image.get_height())
    packet.encode_u32(8,seq)
    packet.append_array(image.get_data())
    return packet

func start() -> Error:
    if worker != null:
        return ERR_ALREADY_IN_USE
    var err = server.listen(PORT,"127.0.0.1")
    if err != OK:
        return err
    pending_ticket = 0
    served_ticket = 0
    demand_ms = -10000
    latest_ms = -10000
    last_frame_ms = -1000
    running = true
    worker = Thread.new()
    err = worker.start(_serve)
    if err != OK:
        worker = null
        running = false
        server.stop()
    return err

func stop() -> void:
    if worker != null:
        mutex.lock()
        running = false
        mutex.unlock()
        worker.wait_to_finish()
        worker = null
    server.stop()
    latest.clear()
    active = false

# The worker continues serving the immutable last packet even while GLB import blocks the UI.
func set_hold(value: bool) -> void:
    mutex.lock()
    hold_frame = value
    mutex.unlock()

func tick(vp: SubViewport, ready: bool, animated: bool = true) -> void:
    if worker == null:
        return
    var now = Time.get_ticks_msec()
    mutex.lock()
    var wanted: bool = now-demand_ms < 350
    var ticket: int = pending_ticket
    var stale: bool = now-latest_ms > 150
    mutex.unlock()
    active = (wanted or ticket > 0) and ready
    if now-metric_ms >= 1000:
        capture_fps = float(capture_count)*1000.0/float(now-metric_ms)
        capture_count = 0
        metric_ms = now
    var interval: int = 30 if animated else 60
    if not active or vp == null or ticket == 0 or (ticket <= served_ticket and not stale) or now-last_frame_ms < interval:
        return
    # GL Compatibility readback must remain on the main thread; no PNG encoder.
    var begin = Time.get_ticks_usec()
    var image = vp.get_texture().get_image()
    if image == null or image.is_empty():
        return
    sequence = (sequence+1)%2147483647
    var packet = _pack_frame(image,sequence)
    readback_ms = float(Time.get_ticks_usec()-begin)/1000.0
    last_frame_ms = now
    capture_count += 1
    mutex.lock()
    latest = packet
    served_ticket = ticket
    latest_ms = Time.get_ticks_msec()
    mutex.unlock()

func _header(code: String, mime: String, length: int) -> PackedByteArray:
    return ("HTTP/1.1 "+code+"\r\nContent-Type: "+mime+"\r\nContent-Length: "+str(length)+"\r\nCache-Control: no-store\r\nConnection: close\r\nX-Content-Type-Options: nosniff\r\n\r\n").to_utf8_buffer()

func _reply(c: Dictionary, code: String, mime: String, body: PackedByteArray, now: int) -> void:
    c.header = _header(code,mime,body.size())
    c.body = body
    c.state = 2
    c.offset = 0
    c.deadline = now+1000

func _serve() -> void:
    # All accepted sockets and client state belong exclusively to this worker.
    var clients: Array[Dictionary] = []
    var request_serial: int = 0
    while true:
        mutex.lock()
        var keep_running: bool = running
        var snapshot: PackedByteArray = latest
        var snapshot_ms: int = latest_ms
        var held: bool = hold_frame
        mutex.unlock()
        if not keep_running:
            break
        var now = Time.get_ticks_msec()
        while server.is_connection_available() and clients.size() < 4:
            var peer = server.take_connection()
            if peer == null:
                break
            clients.append({"peer":peer,"request":"","state":0,"after":-1,"hold_due":0,"ticket":0,"header":PackedByteArray(),"body":PackedByteArray(),"offset":0,"deadline":now+1000})
        var waiting_ticket: int = 0
        for i in range(clients.size()-1,-1,-1):
            var c = clients[i]
            var peer: StreamPeerTCP = c.peer
            peer.poll()
            if now > int(c.deadline) or peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
                peer.disconnect_from_host()
                clients.remove_at(i)
                continue
            if int(c.state) == 0:
                var count = mini(peer.get_available_bytes(),4096)
                if count <= 0:
                    continue
                var received = peer.get_partial_data(count)
                if received[0] != OK:
                    peer.disconnect_from_host()
                    clients.remove_at(i)
                    continue
                c.request += received[1].get_string_from_utf8()
                if c.request.length() > 8192:
                    peer.disconnect_from_host()
                    clients.remove_at(i)
                    continue
                if not c.request.contains("\r\n\r\n"):
                    continue
                var line: String = c.request.split("\r\n",false,1)[0]
                var parts = line.split(" ",false)
                if parts.size() == 3 and parts[0] == "GET" and parts[1] == "/":
                    _reply(c,"200 OK","text/html; charset=utf-8",PAGE.to_utf8_buffer(),now)
                elif parts.size() == 3 and parts[0] == "GET" and parts[1].begins_with("/frame.rgba?after="):
                    var value: String = parts[1].substr(18)
                    if not value.is_valid_int():
                        _reply(c,"400 Bad Request","text/plain",PackedByteArray(),now)
                    else:
                        c.after = value.to_int()
                        c.hold_due = now+80
                        request_serial += 1
                        c.ticket = request_serial
                        c.state = 1
                        mutex.lock()
                        demand_ms = now
                        mutex.unlock()
                else:
                    _reply(c,"404 Not Found","text/plain",PackedByteArray(),now)
            if int(c.state) == 1:
                # Wait for a fresh sequence; a slow consumer skips old frames.
                if snapshot.size() >= 12 and ((held and (snapshot.decode_u32(8) != int(c.after) or now >= int(c.hold_due))) or (now-snapshot_ms <= 150 and snapshot.decode_u32(8) != int(c.after))):
                    _reply(c,"200 OK","application/octet-stream",snapshot,now)
                else:
                    waiting_ticket = maxi(waiting_ticket,int(c.ticket))
            if int(c.state) != 2:
                continue
            var failed: bool = false
            # Bounded nonblocking writes. Header and body sent separately to avoid copying whole frames.
            for chunk in range(16):
                var header: PackedByteArray = c.header
                var body: PackedByteArray = c.body
                var offset: int = c.offset
                var data: PackedByteArray = header if offset < header.size() else body
                var pos: int = offset if offset < header.size() else offset-header.size()
                if pos >= data.size():
                    break
                var sent = peer.put_partial_data(data.slice(pos,mini(pos+262144,data.size())))
                if sent[0] != OK:
                    failed = true
                    break
                c.offset = offset+int(sent[1])
                if int(sent[1]) == 0:
                    break
            if failed or int(c.offset) >= c.header.size()+c.body.size():
                peer.disconnect_from_host()
                clients.remove_at(i)
        mutex.lock()
        pending_ticket = waiting_ticket
        mutex.unlock()
        OS.delay_msec(10 if clients.is_empty() else 2)
    for c in clients:
        c.peer.disconnect_from_host()
