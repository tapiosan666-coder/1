shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

// An illustrated material for a moving shopper. The soft shape light preserves
// the modelling around the eyes indoors; scene lighting still contributes
// attenuation and contact shadows. Units for textile detail are metres.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 dye : source_color = vec4(1.);
uniform bool textured = false;
uniform int finish = 0; // 0 matte, 1 skin, 2 iris, 3 hair, 4 twill, 5 leather, 6 hardware
uniform bool chroma_from_luma = false;
uniform int iris_palette = 0; // 1 amber, 2 plum, 3 blue. Glints and pupils keep neutral values.
varying vec3 surface_point;
void vertex(){
    surface_point=VERTEX;
}
void fragment(){
    vec4 texel=textured?texture(albedo_map,UV):vec4(1.);
    if(texel.a<.40){discard;}
    vec3 base=dye.rgb*texel.rgb;
    if(chroma_from_luma){
        float luminance=dot(texel.rgb,vec3(.22,.69,.09));
        base=dye.rgb*mix(.62,1.68,smoothstep(.017,.24,luminance));
    }
    if(iris_palette>0){
        float l=dot(base,vec3(.2126,.7152,.0722));
        float amount=smoothstep(.012,.12,max(max(base.r,base.g),base.b)-min(min(base.r,base.g),base.b));
        vec3 cast=iris_palette==1?vec3(1.47,.90,.49):(iris_palette==2?vec3(1.28,.80,1.18):vec3(.73,1.00,1.24));
        base=mix(base,l*cast,amount*.95);
    }
    vec3 n=normalize(NORMAL);
    if(!FRONT_FACING){n=-n;}
    vec3 key=normalize(vec3(-.47,.69,.67));
    float shape=dot(n,key);
    float middle=smoothstep(-.20,.13,shape);
    float high=smoothstep(.38,.77,shape);
    float rim=pow(1.-clamp(dot(n,VIEW),0.,1.),3.);
    vec3 shade=mix(vec3(.46,.37,.47),vec3(.78,.75,.75),middle);
    shade+=vec3(.14,.12,.09)*high;
    if(finish==1){
        shade=mix(vec3(.69,.49,.52),vec3(.90,.78,.72),smoothstep(-.3,.38,shape));
        shade+=vec3(.060,.058,.044)*high;
    }
    if(finish==2){shade=mix(vec3(.88,.92,.91),vec3(.99),middle);}
    if(finish==3){
        // A broad polished lobe interrupted at the edges of the sculpted locks.
        float band=pow(max(0.,1.-abs(shape-.47)*2.45),2.);
        shade=mix(vec3(.40,.34,.45),vec3(.91,.82,.79),middle);
        base+=vec3(.013,.006,.005)*band*smoothstep(.1,.8,n.y+.4);
        float filament=cos(UV.x*103.0+sin(UV.y*12.0)*.9);
        float fade=1.-smoothstep(.13,.5,fwidth(UV.x*16.4));
        base*=1.+filament*.054*fade;
        base+=vec3(.006,.004,.005)*rim;
    }
    if(finish==4){
        // Filtered yarn impression: dissolves smoothly before becoming sub-pixel.
        vec2 threads=surface_point.xy*vec2(190.,260.);
        vec2 fade=1.-smoothstep(vec2(.11),vec2(.5),fwidth(threads));
        float yarn=dot(cos(threads*6.283),fade*vec2(.017,.016));
        base*=1.+yarn;
    }
    if(finish==5){base+=vec3(.014,.010,.007)*pow(clamp(shape,0.,1.),5.);}
    if(finish==6){
        base=mix(base*.55,base*1.20,smoothstep(-.35,.20,shape));
        base+=vec3(.24,.16,.05)*pow(max(dot(n,normalize(vec3(-.55,.28,.8))),0.),14.);
    }
    ALBEDO=base;
    ROUGHNESS=finish==6?.48:.83;
    EMISSION=base*shade+vec3(.013,.010,.007)*rim*float(finish!=2);
}
void light(){
    float wrap=smoothstep(-.10,.51,dot(NORMAL,LIGHT));
    DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*mix(.018,.085,wrap)/3.14159265;
}
