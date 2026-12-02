shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
// 반투명 발광 껍질: 0 = 방어막 구 (가장자리만 빛나고 육각 무늬가 흐름), 1 = 빛기둥 (위로 갈수록 사라지고 띠가 올라감).
// tint.rgb = 색, tint.a = 세기 (RunVfx3D 가 매 프레임 정함).

uniform vec4 tint : source_color = vec4(1.0);
uniform int mode = 0;
uniform float energy = 1.2;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float a = 0.0;
	if (mode == 0) {
		vec3 n = normalize(v_local);
		float lat = asin(clamp(n.y, -1.0, 1.0));
		float lon = atan(n.z, n.x);
		vec2 q = vec2(lon * 3.0, lat * 6.0 - TIME * 0.8);
		vec2 g = abs(fract(q) - 0.5);
		float grid = smoothstep(0.42, 0.5, max(g.x, g.y));
		float bottom = smoothstep(-0.05, 0.25, n.y);
		a = (fres * 0.9 + grid * 0.25 * (0.4 + fres)) * bottom + 0.03;
	} else {
		float h = clamp(v_local.y + 0.5, 0.0, 1.0); // 높이 1 원기둥 (가운데 원점)
		float fade = pow(1.0 - h, 1.5);
		float bands = 0.65 + 0.35 * sin(h * 30.0 - TIME * 8.0);
		a = (0.25 + fres * 0.9) * fade * bands;
	}
	ALBEDO = tint.rgb * energy;
	ALPHA = clamp(a * tint.a, 0.0, 1.0);
}
