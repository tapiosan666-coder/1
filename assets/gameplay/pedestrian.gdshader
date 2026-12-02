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
#include "res://assets/v41/motion/illustrated.gdshaderinc"
void vertex(){
 local_coord=VERTEX;
 garment=COLOR.a;
 part=UV2.y;
 if(int(round(UV.x))==9){VERTEX.x*=face_width;NORMAL.x/=face_width;}
 float id=INSTANCE_CUSTOM.x+floor(INSTANCE_CUSTOM.y/4.)*1024.;
 if(part>2.5){
  float age=mod(motion_clock+id*.619,3.63+mod(id,11.)*.089);
  float closed=smoothstep(.0,.084,age)*(1.-smoothstep(.108,.203,age));
  float u=clamp((abs(local_coord.x)-.011)/.063,0.,1.);
  float lash=1.689+.005*u-.0038*pow(max(0.,sin(PI*u)),.72);
  float lid_thickness=part>3.5 ? .16 : .008;
  VERTEX.y=mix(VERTEX.y,lash,(1.-lid_thickness)*closed);
 }
 vec4 lane=attendance(id,mod(INSTANCE_CUSTOM.y,4.),INSTANCE_CUSTOM.z,INSTANCE_CUSTOM.w,motion_clock);
 float phase=lane.y;
 int first=int(floor(phase));int clip=int(lane.x)*16;
 int f0=clip+first;int f1=clip+(first+1)%16;
 VERTEX=mix(skin_pose(vec4(VERTEX,1.),f0,UV,UV2.x),skin_pose(vec4(VERTEX,1.),f1,UV,UV2.x),fract(phase));
 NORMAL=normalize(mix(skin_pose(vec4(NORMAL,0.),f0,UV,UV2.x),skin_pose(vec4(NORMAL,0.),f1,UV,UV2.x),fract(phase)));
 turn_and_advance(VERTEX,NORMAL,lane);
 wardrobe=vec4(commuter_ink(COLOR,UV2.y,outfits[int(mod(id,12.))].rgb),1.);
}
