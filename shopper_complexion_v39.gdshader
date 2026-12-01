shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
uniform sampler2D base_texture : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool face_atlas = true;

float wash(vec2 uv, vec2 centre, vec2 radius) {
 vec2 d = (uv-centre)/radius;
 return exp(-dot(d,d)*1.7);
}

void fragment() {
 vec3 pigment = texture(base_texture,UV).rgb*tint.rgb;
 if (face_atlas) {
  // Marks follow the fitted donor's facial UVs through head turns and shape keys.
  float cheeks = wash(UV,vec2(.307,.654),vec2(.105,.057)) + wash(UV,vec2(.693,.654),vec2(.105,.057));
  pigment *= mix(vec3(1.0),vec3(1.0,.75,.78),min(1.0,cheeks));
  float lip = wash(UV,vec2(.500,.759),vec2(.060,.018));
  float seam = wash(UV,vec2(.500,.7567),vec2(.064,.0042));
  pigment *= mix(vec3(1.0),vec3(.88,.49,.51),lip);
  pigment *= mix(vec3(1.0),vec3(.71,.48,.52),seam);
  float nose = wash(UV,vec2(.497,.661),vec2(.017,.014));
  pigment *= mix(vec3(1.0),vec3(.94,.75,.71),nose);
 }
 float rounding = .86+.14*pow(max(NORMAL.z,0.0),.7);
 ALBEDO=pigment; EMISSION=pigment*rounding*.65;
 ROUGHNESS=1.0; SPECULAR=0.0;
}
void light() {
 float band = smoothstep(-.26,.56,dot(NORMAL,LIGHT));
 DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*mix(.021,.105,band)/3.14159265;
}
