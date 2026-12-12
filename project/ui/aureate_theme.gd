extends RefCounted
# All resources are static, shared by controls, and belong only to the desktop GUI.
# Load source PNGs directly: preview launcher does not require an editor import pass.
static var textures: Dictionary = {}
# Deterministic, GUI-only stone artwork. One cached texture per state.
# No extra render viewport, external files, or per-frame texture generation.
static func art(name: String) -> Texture2D:
    if not textures.has(name):
        var image := Image.new()
        if name == "white_laurel":
            image.load_svg_from_string(_laurel_svg())
        else:
            var err := image.load_svg_from_string(_stone_svg(name))
            if err != OK:
                var fallback := "ivory" if name in ["panel","stage","outer"] else name
                image = preload("res://portable_assets.gd").png("res://ui/" + fallback + ".png")
        if image.is_empty():
            image = Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
            image.fill(Color("f3f1ed"))
        textures[name] = ImageTexture.create_from_image(image)
    return textures[name] as Texture2D

# Hand-layered stone, inset gold fillets, fine rounded micro-bevels and soft shadow.
# The 9-slice border is independent of the size of each native control.
static func _laurel_svg() -> String:
    # Open sculptural white branches, not the old circular app icon.
    var out := '<svg xmlns="http://www.w3.org/2000/svg" width="300" height="116" viewBox="0 0 300 116"><defs><linearGradient id="leaf" x1="0" y1="0" x2=".9" y2="1"><stop stop-color="#ffffff"/><stop offset=".38" stop-color="#fffefa"/><stop offset=".58" stop-color="#e4ddd1"/><stop offset="1" stop-color="#a29a8d"/></linearGradient><linearGradient id="stem" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#fffdf6"/><stop offset="1" stop-color="#aaa094"/></linearGradient></defs>'
    for side in range(2):
        out += '<g>' if side == 0 else '<g transform="translate(300 0) scale(-1 1)">'
        out += '<path d="M139 108 C60 108 28 62 54 12" fill="none" stroke="#62574a" stroke-width="4" opacity=".19" transform="translate(1 2)"/><path d="M139 105 C60 105 28 62 54 12" fill="none" stroke="url(#stem)" stroke-width="2.8"/>'
        var positions := [Vector2(115,103),Vector2(94,98),Vector2(76,90),Vector2(61,79),Vector2(49,65),Vector2(44,49),Vector2(46,32),Vector2(54,17)]
        for n in range(positions.size()):
            var pos: Vector2 = positions[n]
            for direction in range(2):
                var angle := (-48.0 + n*8.5) if direction == 0 else (140.0 + n*6.0)
                var length := 29.0 if n < 6 else 24.0
                var transform := "translate(%.1f %.1f) rotate(%.1f) scale(%.2f 1)" % [pos.x,pos.y,angle,length/29.0]
                out += '<g transform="%s"><path d="M0 0 Q10 -13 29 -2 Q18 12 0 0Z" fill="#655a4e" opacity=".23" transform="translate(1.4 2)"/><path d="M0 0 Q10 -13 29 -2 Q18 12 0 0Z" fill="url(#leaf)" stroke="#c0b8ad" stroke-width=".45"/><path d="M1 0 Q13 -4 27 -2" fill="none" stroke="#fffefa" stroke-width="1.1"/><path d="M3 1 Q16 2 25 -1" fill="none" stroke="#a9a093" stroke-width=".35"/></g>' % transform
        out += '</g>'
    return out + '</svg>'

