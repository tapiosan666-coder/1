// The scanner uses the same lanes. Body motion, carried objects and all LODs share this clock.
uniform float walk_cycle_metres = 1.12;
vec4 attendance(float id, float role, float length_m, float override_lane, float time) {
 float size = .955 + .007 * mod(id,13.);
 if (override_lane > .5) {
  return vec4(role,fract(length_m)*16.,0.,0.);
 }
 float speed = .86 + mod(id,9.)*.035;
 float phase = fract(id*.371) + time*.18;
 float shift = 0.;
 float turn = 0.;
 if (role == 1. && length_m > .01) {
  float travel = length_m/speed;
  float rest = 1.4 + mod(id,6.)*.42;
  float cycle = mod(time+mod(id,103.)*.431,2.*(travel+rest));
  bool returning = cycle >= travel+rest;
  float t = returning ? cycle-travel-rest : cycle;
  if (t<travel) {
   shift=returning ? length_m-t*speed : t*speed;
   turn=returning ? PI : 0.;
   phase=fract(id*.371) + (t*speed+(returning ? length_m : 0.))/(walk_cycle_metres*size);
  } else {
   shift=returning ? 0. : length_m;
   float pivot=smoothstep(rest*.16,rest*.83,t-travel);
   turn=PI*(returning ? 1.-pivot : pivot);
   role=0.;
   if (pivot>.001 && pivot<.999) {
    role=4.;
    phase=pivot;
   }
  }
 }
 return vec4(role,fract(phase)*16.,turn,shift/size);
}
void turn_and_advance(inout vec3 p, inout vec3 n, vec4 lane) {
 if(lane.z!=0.) {
  float c=cos(lane.z);float s=sin(lane.z);
  p.xz=vec2(c*p.x+s*p.z,c*p.z-s*p.x);
  n.xz=vec2(c*n.x+s*n.z,c*n.z-s*n.x);
 }
 p.z-=lane.w;
}
