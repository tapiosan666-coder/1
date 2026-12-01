shader_type spatial;
render_mode cull_disabled, depth_draw_never;
varying vec3 world_position;
varying vec3 world_normal;
void vertex(){
 world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 float edge=pow(1.-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),4.);
 float axis=dot(world_position.xz,normalize(vec2(world_normal.z,-world_normal.x)+vec2(.00001)));
 float y=world_position.y;
 float datum=y<-.5?-5.35:(y<5.30?0.:(y<10.62?5.525:(y<16.1?10.875:16.4)));
 float height=y-datum;
 // Twin rows of etched lozenges on upright, eye-level glazing.
 float line=min(abs(height-1.01),abs(height-1.48));float u=abs(fract(axis/.187)-.5);
 float mark=(1.-smoothstep(.81,1.+fwidth(axis)*7.,u/.171+line/.019))*step(abs(world_normal.y),.23);
 ALBEDO=mix(vec3(.64,.79,.79),vec3(.91,.91,.81),mark);
 METALLIC=.06;ROUGHNESS=.068+mark*.35;SPECULAR=.56;
 ALPHA=.041+edge*.275+mark*.46;
}