static func _stone_svg(name: String) -> String:
    var gold := name.begins_with("gold") or name == "active"
    var panel := name == "panel" or name == "stage" or name == "outer"
    var canvas := name == "canvas"
    var stage := name == "stage"
    var outer := name == "outer"
    var pressed := name == "active"
    var hover := name.ends_with("hover")
    var disabled := name == "disabled"
    var top := "#fffefd"
    var mid := "#f5f3f0"
    var bottom := "#d8d5d1"
    if gold:
        top = "#fff2c4" if hover else "#e7c987"
        mid = "#b88b3f" if pressed else "#b48a44"
        bottom = "#8c6126"
    elif hover:
        mid = "#fffdf7"
    elif disabled:
        top = "#e8e6e4"
        mid = "#dcd9d6"
    var out := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="240" viewBox="0 0 320 240">'
    out += '<defs><linearGradient id="face" x1="0" y1="0" x2=".16" y2="1"><stop stop-color="%s"/><stop offset=".42" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [top,mid,bottom]
    out += '<linearGradient id="rim" x1="0" y1="0" x2=".12" y2="1"><stop stop-color="#ffffff"/><stop offset=".24" stop-color="#e6e3df"/><stop offset=".72" stop-color="#b7b2aa"/><stop offset="1" stop-color="#77736d"/></linearGradient>'
    out += '<linearGradient id="metal" x1="0" y1="0" x2=".15" y2="1"><stop stop-color="#f9e9b8"/><stop offset=".3" stop-color="#b28b47"/><stop offset=".63" stop-color="#745322"/><stop offset="1" stop-color="#dbc291"/></linearGradient>'
    out += '<linearGradient id="inset" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#6d665e" stop-opacity=".32"/><stop offset=".18" stop-color="#ffffff" stop-opacity=".05"/><stop offset=".84" stop-color="#ffffff" stop-opacity="0"/><stop offset="1" stop-color="#ffffff" stop-opacity=".52"/></linearGradient>'
    out += '<clipPath id="faceclip"><rect x="0" y="0" width="320" height="240" rx="4"/></clipPath></defs>'
    if not canvas:
        # Layered shadow with tight falloff; no thick, angular picture-frame edges.
        var radius := 5
        for n in range(4):
            out += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#403a32" opacity=".10"/>' % [n,2+n,320-2*n,238-2*n,radius+2-n]
        out += '<rect x="2" y="1" width="316" height="234" rx="5" fill="url(#rim)" stroke="#a5a09a" stroke-width=".7"/>'
        out += '<rect x="3.2" y="2.2" width="313.6" height="231.6" rx="4" fill="none" stroke="#ffffff" stroke-width="1.4" opacity=".94"/>'
    var pad := 0 if canvas else (9 if stage or outer else (6 if panel else 4))
    out += '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="url(#face)" stroke="%s" stroke-width=".85"/>' % [pad,pad,320-2*pad,240-2*pad,0 if canvas else 3,"none" if canvas else "url(#metal)"]
    if not gold:
        # Fine, irregular, branching veins rather than broad smooth stripes.
        var rng := RandomNumberGenerator.new()
        rng.seed = 71523 if canvas or outer else (71531 if panel else 71543)
        out += '<g clip-path="url(#faceclip)">'
        for n in range(10):
            var sx := rng.randf_range(-190.0,220.0)
            var sy := rng.randf_range(-75.0,35.0)
            var points := "M %.1f %.1f" % [sx,sy]
            var x := sx
            var y := sy
            for step in range(17):
                x += rng.randf_range(12.0,24.0)
                y += rng.randf_range(5.0,23.0)
                points += " L %.1f %.1f" % [x,y]
                if step == 4 or step == 9:
                    var twig := "M %.1f %.1f l %.1f %.1f %.1f %.1f %.1f %.1f" % [x,y,18.0,1.0,13.0,8.0,23.0,4.0]
                    out += '<path d="%s" fill="none" stroke="#8e8a86" stroke-width=".45" opacity=".29"/>' % twig
            out += '<path d="%s" fill="none" stroke="#a5a19c" stroke-width="%.2f" opacity=".10" stroke-linejoin="round"/>' % [points,rng.randf_range(3.0,8.0)]
            out += '<path d="%s" fill="none" stroke="#777b80" stroke-width="%.2f" opacity="%.2f" stroke-linejoin="round"/>' % [points,rng.randf_range(.45,1.25),.30 if canvas or panel else .19]
            if n % 3 == 0:
                out += '<path d="%s" fill="none" stroke="#b09769" stroke-width=".55" opacity=".42"/>' % points
        out += '</g>'
    if not canvas:
        # Refine the face after marble: narrow gold outline, bright rim, inset inner shading.
        out += '<rect x="%s" y="%s" width="%s" height="%s" rx="3" fill="url(#inset)" stroke="url(#metal)" stroke-width="1"/>' % [pad,pad,320-2*pad,240-2*pad]
        var inner := pad+1
        out += '<path d="M %s %s H %s M %s %s V %s" fill="none" stroke="#ffffff" stroke-width=".9" opacity=".84"/>' % [inner,inner,320-inner,inner,inner,240-inner]
        if outer or stage:
            out += '<rect x="8" y="8" width="304" height="224" rx="3" fill="none" stroke="url(#metal)" stroke-width="1.8"/>'
    return out + "</svg>"

