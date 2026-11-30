shader_type spatial;
render_mode diffuse_lambert_wrap;
// 몬스터 MultiMesh 공용 셰이더.
// 정점 색(모델 색) x INSTANCE_CUSTOM.rgb(상태 색조), INSTANCE_CUSTOM.a = 피격 번쩍임.

uniform float glow = 0.0;

varying vec4 v_tint;

void vertex() {
	v_tint = INSTANCE_CUSTOM;
}

void fragment() {
	vec3 base = COLOR.rgb * v_tint.rgb;
	ALBEDO = mix(base, vec3(1.0), v_tint.a * 0.8);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	EMISSION = base * glow + vec3(v_tint.a * 0.6);
}
