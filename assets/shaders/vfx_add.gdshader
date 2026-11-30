shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 이펙트용 가산 발광 판 (총구 섬광, 불꽃, 탄 꼬리, 바닥 섬광). 텍스처 없이 UV로 모양을 만듭니다.
// 인스턴스 색(COLOR)의 rgb = 빛 색, a = 밝기. energy 를 1보다 크게 주면 화면 발광(glow)에 걸립니다.
// shape 0 = 부드러운 점, 1 = 꼬리(UV.x 0 끝 → 1 머리), 2 = 네 갈래 별빛

uniform int shape = 0;
uniform float energy = 2.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	if (shape == 0) {
		float d = length(p);
		a = pow(clamp(1.0 - d, 0.0, 1.0), 1.8);
	} else if (shape == 1) {
		float across = 1.0 - abs(p.y);
		a = pow(clamp(across, 0.0, 1.0), 1.4) * pow(UV.x, 1.6) * smoothstep(1.0, 0.9, UV.x);
	} else {
		float d = length(p);
		float star = max(pow(clamp(1.0 - abs(p.x) * 6.0, 0.0, 1.0), 1.5) * (1.0 - abs(p.y)),
				pow(clamp(1.0 - abs(p.y) * 6.0, 0.0, 1.0), 1.5) * (1.0 - abs(p.x)));
		a = max(star, pow(clamp(1.0 - d * 1.6, 0.0, 1.0), 2.0));
	}
	ALBEDO = COLOR.rgb * energy;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
