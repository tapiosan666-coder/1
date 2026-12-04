shader_type spatial;
global uniform float mall_season;
uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
    float season = clamp(floor(mall_season + 0.5), 0.0, 3.0);
    ALBEDO = texture(sheet, UV + vec2(season * 0.25, 0.0)).rgb;
    ROUGHNESS = 0.72;
}
