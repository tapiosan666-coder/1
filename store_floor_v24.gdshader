shader_type spatial;
render_mode cull_disabled;
#include "res://assets/v38/finish_field.gdshaderinc"
#include "res://assets/v41/surfaces/concourse.gdshaderinc"

uniform sampler2D oak_texture : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 floor_tint : source_color=vec4(.7,.65,.55,1.);
uniform int finish_type=0;
uniform float finish_roughness=.5;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}

void fragment(){
	int kind=finish_type==0?3:(finish_type==1?0:(finish_type==2?1:(finish_type==3?2:4)));
	vec2 p=wp.xz;
	float aa=max(.001,length(fwidth(p))*.58);
	vec3 c;vec4 n;
	vec3 albedo;
	if (finish_type==0) {
		// Parquet laid as crossed two-plank panels. The wood scan rotates with
		// the carpenter's grain, rather than changing tint between departments.
		vec2 rp=mat2(vec2(.7071,-.7071),vec2(.7071,.7071))*p;
		vec2 bay=floor(rp/1.44);
		float flip=mod(bay.x+bay.y,2.);
		vec2 local=mix(rp,rp.yx,flip);
		finish_sample(3,local*vec2(.45,.33),c,n);
		float seam=min(tile_axis(local.x,.24),tile_axis(local.y,1.44));
		float voids=floor_joint(seam,.006,aa);
		albedo=mix(c*vec3(1.12,.97,.82),vec3(.303,.199,.108),.25+flip*.08)*(1.-voids*.27);
	} else if (finish_type==1) {
		// Quiet large slab with book-matched mineral veins for technology and
		// care stores. No fictitious path or floor marker is painted here.
		vec2 cell=floor(p/vec2(1.8,.9));
		vec2 coords=fract(p/vec2(1.8,.9));
		float book=mod(cell.x,2.);
		coords.x=mix(coords.x,1.-coords.x,book);
		finish_sample(0,coords*.76+cell.y*.13,c,n);
		float mineral_line=coords.x*.43+coords.y+.068*sin(coords.x*5.+cell.y*.76);
		float vein=floor_joint(mineral_line-.76,.009,aa/1.8);
		albedo=mix(c,vec3(.55,.62,.591),.31);
		albedo=mix(albedo,vec3(.235,.334,.319),vein*.44);
	} else if (finish_type==2) {
		// Chip terrazzo punctuated by sparse inset square keys at slab corners.
		finish_sample(1,p/2.,c,n);
		vec2 joints=vec2(tile_axis(p.x,1.8),tile_axis(p.y,1.8));
		float cap=1.-smoothstep(.074-aa,.074+aa,max(joints.x,joints.y));
		albedo=mix(c,vec3(.445,.442,.392),.26);
		albedo=mix(albedo,vec3(.168,.233,.24),cap*.88);
	} else {
		// Overglazed encaustic ceramic, with a four-petal module for product
		// boutiques, food and beauty; most of each tile remains unprinted.
		finish_sample(4,p/2.15,c,n);
		vec2 q=abs(fract(p/.68+.5)-.5)*.68;
		float petal=length(q-vec2(.14,.14))-.145;
		float petal_cut=max(q.x+q.y-.30,-petal-.028);
		float print_mask=(1.-smoothstep(-aa,aa,max(petal,petal_cut)));
		float rug=mod(floor(p.x/.68+.5)+floor(p.y/.68+.5),2.);
		albedo=mix(c,vec3(.716,.662,.519),.61);
		albedo=mix(albedo,vec3(.296,.402,.341),print_mask*mix(.34,.62,rug));
	}
	ALBEDO=albedo*mix(vec3(1.),floor_tint.rgb*1.55,.28);
	NORMAL_MAP=n.rgb;NORMAL_MAP_DEPTH=kind==3?.29:.21;
	ROUGHNESS=clamp(mix(n.a,finish_roughness,.48),.29,.86);
}
