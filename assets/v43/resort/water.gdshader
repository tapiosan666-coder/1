shader_type spatial;
render_mode cull_disabled;
uniform vec4 shallows : source_color = vec4(0.24, 0.60, 0.57, 1.0);
uniform vec4 depths : source_color = vec4(0.082, 0.31, 0.35, 1.0);
varying vec3 place;
void vertex() {
    place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec2 p = place.xz;
    float a = sin(p.x * 3.1 + p.y * 1.5 + TIME * 1.5);
    float b = cos(p.y * 4.2 - p.x * 1.8 - TIME * 1.9);
    float small = sin(p.x * 13.0 + sin(p.y * 5.5 - TIME) + TIME * 2.1);
    float caustic = pow(clamp(0.54 + 0.24 * (a+b), 0.0, 1.0), 6.0);
    ALBEDO = mix(depths.rgb, shallows.rgb, 0.30 + 0.11*a + 0.09*b + 0.39*caustic);
    NORMAL_MAP = vec3(0.5+0.14*a+0.026*small, 0.5+0.12*b, 1.0);
    NORMAL_MAP_DEPTH = 0.62;
    ROUGHNESS = 0.21 + 0.07 * b;
    METALLIC = 0.14;
    SPECULAR = 0.72;
}
