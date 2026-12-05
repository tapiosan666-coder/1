shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Untinted frontal view into the display; the glass reads at oblique angles.
void fragment(){
 float cosine = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
 float grazing = pow(1.0 - cosine, 5.0);
 ALBEDO = mix(vec3(0.82,0.91,0.89), vec3(0.61,0.78,0.73), grazing);
 METALLIC = 0.0;
 SPECULAR = 0.5;
 ROUGHNESS = 0.105;
 ALPHA = mix(0.055,0.36,grazing);
}
