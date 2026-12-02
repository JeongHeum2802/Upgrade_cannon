shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 레이저·레일건 광선 띠. RunView3D 가 카메라를 향한 띠로 그립니다.
// UV.x = 시작점에서의 거리(m, 흐르는 무늬), UV.y = 폭 방향 0~1. COLOR.rgb = 광선 색, COLOR.a = 세기.
// 하얀 심지 + 색 테두리 + 바깥 번짐, 에너지가 앞으로 흐르는 무늬와 가는 떨림이 있습니다.

uniform float energy = 1.25;
uniform float flow_speed = 10.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void fragment() {
	float t = TIME * flow_speed;
	// 폭 방향 떨림: 심지가 살짝 좌우로 흔들림
	float wob = (noise1(UV.x * 2.3 - t * 0.7) - 0.5) * 0.12;
	float v = abs((UV.y + wob) * 2.0 - 1.0);
	float core = exp(-v * v * 90.0);
	float inner = exp(-v * v * 10.0);
	float halo = pow(clamp(1.0 - abs(UV.y * 2.0 - 1.0), 0.0, 1.0), 2.2);
	float flow = 0.5 + 0.5 * noise1(UV.x * 2.5 - t);
	float pulse = 0.5 + 0.5 * sin(UV.x * 9.0 - t * 1.8);
	// 시작점 0.25m 안에서 부드럽게 켜짐
	float start = smoothstep(0.0, 0.25, UV.x);
	float body = halo * (0.12 + 0.18 * flow) + inner * (0.5 + 0.5 * pulse * flow);
	vec3 c = COLOR.rgb * body * 1.3 + mix(COLOR.rgb, vec3(1.0), 0.35) * core * (1.1 + 0.4 * pulse);
	ALBEDO = c * energy;
	ALPHA = clamp(COLOR.a * start, 0.0, 1.0);
}
