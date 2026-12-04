shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform float brewing : hint_range(0.0, 1.0) = 1.0;
instance uniform float offset_seconds = 0.0;
varying float view_distance;
void vertex() {
 vec3 up = vec3(0.0, 1.0, 0.0);
 vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
 vec3 side = cross(up, to_eye);
 side /= max(length(side), 0.0001);
 vec3 world = MODEL_MATRIX[3].xyz + side*VERTEX.x + up*VERTEX.y;
 POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
 view_distance = length(to_eye);
}
float filament(vec2 p, float t, float phase) {
 float y = 1.0-p.y;
 float drift = y*(.12*sin(t*1.1 + y*8.0 + phase) + .17*sin(y*4.4-t*.76+phase));
 float spread = .034 + .095*y;
 float x = (p.x-.50-drift)/spread;
 float wisp = .50+.50*sin(y*11.0 - t*2.7 + phase);
 return exp(-x*x)*wisp*wisp;
}
void fragment() {
 float t = TIME+offset_seconds;
 float y=1.0-UV.y;
 float shape=filament(UV,t,.8)+.65*filament(UV,t*.91,3.3);
 float base=smoothstep(.0,.14,y)*(1.0-smoothstep(.44,1.0,y));
 ALBEDO = vec3(.93,.90,.83);
 ALPHA = shape*base*.25*brewing*(1.-smoothstep(7.,15.,view_distance));
}
