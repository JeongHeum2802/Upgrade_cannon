shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 바닥에 남는 그을음 자국 (가장자리가 부드러운 어두운 원). 인스턴스 색 a = 진하기.

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	// 가장자리를 살짝 들쭉날쭉하게 (각도에 따른 굴곡)
	float ang = atan(p.y, p.x);
	float edge = 0.82 + 0.08 * sin(ang * 5.0) + 0.05 * sin(ang * 9.0 + 1.3);
	float a = 1.0 - smoothstep(edge * 0.35, edge, d);
	ALBEDO = COLOR.rgb;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
