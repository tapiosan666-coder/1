shader_type spatial;

// UV2.x is assigned to native finish families during the offline bake.
// A fine directional veneer and linen weave disappear smoothly with distance.
varying vec3 workshop_position;
varying vec3 workshop_normal;
varying flat float stock;
void vertex() {
    workshop_position = VERTEX;
    workshop_normal = NORMAL;
    stock = UV2.x;
}
void fragment() {
    vec3 base = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
    float variation = 1.0;
    ROUGHNESS = 0.64;
    if (stock > 0.5 && stock < 1.5) {
        vec3 p = workshop_position;
        float grain = mix(p.y, p.z, smoothstep(0.45, 0.85, abs(workshop_normal.y)));
        grain += 0.009 * sin(p.x * 5.0 + p.z * 1.7) + 0.004 * sin(p.x * 8.3 - p.y);
        float width = fwidth(grain);
        float broad = sin(grain * 91.0);
        float fine = sin(grain * 490.0 + 1.5 * broad);
        variation += 0.085 * broad * (1.0 - smoothstep(0.009, 0.025, width))
                  + 0.042 * fine * (1.0 - smoothstep(0.002, 0.007, width));
        ROUGHNESS = 0.50 + 0.05 * broad;
    } else if (stock > 1.5 && stock < 2.5) {
        vec2 p = vec2(workshop_position.x + workshop_position.z, workshop_position.y + workshop_position.z);
        float scale = max(fwidth(p.x), fwidth(p.y));
        float weave = sin(p.x * 610.0) * sin(p.y * 528.0);
        variation += 0.12 * weave * (1.0 - smoothstep(0.002, 0.009, scale));
        ROUGHNESS = 0.90;
    } else if (stock > 2.5) {
        ROUGHNESS = 0.32;
        SPECULAR = 0.63;
    }
    ALBEDO = base * variation;
}
