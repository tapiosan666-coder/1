shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D pose_palette : filter_nearest, repeat_disable;
uniform float mall_time;
uniform sampler2D facial_paint : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_face_paint=false;
uniform sampler2D closed_eyes : source_color, filter_linear_mipmap, repeat_disable;
varying float lid_weight;
varying vec3 rest_face;
vec4 bone_row(ivec2 joints,int row,int a,int b,float mix_frames,float secondary){
 int j=joints.x*3+row;
 vec4 m=mix(texelFetch(pose_palette,ivec2(j,a),0),texelFetch(pose_palette,ivec2(j,b),0),mix_frames);
 if(secondary<0.001)return m;
 j=joints.y*3+row;
 return mix(m,mix(texelFetch(pose_palette,ivec2(j,a),0),texelFetch(pose_palette,ivec2(j,b),0),mix_frames),secondary);
}
void vertex(){
 rest_face=VERTEX;
 float cadence=3.3+INSTANCE_CUSTOM.a*2.7;
 float blink=mod(mall_time+INSTANCE_CUSTOM.a*23.0,cadence);
 lid_weight=smoothstep(0.,.075,blink)*(1.-smoothstep(.094,.199,blink));
 float phase=fract(INSTANCE_CUSTOM.g+mall_time*INSTANCE_CUSTOM.b)*12.;
 int base=int(round(INSTANCE_CUSTOM.r))*12;
 int a=int(phase);
 int b=base+(a+1)%12;
 ivec2 joints=ivec2(round(UV));
 vec4 x=bone_row(joints,0,base+a,b,fract(phase),UV2.x);
 vec4 y=bone_row(joints,1,base+a,b,fract(phase),UV2.x);
 vec4 z=bone_row(joints,2,base+a,b,fract(phase),UV2.x);
 vec4 p=vec4(VERTEX,1.);
 VERTEX=vec3(dot(x,p),dot(y,p),dot(z,p));
 NORMAL=normalize(vec3(dot(x.xyz,NORMAL),dot(y.xyz,NORMAL),dot(z.xyz,NORMAL)));
}
void fragment(){
 ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
 if(use_face_paint && rest_face.z<-.044 && rest_face.y>1.565 && rest_face.y<1.755 && abs(rest_face.x)<.085 && COLOR.r>.45 && COLOR.g>.32 && COLOR.b>.25){
  vec2 atlas=vec2((rest_face.x+.085)/.17,(1.755-rest_face.y)/.19);
  vec4 mark=texture(facial_paint,atlas);
  if(lid_weight>.002){mark=mix(mark,texture(closed_eyes,atlas),lid_weight);}
  ALBEDO=mix(ALBEDO,mark.rgb,mark.a);
 }
 ROUGHNESS=.80;SPECULAR=.20;
}
