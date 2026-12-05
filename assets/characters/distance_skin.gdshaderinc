uniform sampler2D pose_palette : filter_nearest, repeat_disable;
vec4 joint_row(ivec2 joints,int row,ivec2 frames,float fraction,float weight){
	ivec2 x=joints*3+ivec2(row);
	vec4 a=mix(texelFetch(pose_palette,ivec2(x.x,frames.x),0),texelFetch(pose_palette,ivec2(x.x,frames.y),0),fraction);
	if(weight<.002)return a;
	vec4 b=mix(texelFetch(pose_palette,ivec2(x.y,frames.x),0),texelFetch(pose_palette,ivec2(x.y,frames.y),0),fraction);
	return mix(a,b,weight);
}
void perform_distance(inout vec3 p,inout vec3 n,vec2 bones,float weight,int clip,float phase){
	int i=int(floor(phase));
	ivec2 frames=ivec2(i,(i+1)%16)+16*clip;
	vec4 x=joint_row(ivec2(round(bones)),0,frames,fract(phase),weight);
	vec4 y=joint_row(ivec2(round(bones)),1,frames,fract(phase),weight);
	vec4 z=joint_row(ivec2(round(bones)),2,frames,fract(phase),weight);
	vec4 v=vec4(p,1.);
	p=vec3(dot(x,v),dot(y,v),dot(z,v));
	n=normalize(vec3(dot(x.xyz,n),dot(y.xyz,n),dot(z.xyz,n)));
}
