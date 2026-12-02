shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 번개 줄기 (연쇄 번개, 방전 방벽, 과부하 방출). RunVfx3D 가 꺾인 선을 카메라를 향한 띠로 그립니다.
// UV.x = 시작점에서의 거리(m), UV.y = 폭 방향 0~1. COLOR.rgb = 번개 색, COLOR.a = 세기.
// 하얀 심지 + 색 번짐, 빠르게 깜빡이며 마디마다 밝기가 다릅니다.

uniform float energy = 0.9;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float v = abs(UV.y * 2.0 - 1.0);
	float core = exp(-v * v * 60.0);
	float halo = pow(clamp(1.0 - v, 0.0, 1.0), 2.5);
	float seg = hash(floor(UV.x * 3.0) + floor(TIME * 30.0) * 7.13);
	float flick = 0.7 + 0.3 * seg;
	vec3 c = COLOR.rgb * halo * 0.6 + mix(COLOR.rgb, vec3(1.0), 0.35) * core;
	ALBEDO = c * energy * flick;
	ALPHA = clamp(COLOR.a, 0.0, 1.0);
}
