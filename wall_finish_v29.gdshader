shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone_tex : source_color,filter_linear_mipmap,repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
	float level=floor((wp.y+.13)/5.44);
	float h=wp.y-(level<0.?-5.35:(level<.5?0.:level<1.5?5.525:level<2.5?10.875:16.4));
	vec2 p=abs(wn.x)>.5?wp.zy:wp.xy;
	float aa=max(.003,length(fwidth(p)));
	bool outdoor=wp.z< -160.;bool urban=wp.x>260.;
	float bay=outdoor?1.74:(urban?1.32:2.10);
	float joint=abs(mod(p.x,bay)-bay*.5);
	float grain=texture(stone_tex,p*.31).r;
	float seam=1.-smoothstep(.008,.015+aa,joint);
	float dado=1.-smoothstep(1.23-aa,1.26+aa,h);
	vec3 lower=outdoor?vec3(.35,.31,.23):urban?vec3(.24,.33,.32):vec3(.34,.36,.26);
	vec3 upper=outdoor?vec3(.67,.60,.48):urban?vec3(.68,.66,.60):vec3(.66,.60,.48);
	vec3 base=mix(upper,lower,dado)*(.87+.27*grain);
	base*=1.-seam*(.065+.10*dado);
	float bead=1.-smoothstep(.014,.024+aa,abs(h-1.26));
	base=mix(base,vec3(.51,.40,.25),bead*.84);
	base=mix(base,vec3(.19,.22,.21),1.-smoothstep(.12,.16,h));
	float vertical=1.-smoothstep(.18,.5,abs(wn.y));
	ALBEDO=mix(vec3(.72,.70,.64),base,vertical);
	ROUGHNESS=mix(.72,.47,dado*vertical);
	METALLIC=.36*bead*vertical;
}
