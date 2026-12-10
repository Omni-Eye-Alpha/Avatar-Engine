shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
// The original opaque glTF surface is rendered by StandardMaterial3D.
// This pass paints ONLY the expression mask; all other pixels are discarded.
uniform vec4 skin_tint : source_color = vec4(0.8745,0.8549,0.8706,1.0);
uniform sampler2D expressions : repeat_disable, filter_linear;
uniform int eye_state = 0;
uniform int mouth_state = 0;
uniform bool marble_enabled = false;
uniform sampler2D marble_texture : source_color, repeat_disable, filter_linear_mipmap;
vec3 expression_tile(vec2 uv, int index, float row) {
    vec2 p = clamp(uv,vec2(0.001,0.002),vec2(0.999,0.998));
    return texture(expressions,vec2((p.x+float(index))/6.0,(p.y+row)/2.0)).rgb;
}
void fragment() {
    if (UV2.x < 0.0 || UV2.x > 1.0 || UV2.y < 0.0 || UV2.y > 1.0) { discard; }
    vec3 e = expression_tile(UV2,eye_state,0.0);
    vec3 m = expression_tile(UV2,mouth_state,1.0);
    float cover = max(e.b,m.b);
    float ink = max(e.r,m.r);
    float tooth = m.g;
    float opacity = max(max(cover,ink),tooth);
    if (opacity <= 0.002) { discard; }
    // Straight-alpha color for the small face patch, not the whole model.
    vec3 base = skin_tint.rgb * max(cover-ink,0.0)/opacity + vec3(tooth/opacity);
    ALBEDO = clamp(base,vec3(0.0),vec3(1.0));
    ROUGHNESS = 0.82;
    METALLIC = 0.0;
    SPECULAR = 0.0;
    ALPHA = opacity;
    if (marble_enabled) {
        vec3 stone = texture(marble_texture,SCREEN_UV).rgb;
        ALBEDO = vec3(0.0);
        EMISSION = clamp(stone * max(cover-ink,0.0)/opacity + vec3(tooth/opacity),vec3(0.0),vec3(1.0));
    }
}
