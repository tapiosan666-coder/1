shader_type spatial;
render_mode cull_disabled,depth_draw_never;
void fragment(){
 float fres=pow(1.-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),5.);
 ALBEDO=vec3(.70,.83,.79);ROUGHNESS=.105;METALLIC=0.;SPECULAR=.58;ALPHA=.085+fres*.23;
}
