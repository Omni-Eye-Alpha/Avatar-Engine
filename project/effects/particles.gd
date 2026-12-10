extends Node2D
# Screen-space, bounded effects in the shared viewport. No second renderer.
var smoke_texture: Texture2D
var confetti_age: float = -1.0
var smoke_age: float = -1.0
var pieces: Array[Vector4] = []
var cloud: Array[Vector4] = []
const CONFETTI_SECONDS: float = 4.0
const SMOKE_SECONDS: float = 2.0
const COLORS = [Color("e9bd49"),Color("fff3c6"),Color("f481a9"),Color("82d8de"),Color("8c79d7")]

func _ready() -> void:
    # Decode at runtime so no editor import is required by the preview launcher.
    var image := preload("res://portable_assets.gd").png("res://effects/smoke.png")
    if not image.is_empty():
        smoke_texture = ImageTexture.create_from_image(image)
    var rng := RandomNumberGenerator.new()
    rng.seed = 8841
    for i in range(72):
        pieces.append(Vector4(rng.randf(),rng.randf_range(-0.8,0.0),rng.randf_range(0.24,0.48),rng.randf_range(-5.0,5.0)))
    for i in range(24):
        # Broad cover independent of pan/zoom, small outward turbulent motion.
        cloud.append(Vector4(float(i%4)/3.0,floorf(float(i)/4.0)/5.0,rng.randf_range(-0.09,0.09),rng.randf_range(-0.08,0.08)))
    hide()

func burst() -> void:
    confetti_age = 0.0
    show()
    queue_redraw()

func smoke() -> void:
    smoke_age = 0.0
    show()
    queue_redraw()

func step(dt: float) -> bool:
    var active: bool = confetti_age >= 0.0 or smoke_age >= 0.0
    if not active:
        return false
    if confetti_age >= 0.0:
        confetti_age += dt
        if confetti_age >= CONFETTI_SECONDS:
            confetti_age = -1.0
    if smoke_age >= 0.0:
        smoke_age += dt
        if smoke_age >= SMOKE_SECONDS:
            smoke_age = -1.0
    visible = confetti_age >= 0.0 or smoke_age >= 0.0
    queue_redraw()
    return true

func _draw() -> void:
    var size: Vector2 = get_viewport_rect().size
    if confetti_age >= 0.0:
        var t: float = confetti_age
        var fade: float = 1.0-smoothstep(3.0,4.0,t)
        for i in range(pieces.size()):
            var p: Vector4 = pieces[i]
            var at := Vector2((p.x+sin(t*2.1+p.w)*0.045)*size.x,(p.y+p.z*t)*size.y)
            var c: Color = COLORS[i%COLORS.size()]
            c.a = fade
            draw_set_transform(at,t*p.w,Vector2(maxf(0.18,absf(cos(t*4.0+p.w))),1.0))
            draw_rect(Rect2(-size.x*0.004,-size.y*0.009,size.x*0.008,size.y*0.018),c)
        draw_set_transform(Vector2.ZERO)
    if smoke_age >= 0.0 and smoke_texture != null:
        var t: float = smoke_age
        var opacity: float = smoothstep(0.0,0.66,t)*(1.0-smoothstep(1.05,2.0,t))
        for p in cloud:
            var center := Vector2(p.x+p.z*t,p.y+p.w*t)*size
            var radius: float = size.x*(0.34+0.10*smoothstep(0.0,1.4,t))
            draw_texture_rect(smoke_texture,Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0),false,Color(1,1,1,opacity))
