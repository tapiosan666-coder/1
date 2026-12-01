/* Identical analytical lane phase to gameplay_v39_crowd.gd. The start transform and
 * ID of a walking shopper remain constant until a tool physically attracts them. */
vec4 attendance(float id, float role, float length_m, float override_lane, float time) {
 float speed = .86 + mod(id,9.)*.035;
 float output_role = role;
 float shift = 0.;
 float turn = 0.;
 if (role == 1. && override_lane < .5 && length_m > .01) {
  float travel = length_m / speed;
  float rest = 1.4 + mod(id,6.)*.42;
  float t = mod(time+mod(id,103.)*.431,2.*(travel+rest));
  if(t<travel) {
   shift=t*speed;
  } else if (t<travel+rest) {
   shift=length_m; output_role=0.; turn=PI*smoothstep(rest*.16,rest*.83,t-travel);
  } else if (t<2.*travel+rest) {
   shift=length_m-(t-travel-rest)*speed; turn=PI;
  } else {
   output_role=0.; turn=PI*(1.-smoothstep(rest*.16,rest*.83,t-2.*travel-rest));
  }
 }
 float rate=output_role==1. ? speed/1.18 : .18;
 return vec4(output_role,fract(fract(id*.371)+time*rate)*16.,turn,shift/(.955+.007*mod(id,13.)));
}
void turn_and_advance(inout vec3 p, inout vec3 n, vec4 lane) {
 if(lane.z!=0.) {
  float c=cos(lane.z);float s=sin(lane.z);
  p.xz=vec2(c*p.x+s*p.z,c*p.z-s*p.x);
  n.xz=vec2(c*n.x+s*n.z,c*n.z-s*n.x);
 }
 p.z-=lane.w;
}
