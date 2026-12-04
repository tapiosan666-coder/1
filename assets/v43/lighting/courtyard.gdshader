shader_type sky;
uniform sampler2D cloud_panorama : filter_linear, repeat_enable;
uniform sampler2D ridge_strip : filter_linear_mipmap, repeat_enable;
uniform float evening : hint_range(0,1) = 0.0;
uniform float night : hint_range(0,1) = 0.0;

void sky(){
 vec3 day = texture(cloud_panorama, SKY_COORDS).rgb;
 float height = EYEDIR.y;
 float luminous = dot(min(day,vec3(2.0)),vec3(.24,.66,.10));
 // Preserve the cloud forms of the daylight sky; bring out cloud undersides after sunset.
 float cloud = smoothstep(-.29,.10,day.r-day.b*.76);
 float haze = exp(-max(height,0.0)*4.5);
 float azimuth = dot(normalize(EYEDIR.xz+vec2(.00001)),vec2(-.574,.819));
 float western = .34+.66*smoothstep(-.16,.93,azimuth);
 vec3 afterglow = mix(vec3(.11,.205,.37),vec3(.93,.48,.26),haze*western);
 afterglow = mix(afterglow,vec3(.34,.32,.39)+vec3(.48,.24,.16)*haze*western,cloud*.74);
 afterglow *= .63+.50*luminous;
 vec3 late = mix(vec3(.037,.074,.14),vec3(.17,.19,.23),haze)*(.78+.48*luminous);
 vec3 radiance=mix(mix(day,afterglow,evening),late,night);
 if(height>-.04 && height<.115){
  float strip_y=clamp((.115-height)/.155,0.,.999);
  vec4 tile=texture(ridge_strip,vec2(SKY_COORDS.x,strip_y));
  vec3 hazy=mix(vec3(.52,.66,.71),vec3(.30,.43,.405),tile.g);
  vec3 plum=mix(vec3(.39,.405,.48),vec3(.17,.24,.265),tile.g);
  vec3 dark=mix(vec3(.15,.19,.245),vec3(.068,.115,.12),tile.g);
  vec3 ridge=mix(mix(hazy,plum,evening),dark,night);
  ridge+=tile.r*mix(vec3(.042,.040,.027),vec3(1.50,.78,.36),max(evening*.62,night));
  float bottom=smoothstep(-.04,-.015,height);
  radiance=mix(radiance,ridge,tile.a*bottom);
 }
 COLOR=radiance*.74;
}
