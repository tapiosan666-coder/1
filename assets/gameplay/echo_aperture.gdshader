shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float collapse=0.;
void fragment(){
 float distance_from_center=length(UV-vec2(.5))*2.;
 float edge=smoothstep(.025,.0,abs(distance_from_center-.83));
 float soft=1.-smoothstep(.80,.98,distance_from_center);
 ALBEDO=mix(vec3(.015,.05,.058),vec3(.44,.96,.81),edge);
 ALPHA=soft*(1.-collapse);
}
