shader_type spatial;
render_mode unshaded;
uniform sampler2D marble_texture : source_color, repeat_disable, filter_linear_mipmap;
uniform sampler2D original_albedo : source_color, repeat_enable, filter_linear_mipmap;
void fragment() {
    // A fixed image behind the moving silhouette, not a mesh/world-space material.
    // SCREEN_UV is normalized within the existing square output viewport.
    vec3 stone = texture(marble_texture, SCREEN_UV).rgb;
    // Retain the original black eyes and dark features; no surface lighting on marble.
    vec3 original = texture(original_albedo, UV).rgb;
    float lightness = max(original.r,max(original.g,original.b));
    ALBEDO = mix(original,stone,smoothstep(0.025,0.16,lightness));
    // No ALPHA assignment: only the original mesh writes pixels. Outside it stays transparent.
}
