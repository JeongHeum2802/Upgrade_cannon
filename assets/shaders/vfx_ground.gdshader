shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// 바닥에 눕힌 발광 무늬 (스킬·모듈 연출). RunVfx3D 의 GROUND 판에 그립니다. 텍스처 없이 UV로 모양을 만듭니다.
// 인스턴스 색 rgb = 빛 색, a = 세기. INSTANCE_CUSTOM: r = 모양별 값(진행도 등), g = 나이 0~1, b = 모양 번호.
// 모양: 0 충격파 고리, 1 조준경, 2 소용돌이, 3 전기 고리, 4 은은한 원판, 5 서리 별, 6 점선 영역 고리, 7 육각 방벽 무늬

uniform float energy = 1.3;

varying vec4 v_c;

void vertex() {
	v_c = INSTANCE_CUSTOM;
}

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

float band(float d, float center, float width) {
	float x = (d - center) / width;
	return exp(-x * x);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ang = atan(p.y, p.x);
	float shape = floor(v_c.b + 0.5);
	float val = v_c.r;
	float age = v_c.g;
	float a = 0.0;
	vec3 col = COLOR.rgb;
	if (shape < 0.5) {
		// 충격파 고리: 바깥 테두리가 밝고 안쪽으로 옅게 번짐. 나이가 들수록 가늘어짐
		float w = mix(0.16, 0.05, age);
		float edge = band(d, 0.9, w);
		float wake = smoothstep(0.0, 0.9, d) * (1.0 - smoothstep(0.88, 0.95, d)) * 0.22;
		float brk = 0.75 + 0.25 * noise1(ang * 6.0 + val * 13.0);
		a = (edge * brk + wake) * (1.0 - age * 0.4);
	} else if (shape < 1.5) {
		// 조준경: 바깥 고리 + 돌아가는 눈금 4개 + 진행도(val)만큼 조여드는 안쪽 고리
		float rot = ang + TIME * 1.6;
		float outer = band(d, 0.92, 0.035);
		float ticks = step(0.8, abs(cos(rot * 2.0))) * band(d, 0.78, 0.06);
		float inner = band(d, max(0.06, 0.9 * (1.0 - val)), 0.04);
		float dash = step(0.5, fract(rot * 3.0 / 3.14159)) * band(d, 0.62, 0.02) * 0.6;
		float fill = (1.0 - smoothstep(0.0, 0.92, d)) * 0.12 * (0.5 + val);
		a = outer + ticks * 0.9 + inner * 0.8 + dash + fill;
	} else if (shape < 2.5) {
		// 소용돌이: 안쪽으로 감겨 들어가는 팔 4개
		float sw = ang * 4.0 + log(max(d, 0.02)) * 7.0 + TIME * 7.0;
		float arms = pow(0.5 + 0.5 * sin(sw), 3.0);
		float fall = smoothstep(1.0, 0.55, d) * smoothstep(0.0, 0.25, d);
		float rim = band(d, 0.95, 0.04) * 0.8;
		float core = exp(-d * d * 40.0) * 0.9;
		a = arms * fall * 0.85 + rim + core;
	} else if (shape < 3.5) {
		// 전기 고리: 각도마다 떨리는 가는 고리 두 줄
		float t = TIME * 18.0;
		float j1 = (noise1(ang * 9.0 + t) - 0.5) * 0.08;
		float j2 = (noise1(ang * 13.0 - t * 1.3 + 7.0) - 0.5) * 0.1;
		float r1 = band(d, 0.92 + j1, 0.018);
		float r2 = band(d, 0.86 + j2, 0.012) * 0.7;
		float flick = 0.6 + 0.4 * noise1(ang * 3.0 + t * 0.5);
		float glow = band(d, 0.9, 0.12) * 0.25;
		a = (r1 + r2) * flick + glow;
	} else if (shape < 4.5) {
		// 은은한 원판: 가운데가 밝고 가장자리로 사라짐 (val = 테두리 고리 세기)
		float disk = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
		a = disk * 0.6 + band(d, 0.9, 0.05) * val;
	} else if (shape < 5.5) {
		// 서리 별: 가늘게 뻗은 얼음 금 6갈래 + 가운데 빛
		float spikes = pow(abs(cos(ang * 3.0)), 40.0) + 0.5 * pow(abs(cos(ang * 3.0 + 0.52)), 60.0);
		float len = smoothstep(1.0, 0.1, d);
		float core = exp(-d * d * 18.0);
		float ringf = band(d, 0.55 + 0.4 * age, 0.04) * 0.5;
		a = spikes * len + core * 0.8 + ringf;
		col = mix(col, vec3(1.0), core * 0.5);
	} else if (shape < 6.5) {
		// 점선 영역 고리: 천천히 도는 점선 테두리 + 옅은 안쪽 (val = 안쪽 채움)
		float rot = ang + TIME * 0.8;
		float dash = step(0.35, fract(rot * 12.0 / 6.28318));
		float rim = band(d, 0.93, 0.03) * dash;
		float rim2 = band(d, 0.97, 0.012) * 0.6;
		float fill = (1.0 - smoothstep(0.6, 0.95, d)) * 0.08 + smoothstep(0.5, 0.95, d) * (1.0 - smoothstep(0.95, 1.0, d)) * 0.18;
		a = rim + rim2 + fill * (0.5 + val);
	} else {
		// 육각 방벽 무늬: 벌집 선 + 테두리 (방어막 바닥)
		vec2 q = p * 4.0;
		vec2 r = vec2(1.0, 1.732);
		vec2 h = r * 0.5;
		vec2 ga = mod(q, r) - h;
		vec2 gb = mod(q - h, r) - h;
		vec2 g = dot(ga, ga) < dot(gb, gb) ? ga : gb;
		vec2 ag = abs(g);
		float hexd = max(dot(ag, normalize(vec2(1.0, 1.732))), ag.x);
		float line = smoothstep(0.42, 0.5, hexd);
		float mask = 1.0 - smoothstep(0.75, 0.95, d);
		float pulse = 0.6 + 0.4 * sin(TIME * 3.0 - d * 6.0);
		a = line * mask * 0.45 * pulse + band(d, 0.93, 0.04) + (1.0 - smoothstep(0.0, 0.95, d)) * 0.08;
	}
	ALBEDO = col * energy;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
