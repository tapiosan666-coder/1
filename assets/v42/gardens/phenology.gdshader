shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

global uniform float mall_season;
uniform bool leaf_sheet = false;
uniform sampler2D foliage_print : source_color, hint_default_white, filter_linear_mipmap;
varying float tip;
varying float botanical;
varying float cluster_key;

void vertex(){
    botanical = leaf_sheet ? 1.0 : UV.y;
    // Only soft tissue bends. Bark is encoded separately from flower stalks and sedges.
    tip = leaf_sheet ? smoothstep(1.2,3.8,VERTEX.y) : UV.x;
    vec2 anchor = MODEL_MATRIX[3].xz;
    // Each foliage card has one authored normal. A stable key keeps an entire twig
    // spray together when it drops leaves. The near and far meshes use the same rule.
    cluster_key=leaf_sheet ? fract(sin(dot(NORMAL,vec3(31.71,75.39,19.17))+dot(anchor,vec2(.37,.19)))*9547.27) : 1.;
    float phase=dot(anchor,vec2(0.127,0.086))+TIME*1.28;
    float sway=sin(phase+VERTEX.y*1.19)+.26*sin(phase*1.67+VERTEX.z*2.22);
    float stiffness=leaf_sheet ? .032 : .020;
    VERTEX.xz+=vec2(.81,.37)*stiffness*sway*tip;
}

void fragment(){
    vec4 ink=leaf_sheet ? texture(foliage_print,UV) : vec4(1.0);
    float s=mod(mall_season,4.);
    // Serviceberries are deciduous. Fine branches remain visible under autumn and
    // winter crowns. The planted sedges and standing seed heads keep their forms.
    float falloff=s<1. ? mix(.12,.0,s) : s<2. ? mix(.0,.19,s-1.) :
        s<3. ? mix(.19,.72,s-2.) : mix(.72,.12,s-3.);
    float leaves=leaf_sheet ? step(falloff,cluster_key) : 1.;
    ALPHA=ink.a*leaves; ALPHA_SCISSOR_THRESHOLD=.43;
    vec3 natural=COLOR.rgb*ink.rgb;
    vec3 spring=natural*vec3(1.075,1.11,.93);
    vec3 summer=natural;
    vec3 autumn=natural*vec3(1.30,.89,.62)+vec3(.085,.024,.004);
    vec3 winter=mix(natural,vec3(dot(natural,vec3(.28,.54,.18)))*vec3(1.07,1.03,.91),.61)*.84;
    if(botanical>.90){
        // The multi-trunk serviceberries keep twig colour; only their printed leaves turn.
        autumn=natural*vec3(1.17,.66,.44)+vec3(.25,.055,.006);
        winter=mix(natural,vec3(.309,.217,.119),.78);
    }else if(botanical>.37 && botanical<.68){
        // Flowering stalks keep their natural petals through summer; faded heads persist in winter.
        spring=mix(natural,natural*vec3(.99,1.12,1.02),.75);
        autumn=mix(natural,natural*vec3(1.18,.93,.69),.52);
        winter=mix(natural,vec3(.239,.206,.147),.69);
    }
    vec3 result=s<1. ? mix(spring,summer,s) : s<2. ? mix(summer,autumn,s-1.) :
        s<3. ? mix(autumn,winter,s-2.) : mix(winter,spring,s-3.);
    ALBEDO=mix(natural,result,botanical<.02 ? 0. : .90);
    ROUGHNESS=.85;BACKLIGHT=ALBEDO*tip*.17;
}
