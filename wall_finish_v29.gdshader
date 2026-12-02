shader_type spatial;
render_mode cull_disabled;
#include "res://assets/v38/finish_field.gdshaderinc"
#include "res://assets/v41/surfaces/concourse.gdshaderinc"
uniform sampler2D stone_tex : source_color,filter_linear_mipmap,repeat_enable;
varying vec3 wp;varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 float h=mod(wp.y+.10,5.46)-.10;
 bool outdoor=wp.z< -160.;bool urban=wp.x>260.;vec2 p=abs(wn.y)>.65?wp.xz:(abs(wn.x)>.55?wp.zy:wp.xy);
 float aa=max(.003,length(fwidth(p)));float w=outdoor?.83:(urban?1.25:1.65);
 float seam=1.-smoothstep(.006,.009+aa,abs(mod(p.x,w)-.5*w));
 float split=urban?1.12:(outdoor?1.44:1.61);bool wood=h<split && !urban;
 vec3 c;vec4 n;finish_sample(wood?3:(h<split?0:4),wood?p.yx*vec2(.36,.7):p*.54,c,n);
 vec3 paint=outdoor?vec3(.71,.63,.49):(urban?vec3(.79,.78,.73):vec3(.74,.72,.61));
 c=h<split?c*vec3(.90,.88,.82):paint*(.73+dot(c,vec3(.18,.56,.26))*.64);
 float trim=1.-smoothstep(.018,.018+aa,abs(h-split));
 vec3 result=mix(c*(1.-.24*seam),urban?vec3(.35,.33,.29):vec3(.29,.20,.13),trim);
 float plinth=1.-smoothstep(.125,.145,h);vec3 finished=mix(result,vec3(.105,.115,.10),plinth);
 ALBEDO=abs(wn.y)<.32?concourse_wall(finished,wp,wn,concourse_wing(wp.xz),aa):finished;
 NORMAL_MAP=n.rgb;NORMAL_MAP_DEPTH=wood?.35:.26;METALLIC=trim*.52;ROUGHNESS=clamp(n.a*.66+.18-trim*.20,.22,.89);
}
