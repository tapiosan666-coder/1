global uniform sampler2D finish_c0 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_n0 : filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_c1 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_n1 : filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_c2 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_n2 : filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_c3 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_n3 : filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_c4 : source_color, filter_linear_mipmap, repeat_enable;
global uniform sampler2D finish_n4 : filter_linear_mipmap, repeat_enable;
void finish_sample(int kind,vec2 uv,out vec3 pigment,out vec4 nr){
if (kind==0) {pigment=texture(finish_c0,uv).rgb;nr=texture(finish_n0,uv);}
else if (kind==1) {pigment=texture(finish_c1,uv).rgb;nr=texture(finish_n1,uv);}
else if (kind==2) {pigment=texture(finish_c2,uv).rgb;nr=texture(finish_n2,uv);}
else if (kind==3) {pigment=texture(finish_c3,uv).rgb;nr=texture(finish_n3,uv);}
else {pigment=texture(finish_c4,uv).rgb;nr=texture(finish_n4,uv);}
}
