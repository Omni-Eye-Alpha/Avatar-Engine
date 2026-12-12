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
            image = preload("res://portable_assets.gd").png("res://ui/laurel_wreath.png")
            if not image.is_empty():
                image.convert(Image.FORMAT_RGBA8)
                for y in range(image.get_height()):
                    for x in range(image.get_width()):
                        var p := image.get_pixel(x,y)
                        if p.a > 0.0:
                            var shade := clampf(0.42 + (p.r*0.299 + p.g*0.587 + p.b*0.114)*0.68,0.0,1.0)
                            image.set_pixel(x,y,Color(shade,shade*0.995,shade*0.98,p.a))
        else:
            var err := image.load_svg_from_string(_stone_svg(name))
            if err != OK:
                image = preload("res://portable_assets.gd").png("res://ui/" + ("ivory" if name == "panel" else name) + ".png")
        if image.is_empty():
            image = Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
            image.fill(Color("f3f1ed"))
        textures[name] = ImageTexture.create_from_image(image)
    return textures[name] as Texture2D

static func _stone_svg(name: String) -> String:
    var gold := name.begins_with("gold") or name == "active"
    var panel := name == "panel"
    var canvas := name == "canvas"
    var muted := name == "disabled"
    var bright := name.ends_with("hover")
    var a := "#fffefa" if not gold else "#f4df9f"
    var b := "#dedfdf" if not gold else "#b48a3d"
    if bright:
        a = "#ffffff" if not gold else "#fff0ba"
        b = "#efeeea" if not gold else "#d1a552"
    if muted:
        a = "#e9e7e4"
        b = "#d8d6d1"
    var out := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="240" viewBox="0 0 320 240">'
    out += '<defs><linearGradient id="s" x1="0" y1="0" x2="0.85" y2="1"><stop stop-color="%s"/><stop offset=".38" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [a,a,b]
    out += '<rect width="320" height="240" fill="url(#s)"/>'
    # Layer branching gray mineral veins, soft broad bands and fine gold traces.
    # A fixed seed makes the appearance stable between launches.
    var rng := RandomNumberGenerator.new()
    rng.seed = 58112 if canvas else (58113 if panel else 58114)
    for i in range(13):
        var x := rng.randf_range(-220.0,280.0)
        var y := rng.randf_range(-90.0,90.0)
        var bend := rng.randf_range(-55.0,55.0)
        var path := "M %.1f %.1f C %.1f %.1f %.1f %.1f %.1f %.1f S %.1f %.1f %.1f %.1f" % [x,y,x+65,y+18+bend,x+62,y+66,x+132,y+94,x+177,y+167+bend,x+270,y+270]
        var ink := "#765b2b" if gold else "#777e85"
        var opacity := 0.12 if gold or muted else (0.24 if canvas or panel else 0.18)
        out += '<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" opacity="%.2f"/>' % [path,ink,rng.randf_range(5.0,14.0),opacity*0.34]
        out += '<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" opacity="%.2f"/>' % [path,ink,rng.randf_range(0.7,2.1),opacity]
        if i % 4 == 0:
            out += '<path d="%s" fill="none" stroke="#aa8b50" stroke-width=".65" opacity=".28"/>' % path
        var branch := "M %.1f %.1f Q %.1f %.1f %.1f %.1f" % [x+132,y+94,x+154+bend,y+104,x+207,y+166]
        out += '<path d="%s" fill="none" stroke="%s" stroke-width=".8" opacity="%.2f"/>' % [branch,ink,opacity]
    if not canvas:
        # Square outer frame. Panels project; button faces sink into the frame.
        out += '<rect x=".5" y=".5" width="319" height="239" fill="none" stroke="#927d57"/>'
        if panel:
            out += '<path d="M1 239 V1 H319 L312 8 H8 V232 Z" fill="#ffffff" opacity=".92"/><path d="M1 239 H319 V1 L312 8 V232 H8 Z" fill="#737171" opacity=".58"/>'
            out += '<rect x="8.5" y="8.5" width="303" height="223" fill="none" stroke="#b69958" stroke-width="1.3"/>'
        else:
            # Inset top/left shade and illuminated lower/right return.
            out += '<path d="M1 239 V1 H319 L312 8 H8 V232 Z" fill="#645c4e" opacity=".48"/><path d="M1 239 H319 V1 L312 8 V232 H8 Z" fill="#fffef8" opacity=".94"/>'
            out += '<rect x="8.5" y="8.5" width="303" height="223" fill="none" stroke="#a98c54" stroke-width="1.15"/>'
            if name == "active":
                out += '<rect x="10" y="10" width="300" height="220" fill="#876021" opacity=".12"/>'
    return out + "</svg>"

static func panel_skin() -> StyleBoxTexture:
    return skin(art("panel"))

const INK = Color("392d20")
const MUTED = Color("8a8070")

static func skin(tex: Texture2D, compact: bool = false) -> StyleBoxTexture:
    var sb := StyleBoxTexture.new()
    sb.texture = tex
    for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
        sb.set_texture_margin(side,11.0)
    sb.content_margin_left = 7.0 if compact else 12.0
    sb.content_margin_right = 7.0 if compact else 12.0
    sb.content_margin_top = 6.0 if compact else 9.0
    sb.content_margin_bottom = 7.0 if compact else 10.0
    return sb

static func flat(fill: Color, edge: Color, _radius: int = 0, margin: float = 8.0) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = edge
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(0)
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
