shader_type canvas_item;
// Son işlem (3D'nin üstünde, HUD'un altında): hafif keskinleştirme, kenarlarda renk sapması,
// gölgelerde soğuk / ışıklarda sıcak renk ayrımı, vinyet ve canlı film greni. Karanlık retro arena havası.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.42;
uniform float grain = 0.045;
uniform float aberration = 0.0016;
uniform float sharpen = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.86, 0.92, 1.06);
uniform vec3 light_tint : source_color = vec3(1.06, 0.98, 0.9);
uniform float ink = 0.0;        // öldürme anı: bir anlık siyah-beyaz mürekkep (manga) karesi + hız çizgileri
uniform float hurt = 0.0;       // hasar: kenarlardan içeri kırmızı çatlaklar
uniform float desat = 0.0;      // harita sanat tarzı: renk soldurma (beton haritası)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 off = c * aberration * (0.4 + r2 * 4.0);
	vec3 col;
	col.r = texture(screen, uv + off).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - off).b;
	// keskinleştirme (yumuşak süzmenin bulanıklığını telafi eder)
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 blur = (texture(screen, uv + vec2(px.x, 0)).rgb + texture(screen, uv - vec2(px.x, 0)).rgb
			+ texture(screen, uv + vec2(0, px.y)).rgb + texture(screen, uv - vec2(0, px.y)).rgb) * 0.25;
	col += (col - blur) * sharpen;
	// gölge / ışık renk ayrımı
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col *= mix(shadow_tint, light_tint, smoothstep(0.08, 0.6, lum));
	lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(lum) * vec3(1.02, 1.0, 0.97), desat);
	float ang = atan(c.y, c.x);
	float rad = length(c * vec2(1.78, 1.0));
	// hasar: kenarda çatlak desenli kırmızı (açıya göre kırık uzunluklar)
	if (hurt > 0.001) {
		float shard = hash(vec2(floor(ang * 14.0), 3.1)) * 0.22 + hash(vec2(floor(ang * 41.0), 7.7)) * 0.08;
		float edge = smoothstep(0.62 - shard - hurt * 0.25, 0.95 - shard, rad);
		col = mix(col, vec3(0.55, 0.02, 0.03) + col * 0.25, clamp(edge * hurt * 1.4, 0.0, 0.85));
	}
	// öldürme: mürekkep karesi
	if (ink > 0.001) {
		float n2 = hash(floor(uv * vec2(320.0, 180.0)));
		float paper = step(0.33 + (n2 - 0.5) * 0.12, lum);
		float lines = step(0.82, hash(vec2(floor(ang * 70.0), floor(TIME * 24.0)))) * smoothstep(0.12, 0.5, rad);
		vec3 manga = mix(vec3(0.03, 0.025, 0.03), vec3(0.96, 0.94, 0.88), paper);
		manga = mix(manga, vec3(0.03), lines * paper);
		manga = mix(manga, vec3(0.96, 0.94, 0.88), lines * (1.0 - paper));
		col = mix(col, manga, ink);
	}
	// vinyet
	col *= 1.0 - vignette * smoothstep(0.08, 0.55, r2 * 1.6);
	// film greni (karanlıkta daha belirgin)
	float n = hash(uv * vec2(1280.0, 720.0) + fract(TIME * 7.3) * 91.7) - 0.5;
	col += n * grain * (1.0 - lum * 0.6);
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
