extends RefCounted
# All resources are static, shared by controls, and belong only to the desktop GUI.
# Load source PNGs directly: preview launcher does not require an editor import pass.
static var textures: Dictionary = {}
static func art(name: String) -> Texture2D:
    if not textures.has(name):
        var image := preload("res://portable_assets.gd").png("res://ui/" + name + ".png")
        textures[name] = ImageTexture.create_from_image(image)
    return textures[name] as Texture2D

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

static func flat(fill: Color, edge: Color, radius: int = 8, margin: float = 8.0) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = fill
    sb.border_color = edge
    sb.set_border_width_all(1)
    sb.set_corner_radius_all(radius)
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
    var field := flat(Color("fffdf8"),Color("b4a48a"),7,7.0)
    field.border_width_top = 2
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
