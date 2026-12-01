shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D pose_palette : filter_nearest,repeat_disable;
uniform vec4 skin_tone : source_color = vec4(0.79,0.64,0.56,1.0);
uniform vec4 hair_tone : source_color = vec4(.23,.19,.18,1.0);
uniform float face_width=1.0;
uniform float motion_clock = 0.0;
varying vec4 wardrobe;
varying float part;
varying float garment;
varying vec3 local_coord;
uniform vec4 outfits[12];
vec3 pose_vertex(vec4 v,int slot,int frame){
 int x=slot*3;
 return vec3(dot(texelFetch(pose_palette,ivec2(x,frame),0),v),dot(texelFetch(pose_palette,ivec2(x+1,frame),0),v),dot(texelFetch(pose_palette,ivec2(x+2,frame),0),v));
}
vec3 skin_pose(vec4 v,int frame,vec2 bones,float blend){
 return mix(pose_vertex(v,int(round(bones.x)),frame),pose_vertex(v,int(round(bones.y)),frame),blend);
}
#include "res://assets/gameplay/v40/travel.gdshaderinc"
void vertex(){
 local_coord=VERTEX;
 garment=COLOR.a;
 part=UV2.y;
 if(int(round(UV.x))==9){VERTEX.x*=face_width;NORMAL.x/=face_width;}
 float id=INSTANCE_CUSTOM.x+floor(INSTANCE_CUSTOM.y/4.)*1024.;
 vec4 lane=attendance(id,mod(INSTANCE_CUSTOM.y,4.),INSTANCE_CUSTOM.z,INSTANCE_CUSTOM.w,motion_clock);
 float phase=lane.y;
 int first=int(floor(phase));int clip=int(lane.x)*16;
 int f0=clip+first;int f1=clip+(first+1)%16;
 VERTEX=mix(skin_pose(vec4(VERTEX,1.),f0,UV,UV2.x),skin_pose(vec4(VERTEX,1.),f1,UV,UV2.x),fract(phase));
 NORMAL=normalize(mix(skin_pose(vec4(NORMAL,0.),f0,UV,UV2.x),skin_pose(vec4(NORMAL,0.),f1,UV,UV2.x),fract(phase)));
 turn_and_advance(VERTEX,NORMAL,lane);
 vec3 pigment=UV2.y>.5 && UV2.y<1.5 ? skin_tone.rgb : UV2.y>=1.5 ? hair_tone.rgb : mix(COLOR.rgb,pow(COLOR.rgb,vec3(2.2)),float(COLOR.a<.01));
 wardrobe=vec4(pigment*mix(vec3(1.),outfits[int(mod(id,12.))].rgb,COLOR.a),1.);
}
void fragment(){
 vec3 surface=wardrobe.rgb;
 float rough=.82;
 if(part>.5 && part<1.5){
  // Warmth on the cheeks, shade under the fringe and the lower lip.
  vec3 p=local_coord;
  vec2 cheek_coord=vec2((abs(p.x)-.072)/.032,(p.y-1.64)/.033);
  float cheek=exp(-dot(cheek_coord,cheek_coord))*smoothstep(.005,.065,-p.z);
  float fringe=smoothstep(1.70,1.79,p.y)*smoothstep(.004,.075,-p.z);
  surface*=mix(vec3(1.),vec3(1.03,.93,.9),cheek)*(1.-.14*fringe);
  rough=.66;
 } else if(part>=1.5){
  float fleck=sin(local_coord.x*410.+local_coord.z*180.+local_coord.y*29.)*.018;
  surface*=1.+fleck;
  rough=.64;
 } else if(garment>.06){
  vec2 uv=local_coord.xy+local_coord.zy*.42;
  float pixels=max(fwidth(uv.x),fwidth(uv.y));
  float weave=sin(uv.x*2100.)*sin(uv.y*2800.);
  surface*=1.+weave*.037*(1.-smoothstep(.00025,.0016,pixels));
 }
 ALBEDO=surface;
 ROUGHNESS=rough;
 SPECULAR=part>=1.5 ? .33 : .24;
}
