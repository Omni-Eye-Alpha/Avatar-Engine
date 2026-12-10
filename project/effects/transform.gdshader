shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform int effect_mode = 0;
uniform bool aura_enabled = false;
uniform float phase = 0.0;
uniform float strength = 1.0;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
vec4 sample_frame(vec2 p) {
    if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) { return vec4(0.0); }
    return texture(frame_texture,p);
}
float halo(vec2 uv, vec2 radius) {
    float a = 0.0;
    for (int k=0;k<8;k++) {
        float angle = float(k)*0.785398;
        a = max(a,sample_frame(uv+vec2(cos(angle),sin(angle))*radius).a);
    }
    return a;
}
void fragment() {
    vec2 uv = SCREEN_UV;
    vec4 base = sample_frame(uv);
    if (effect_mode == 1) {
        float line = floor(uv.y*38.0);
        float tick = floor(phase*12.0);
        float band = step(0.70,hash(vec2(line,tick)));
        float shift = (hash(vec2(line,tick+7.0))-0.5)*0.085*band*strength;
        vec2 q = uv+vec2(shift,0.0);
        vec4 mid = sample_frame(q);
        vec4 r = sample_frame(q+vec2(0.009*strength,0.0));
        vec4 b = sample_frame(q-vec2(0.009*strength,0.0));
        base = vec4(r.r*step(0.001,r.a),mid.g*step(0.001,mid.a),b.b*step(0.001,b.a),max(mid.a,max(r.a,b.a)));
    }
    if (aura_enabled) {
        float pulse = 0.78+0.22*sin(uv.y*38.0-phase*4.0+sin(uv.x*31.0)*1.7);
        vec2 px = SCREEN_PIXEL_SIZE;
        float scale = 1.0/(px.y*1024.0);
        float near_halo = halo(uv,px*4.0*scale);
        float far_halo = halo(uv,px*(11.0+3.0*pulse)*scale);
        float glow = clamp((near_halo*0.75+far_halo*0.25)*pulse,0.0,0.9)*(1.0-base.a);
        float alpha = base.a+glow;
        base = vec4((base.rgb*base.a+vec3(glow))/max(alpha,0.0001),alpha);
    }
    COLOR = base;
}
