shader_type spatial;
render_mode diffuse_lambert_wrap;
// 정점 색 모델을 밝기만 남기고 다른 색으로 물들입니다 (대포 차체 색, 과열 표시).

uniform vec4 tint : source_color = vec4(1.0);
uniform float recolor : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 c = COLOR.rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	ALBEDO = mix(c, tint.rgb * clamp(lum * 2.2, 0.0, 1.2), recolor);
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
}
