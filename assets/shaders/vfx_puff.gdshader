shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// 로우폴리 연기·불덩이 (면 법선이 평평한 20면체, RunVfx3D 가 만듦). 인스턴스 색 rgb = 색, a = 불투명도.
// INSTANCE_CUSTOM.r = 자체 발광 세기 (불덩이 1 이상, 연기 0).

varying float v_emit;

void vertex() {
	v_emit = INSTANCE_CUSTOM.r;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * v_emit;
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a;
}
