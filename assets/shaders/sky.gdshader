shader_type sky;
// Not: TIME kullanılmaz; kullanılırsa yansıma haritası her karede yeniden hesaplanır (pahalı).
// Gün batımı gökyüzü (skybox): sıcak ufuk, güneş diski ve halesi, güneşle aydınlanan bulutlar,
// ufukta uzak tepeler. Güneş yönü sahnedeki DirectionalLight'tan gelir (LIGHT0).

uniform vec3 top_color : source_color = vec3(0.22, 0.27, 0.45);
uniform vec3 mid_color : source_color = vec3(0.78, 0.5, 0.42);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.66, 0.38);
uniform vec3 hill_color : source_color = vec3(0.32, 0.24, 0.26);
uniform vec3 ground_color : source_color = vec3(0.16, 0.11, 0.09);
uniform vec3 cloud_tint : source_color = vec3(1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.4, 0.3, -0.8));
	float sd = max(dot(dir, sun_dir), 0.0);
	// gökyüzü degradesi
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.18, h));
	col = mix(col, top_color, smoothstep(0.15, 0.7, h));
	// güneş halesi ve diski
	col += horizon_color * pow(sd, 6.0) * 0.55 + vec3(1.0, 0.8, 0.55) * pow(sd, 48.0) * 0.8;
	col += vec3(1.0, 0.9, 0.7) * smoothstep(0.9993, 0.9997, sd) * 12.0;
	// bulutlar: yatay düzleme izdüşüm, güneşe bakan kenarlar parlak
	if (h > 0.0) {
		vec2 uv = dir.xz / (h + 0.12) * 0.55 + vec2(0.0);
		float c = fbm(uv * 1.6);
		float cover = smoothstep(0.52, 0.78, c) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.5, 0.9, h));
		vec3 cloud = mix(vec3(0.42, 0.3, 0.38), vec3(1.0, 0.68, 0.42), pow(sd, 3.0) * 0.8 + 0.2);
		col = mix(col, cloud * cloud_tint, cover * 0.85);
	}
	// ufukta uzak tepeler (azimuta göre gürültü)
	float az = atan(dir.x, dir.z);
	float hill = 0.015 + 0.045 * fbm(vec2(az * 2.2, 3.7)) + 0.02 * fbm(vec2(az * 7.0, 9.1));
	if (h < hill) {
		float haze = smoothstep(-0.05, hill, h);
		col = mix(hill_color, mix(hill_color, horizon_color, 0.45), haze);
	}
	if (h < -0.02) {
		col = mix(col, ground_color, smoothstep(-0.02, -0.2, h));
	}
	COLOR = col;
}
