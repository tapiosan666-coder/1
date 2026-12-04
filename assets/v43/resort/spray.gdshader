shader_type spatial;
render_mode cull_disabled;
varying vec3 local_position;
void vertex(){local_position=VERTEX;}
void fragment(){
    float streak=sin(local_position.y*23.0-TIME*6.3+local_position.x*8.0);
    ALBEDO=mix(vec3(0.19,0.48,0.50),vec3(0.77,0.95,0.88),0.48+0.45*streak);
    ALPHA=0.58+0.27*streak;
    ROUGHNESS=0.16;
    SPECULAR=0.74;
}
