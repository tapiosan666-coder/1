shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D canopy_atlas : source_color,filter_linear_mipmap,repeat_disable;
varying float species;
varying float range_m;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 lateral=normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
 float height=length(MODEL_MATRIX[1].xyz);
 vec3 p=root+lateral*(VERTEX.x*height*1.067)+vec3(0.,(VERTEX.y+.5)*height*1.12-.06*height,0.);
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
 species=floor(INSTANCE_CUSTOM.r+.1);
 range_m=length(root-INV_VIEW_MATRIX[3].xyz);
}
void fragment(){
 vec2 atlas=vec2((species+clamp(UV.x,.002,.998))/3.,UV.y);
 vec4 tree=texture(canopy_atlas,atlas);
 // The three portraits already contain their leaf and branch shading.
 ALBEDO=mix(tree.rgb,vec3(.25,.39,.45),.32*smoothstep(125.,510.,range_m));
 ALPHA=tree.a;ALPHA_SCISSOR_THRESHOLD=.37;
}
