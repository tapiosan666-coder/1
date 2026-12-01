shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D pose_palette : filter_nearest, repeat_disable;
uniform vec3 frames;
vec4 animated_row(ivec2 joints,int row,float weight){
 int first=joints.x*3+row;
 int a=int(frames.x);int b=int(frames.y);
 vec4 left=mix(texelFetch(pose_palette,ivec2(first,a),0),texelFetch(pose_palette,ivec2(first,b),0),frames.z);
 if(weight<0.001)return left;
 int second=joints.y*3+row;
 vec4 right=mix(texelFetch(pose_palette,ivec2(second,a),0),texelFetch(pose_palette,ivec2(second,b),0),frames.z);
 return mix(left,right,weight);
}
void vertex(){
 ivec2 joints=ivec2(round(UV));
 // Share the interpolated affine transform between the vertex and the normal.
 vec4 x=animated_row(joints,0,UV2.x);
 vec4 y=animated_row(joints,1,UV2.x);
 vec4 z=animated_row(joints,2,UV2.x);
 vec4 p=vec4(VERTEX,1.);
 VERTEX=vec3(dot(x,p),dot(y,p),dot(z,p));
 NORMAL=normalize(vec3(dot(x.xyz,NORMAL),dot(y.xyz,NORMAL),dot(z.xyz,NORMAL)));
}
void fragment(){
 ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:pow(COLOR.rgb,vec3(2.2));
 ROUGHNESS=.80;
 SPECULAR=.20;
}
