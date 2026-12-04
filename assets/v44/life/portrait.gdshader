shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D pose_palette : filter_nearest, repeat_disable;
uniform sampler2D tailoring : source_color, filter_linear_mipmap, repeat_disable;
uniform float mall_time;
varying vec2 paint_uv;
varying flat float hidden_prop;
varying flat float personal_dye;
varying flat float material_slot;
vec4 joint_row(ivec2 joints,int component,int a,int b,float t,float weight) {
    ivec2 pos=ivec2(joints.x*3+component,a);
    vec4 primary=mix(texelFetch(pose_palette,pos,0),texelFetch(pose_palette,ivec2(pos.x,b),0),t);
    if(weight<0.001){ return primary; }
    pos.x=joints.y*3+component;
    return mix(primary,mix(texelFetch(pose_palette,pos,0),texelFetch(pose_palette,ivec2(pos.x,b),0),t),weight);
}
void vertex() {
    float sec=mall_time+INSTANCE_CUSTOM.a*19.;
    float blink=mod(sec,3.5+INSTANCE_CUSTOM.a*2.3);
    float eyelid=smoothstep(0.,.065,blink)*(1.-smoothstep(.088,.206,blink));
    int clip=int(round(INSTANCE_CUSTOM.r));
    hidden_prop=(UV2.y==17. && clip!=12)?1.:0.;
    float talk=clip==9 || clip==6 || clip==11 ? smoothstep(-.2,.68,sin(sec*8.5))*(.32+.38*sin(sec*2.6)*sin(sec*2.6)) : .0;
    // Shape the cheek and jaw together with the facial overlays and hair. A
    // shared rest-space mask keeps the fitted skin, eyes and lashes together.
    float person=INSTANCE_CUSTOM.a-.5;
    personal_dye=person;
    vec3 rest=VERTEX+CUSTOM1.xyz*eyelid+CUSTOM2.xyz*talk;
    float jaw=smoothstep(1.365,1.406,rest.y)*(1.-smoothstep(1.45,1.505,rest.y));
    rest.x*=1.+.13*person*jaw;
    rest.z+=.005*person*jaw;
    float hair=(UV2.y==10.)?1.:0.;
    float free_ends=hair*(1.-smoothstep(1.35,1.52,rest.y));
    float stride=6.2831853*fract(INSTANCE_CUSTOM.g+mall_time*INSTANCE_CUSTOM.b);
    float amplitude=clip==1?.011:.003;
    rest.x+=free_ends*amplitude*sin(stride+rest.y*8.+INSTANCE_CUSTOM.a*7.);
    rest.z+=free_ends*amplitude*.43*cos(stride*2.+rest.x*7.);
    vec4 p=vec4(rest,1.);
    float sample_at=fract(INSTANCE_CUSTOM.g+mall_time*INSTANCE_CUSTOM.b)*12.;
    int row=int(floor(sample_at));int a=clip*12+row;int b=clip*12+(row+1)%12;
    ivec2 joints=ivec2(round(UV));
    vec4 x=joint_row(joints,0,a,b,fract(sample_at),UV2.x);
    vec4 y=joint_row(joints,1,a,b,fract(sample_at),UV2.x);
    vec4 z=joint_row(joints,2,a,b,fract(sample_at),UV2.x);
    VERTEX=vec3(dot(x,p),dot(y,p),dot(z,p));
    NORMAL=normalize(vec3(dot(x.xyz,NORMAL),dot(y.xyz,NORMAL),dot(z.xyz,NORMAL)));
    paint_uv=CUSTOM0.xy;material_slot=UV2.y;
}
void fragment() {
    vec4 ink=texture(tailoring,paint_uv);
    if(ink.a<.37 || hidden_prop>.5){discard;}
    float fabric=step(11.5,material_slot)*(1.-step(15.5,material_slot));
    float complexion=(material_slot==0. || material_slot==5.)?1.:0.;
    vec3 dye=vec3(1.+personal_dye*.21,1.+personal_dye*.04,1.-personal_dye*.14);
    vec3 warm=vec3(1.+personal_dye*.09,1.+personal_dye*.14,1.+personal_dye*.19);
    ALBEDO=ink.rgb*mix(vec3(1.),dye,fabric)*mix(vec3(1.),warm,complexion);
    float eye=material_slot==4. || material_slot==6. || material_slot==9. ? 1. : 0.;
    float strand=material_slot==10. || material_slot==11. ? 1. : 0.;
    ROUGHNESS=.84-.49*eye-.20*strand;
    SPECULAR=.24+.15*eye;
    if(material_slot==1. || material_slot==17.){METALLIC=.66;ROUGHNESS=.35;}
}
