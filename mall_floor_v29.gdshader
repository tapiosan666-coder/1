shader_type spatial;
render_mode cull_back;
#include "res://assets/v38/finish_field.gdshaderinc"
uniform int wing=0;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec2 p=wp.xz;vec3 stone;vec4 surface;
 float storey=floor((wp.y+.35)/5.45);
 float scale=wing==0?2.35:(wing==1?2.7:3.4);
 finish_sample(wing,p/scale,stone,surface);
 float aa=max(.003,length(fwidth(p)));
 float axis=wing==0?p.x+p.y*.19:wing==1?length(p-vec2(5.5,9.3)):p.y+p.x*.18;
 float band=abs(mod(axis+storey*.75,wing==1?15.:20.)-(wing==1?7.5:10.));
 float border=1.-smoothstep(.24,.24+aa,band);
 float strip=1.-smoothstep(.016,.016+aa,abs(band-.275));
 vec3 albedo=mix(stone,mix(stone*.46,vec3(.09,.15,.15),.40),border*.85);
 ALBEDO=mix(albedo,vec3(.45,.31,.14),strip*.8);
 ROUGHNESS=clamp(surface.a*(wing==2?.91:.55)+.13,.22,.88);
 METALLIC=strip*.44;NORMAL_MAP=surface.rgb;NORMAL_MAP_DEPTH=wing==2?.78:.28;
}