static func stage_skin() -> StyleBoxTexture:
    return skin(art("stage"),false,12.0)

static func outer_skin() -> StyleBoxTexture:
    return skin(art("outer"),false,12.0)

static func panel_skin() -> StyleBoxTexture:
    return skin(art("panel"),false,9.0)

const INK = Color("392d20")
const MUTED = Color("8a8070")

static func skin(tex: Texture2D, compact: bool = false, edge: float = 7.0) -> StyleBoxTexture:
    var sb := StyleBoxTexture.new()
    sb.texture = tex
    for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
        sb.set_texture_margin(side,edge)
    sb.content_margin_left = 8.0 if compact else 11.0
    sb.content_margin_right = 8.0 if compact else 11.0
    sb.content_margin_top = 4.0 if compact else 6.0
    sb.content_margin_bottom = 5.0 if compact else 7.0
    return sb

static func flat(fill: Color, edge: Color, _radius: int = 0, margin: float = 8.0) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = edge
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(3)
    sb.content_margin_left = margin
    sb.content_margin_right = margin
    sb.content_margin_top = margin
    sb.content_margin_bottom = margin
    return sb

static func focus_ring() -> StyleBoxFlat:
    var sb := flat(Color.TRANSPARENT,Color("76551e"),8,0.0)
    sb.draw_center = false
    sb.set_border_width_all(2)
    return sb

static func button_style(b: Button, primary: bool = false, compact: bool = false) -> void:
    b.add_theme_stylebox_override("normal",skin(art("gold") if primary else art("ivory"),compact))
    b.add_theme_stylebox_override("hover",skin(art("gold_hover") if primary else art("ivory_hover"),compact))
    b.add_theme_stylebox_override("pressed",skin(art("active"),compact))
    b.add_theme_stylebox_override("hover_pressed",skin(art("active"),compact))
    b.add_theme_stylebox_override("disabled",skin(art("disabled"),compact))
    b.add_theme_stylebox_override("focus",focus_ring())
    for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
        b.add_theme_color_override(key,INK)
    b.add_theme_color_override("font_disabled_color",MUTED)
    b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

static func make() -> Theme:
    var t := Theme.new()
    t.default_font_size = 14
    var serif := SystemFont.new()
    serif.font_names = PackedStringArray(["Liberation Serif","DejaVu Serif","Times New Roman","Noto Serif"])
    t.default_font = serif
    for kind in ["Button","OptionButton"]:
        for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
            var texture: Texture2D = art("ivory")
            match state:
                "hover": texture = art("ivory_hover")
                "pressed", "hover_pressed": texture = art("active")
                "disabled": texture = art("disabled")
            t.set_stylebox(state,kind,focus_ring() if state == "focus" else skin(texture,true))
        for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
            t.set_color(key,kind,INK)
        t.set_color("font_disabled_color",kind,MUTED)
    var field := skin(art("ivory"),true)
    t.set_stylebox("normal","LineEdit",field)
    t.set_stylebox("focus","LineEdit",focus_ring())
    t.set_stylebox("read_only","LineEdit",flat(Color("e8e0d2"),Color("cfc2ad"),7,7.0))
    t.set_color("font_color","LineEdit",INK)
    t.set_color("font_uneditable_color","LineEdit",MUTED)
    t.set_color("font_placeholder_color","LineEdit",MUTED)
    t.set_color("caret_color","LineEdit",INK)
    t.set_color("selection_color","LineEdit",Color("d7b671"))
    t.set_color("font_selected_color","LineEdit",INK)
    t.set_stylebox("panel","PopupMenu",flat(Color("fdf9ef"),Color("b6a07b"),8,5.0))
    t.set_stylebox("hover","PopupMenu",flat(Color("ecdbb4"),Color("c4a164"),5,4.0))
    t.set_color("font_color","PopupMenu",INK)
    t.set_color("font_hover_color","PopupMenu",INK)
    t.set_color("font_disabled_color","PopupMenu",MUTED)
    t.set_stylebox("scroll","VScrollBar",flat(Color("eae2d3"),Color("eae2d3"),4,4.0))
    t.set_stylebox("grabber","VScrollBar",flat(Color("b8a17a"),Color("a68e66"),4,4.0))
    t.set_stylebox("grabber_highlight","VScrollBar",flat(Color("c6ac7d"),Color("a68e66"),4,4.0))
    t.set_stylebox("grabber_pressed","VScrollBar",flat(Color("a68e66"),Color("80663e"),4,4.0))
    return t
