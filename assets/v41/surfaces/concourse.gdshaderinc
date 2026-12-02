// Stone and ceramic cutwork, in metres. All coordinates are on the existing
// finished faces; the courts and escalator repairs share the exact same field.
int concourse_wing(vec2 p) {
	return p.x > 250.0 ? 0 : (p.y < -93.0 ? 2 : 1);
}
float floor_joint(float signed_distance, float half_width, float aa) {
	return 1.0 - smoothstep(half_width - min(aa, half_width), half_width + aa, abs(signed_distance));
}
float tile_axis(float v, float pitch) {
	return abs(fract(v / pitch + 0.5) - 0.5) * pitch;
}
vec3 mineral(vec3 pigment, float grain) {
	return pigment * clamp(0.79 + 0.41 * grain, 0.77, 1.18);
}
vec2 court_offset(vec2 p, int wing) {
	vec2 a, b, c;
	if (wing == 0) {
		a = p - vec2(339.0,-31.6); b = p - vec2(576.3,-32.5); c = p - vec2(479.,132.5);
	} else {
		a = p - vec2(0.,5.5); b = p - vec2(-192.,-17.); c = p - vec2(149.75,-1.);
	}
	vec2 ab = dot(a,a) < dot(b,b) ? a : b;
	return dot(ab,ab) < dot(c,c) ? ab : c;
}
vec3 concourse_floor(vec3 painted, vec3 position, int wing, float aa) {
	vec2 p = position.xz;
	float layer = round(position.y/5.46);
	float grain = dot(painted, vec3(.27,.52,.21));
	if (wing == 0) {
		vec2 q = mat2(vec2(.866,-.5),vec2(.5,.866)) * p;
		// Octagonal corner clips with contrasting stone cabochons.
		vec2 corner = abs(fract((q + vec2(layer*.31,0.))/3.6+.5)-.5)*3.6;
		float cab = corner.x+corner.y;
		vec3 porcelain = mineral(mix(vec3(.70,.644,.53), vec3(.78,.768,.716),
			mod(floor(q.x/3.6)+floor(q.y/3.6),2.)*.40),grain);
		float pearls = 1.-smoothstep(.19-aa,.19+aa,cab);
		vec3 field = mix(porcelain, vec3(.16,.24,.26),pearls);
		field = mix(field,vec3(.49,.32,.125),floor_joint(cab-.235,.012,aa));
		vec2 d = court_offset(p,wing);
		float r = length(d);
		float reach = 1.-smoothstep(29.,36.,r);
		float sector = cos(atan(d.y, d.x+.00001)*12.);
		float fans = smoothstep(-.18,.18,sector) * reach * smoothstep(6.,12.,r);
		field = mix(field, mineral(vec3(.44,.515,.525), grain),fans*.35);
		float arc = min(abs(r-(14.8+layer*.42)),abs(r-(25.5+layer*.42)));
		field=mix(field, mineral(vec3(.115,.185,.202),grain),floor_joint(arc,.23,aa));
		field=mix(field, vec3(.54,.34,.136), floor_joint(arc-.33,.034,aa));
		return mix(painted,field,.79);
	}
	if (wing == 1) {
		vec3 field=mineral(layer < -.5 ? vec3(.53,.508,.397) : vec3(.665,.614,.47),grain);
		vec2 d=court_offset(p,wing);
		float r=length(d);
		// Short radial brass hour-index inserts around the three plazas, bordered
		// by a deep blue-green stone. The wide centre remains quiet.
		float angle=atan(d.y,d.x+.00001);
		float ring_radius=15.6+layer*.48;
		// The gallery and lower court frame the open well like a cut-stone
		// watch dial. Large alternating sectors read from two storeys above.
		float dial= (1.-smoothstep(23.8,24.05,r))*smoothstep(7.6,7.95,r);
		float season=smoothstep(-.035,.035,cos(angle*6.));
		vec3 dialstone=mix(vec3(.28,.41,.358),vec3(.58,.535,.361),season);
		field=mix(field,mineral(dialstone,grain),dial*.84);
		float outer=abs(r-(24.0+layer*.24));
		field=mix(field,vec3(.123,.254,.221),floor_joint(outer,.38,aa));
		field=mix(field,vec3(.523,.324,.116),floor_joint(outer-.47,.045,aa));
		float off=abs(r-ring_radius);
		float whole=floor_joint(off,.405,aa);
		float line=floor_joint(off-.50,.046,aa);
		float index_gate=1.-smoothstep(.103,.11+aa/max(r,1.),abs(sin(angle*12.)));
		float index_band=floor_joint(r-(ring_radius+1.26),.61,aa);
		field=mix(field,mineral(vec3(.072,.214,.193),grain),whole);
		field=mix(field,vec3(.55,.355,.127),max(line,index_gate*index_band));
		// A winding bank follows the long east–west shopping street. Wide inlays
		// carry the local colour farther than a repeated merchandise pattern.
		float datum = p.y - 7.*sin(p.x*.023) - p.x*.053+layer*1.28;
		float bank=tile_axis(datum,26.);
		float quiet=smoothstep(25.,36.,r);
		field=mix(field,mineral(vec3(.22,.351,.30),grain),floor_joint(bank,.34,aa)*quiet);
		field=mix(field,vec3(.51,.346,.158),floor_joint(bank-.445,.024,aa)*quiet);
		return mix(painted,field,.79);
	}
	// Bands of basket-laid clay and buff river setts replace the uniform grey
	// promenade. The grouping controls colour at both balcony and eye level.
	vec2 q=mat2(vec2(.94,-.342),vec2(.342,.94))*p;
	float run=mod(floor(q.y/.56),2.)*.28;
	vec2 cell=floor(vec2((q.x+run)/.56,q.y/.56));
	float block=mod(floor(cell.x/3.)+floor(cell.y/3.),2.);
	float variation=fract(dot(cell,vec2(.371,.217)));
	vec3 clay=mix(vec3(.458,.248,.143),vec3(.632,.432,.259),variation);
	vec3 buff=mix(vec3(.534,.451,.326),vec3(.695,.598,.435),variation);
	float ribbon=tile_axis(q.y+layer*.37,10.08);
	float field_band=1.-smoothstep(1.39-aa,1.39+aa,ribbon);
	vec3 field=mineral(mix(buff,clay,field_band*.88+block*.075),grain);
	float edge=min(tile_axis(q.x+run,.56),tile_axis(q.y,.56));
	field=mix(field,field*.72,floor_joint(edge,.0075,aa)*.75);
	field=mix(field,vec3(.258,.305,.247),floor_joint(ribbon-1.54,.073,aa));
	return mix(painted,field,.80);
}
// Finished pilaster bays. Return walls still retain their moulded base, and
// existing store graphics remain separate printed surfaces.
vec3 concourse_wall(vec3 stock, vec3 p, vec3 n, int wing, float aa) {
	float level=floor((p.y+.15)/5.46);
	float h=p.y-level*5.46;
	float t=abs(n.x)>abs(n.z)?p.z:p.x;
	float joint=tile_axis(t,wing==2?1.4:1.92);
	float dado=wing==0?1.04:(wing==1?1.36:.76);
	float low=1.-smoothstep(dado-.015,dado+.015,h);
	float grain=dot(stock,vec3(.27,.55,.18));
	vec3 back=wing==0?vec3(.748,.699,.614):(wing==1?vec3(.718,.658,.516):vec3(.71,.565,.40));
	vec3 below=wing==0?vec3(.235,.297,.30):(wing==1?vec3(.312,.387,.305):vec3(.501,.299,.19));
	vec3 body=mix(back,below,low);
	body*=1.-.14*floor_joint(joint,.009,aa);
	float skirting=1.-smoothstep(.14-aa,.14+aa,h);
	body=mix(body,mix(below*.52,vec3(.107,.097,.069),.22),skirting);
	float fillet=floor_joint(h-dado-.044,.025,aa);
	body=mix(body,vec3(.478,.335,.161),fillet);
	// Tall panels receive a shallow fluted crown immediately under the soffit.
	float flute=1.-smoothstep(.012,.024+aa,tile_axis(t,.12));
	float crown=smoothstep(2.98,3.08,h)*(1.-smoothstep(3.87,3.94,h));
	body=mix(body,back*.65,flute*crown*.66);
	return mix(stock,mineral(body,grain),.74);
}
vec3 concourse_soffit(vec3 stock,vec3 p,int wing,float aa) {
	vec2 q=p.xz;float layer=round(p.y/5.46);
	vec2 axis=wing==0?vec2(.866,.5):(wing==1?vec2(.985,.171):vec2(.94,-.342));
	float t=dot(q,axis);
	float crossway=dot(q,vec2(-axis.y,axis.x));
	float track=tile_axis(crossway+layer*.85,7.2);
	float bay=tile_axis(t,4.8);
	float crown=floor_joint(track,wing==1?.64:.37,aa)*smoothstep(.10,.16,bay);
	float slat=floor_joint(tile_axis(t,.16),.022,aa);
	vec3 timber=wing==1?vec3(.31,.218,.113):(wing==0?vec3(.50,.431,.315):vec3(.49,.345,.208));
	float grain=dot(stock,vec3(.27,.55,.18));
	vec3 field=mix(stock,mineral(vec3(.721,.699,.615),grain),.30);
	field=mix(field,mineral(timber,grain)*(1.-slat*.28),crown*.78);
	return mix(field,field*.69,floor_joint(track-(wing==1?.72:.46),.018,aa));
}
