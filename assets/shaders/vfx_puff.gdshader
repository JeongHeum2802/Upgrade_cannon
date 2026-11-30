shader_type spatial;
render_mode depth_draw_opaque, cull_back, diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// 로우폴리 연기·불덩이 (면 법선이 평평한 20면체, RunVfx3D 가 만듦). 인스턴스 색 rgb = 색. 불투명하고, 사라질 때는 쪼그라듭니다 (RunVfx3D 의 pop).
// INSTANCE_CUSTOM.r = 자체 발광 세기 (불덩이 1 이상, 연기 0).

varying float v_emit;

void vertex() {
	v_emit = INSTANCE_CUSTOM.r;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * v_emit;
	ROUGHNESS = 1.0;
}
