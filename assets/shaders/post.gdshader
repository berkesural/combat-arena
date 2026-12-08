shader_type canvas_item;
// Son işlem (3D'nin üstünde, HUD'un altında): hafif keskinleştirme, kenarlarda renk sapması,
// gölgelerde soğuk / ışıklarda sıcak renk ayrımı, vinyet ve canlı film greni. Karanlık retro arena havası.

uniform sampler2D screen : hint_screen_texture, filter_linear;   // mip gerekmez (her kare mip zinciri üretmek pahalı)
uniform float vignette = 0.42;
uniform float grain = 0.045;
uniform float aberration = 0.0016;
uniform float sharpen = 0.35;
uniform vec3 shadow_tint : source_color = vec3(0.86, 0.92, 1.06);
uniform vec3 light_tint : source_color = vec3(1.06, 0.98, 0.9);
uniform float ink = 0.0;        // öldürme anı: bir anlık siyah-beyaz mürekkep (manga) karesi + hız çizgileri
uniform float hurt = 0.0;       // hasar: kenarlardan içeri kırmızı çatlaklar
uniform float desat = 0.0;      // harita sanat tarzı: renk soldurma (beton haritası)
uniform float fx_on = 1.0;      // vinyet + gren + sapma (grafik ayarı); kapalıyken PS1 süzgeci yine çalışabilir
uniform float psx_h = 0.0;      // retro süzgeç: sanal dikey çözünürlük (0 = kapalı)
uniform float psx_levels = 48.0; // kanal başına renk basamağı (PS1: 32); titreme çok hafif, bant kırmaya yeter

// İri pikselin rengi: alanından 2x2 örnek ortalaması (ekran dokusunun mip'leri bulanıklaştırılmış
// olduğundan kullanılmaz; dört örnek hareket ederken kıpırtıyı keser, netliği bozmaz)
vec3 block(vec2 b, vec2 vres) {
	vec3 c = textureLod(screen, (b + vec2(0.25, 0.25)) / vres, 0.0).rgb;
	c += textureLod(screen, (b + vec2(0.75, 0.25)) / vres, 0.0).rgb;
	c += textureLod(screen, (b + vec2(0.25, 0.75)) / vres, 0.0).rgb;
	c += textureLod(screen, (b + vec2(0.75, 0.75)) / vres, 0.0).rgb;
	return c * 0.25;
}

// 4x4 Bayer düzenli titreme eşiği (-0.5..0.5)
float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[y * 4 + x]) / 16.0 - 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec3 col;
	vec2 vpix = vec2(0.0);
	if (psx_h > 0.5) {
		// Modern retro ölçekleme: her iri piksel kendi alanının ortalaması (mip, kıpırdamaz), iri pikseller
		// arası geçiş tek ekran pikseli genişliğinde yumuşatılır ("keskin çift doğrusal"): hareket ederken
		// kenarlar titremez ama pikseller net kalır.
		vec2 full = 1.0 / SCREEN_PIXEL_SIZE;
		vec2 vres = vec2(floor(psx_h * full.x / full.y), psx_h);
		vec2 p = uv * vres - 0.5;
		vec2 i0 = floor(p);
		vec2 f = p - i0;
		vec2 ppx = vres / full;                     // bir ekran pikselinin iri piksel cinsinden boyu
		vec2 w = clamp((f - 0.5) / max(ppx * 0.5, vec2(1e-4)) + 0.5, 0.0, 1.0);   // yarım ekran pikseli geçiş
		vec3 c00 = block(i0, vres);
		vec3 c10 = block(i0 + vec2(1.0, 0.0), vres);
		vec3 c01 = block(i0 + vec2(0.0, 1.0), vres);
		vec3 c11 = block(i0 + vec2(1.0, 1.0), vres);
		col = mix(mix(c00, c10, w.x), mix(c01, c11, w.x), w.y);
		vpix = floor(uv * vres);
	} else {
		vec2 off = c * aberration * (0.4 + r2 * 4.0) * fx_on;
		col.r = texture(screen, uv + off).r;
		col.g = texture(screen, uv).g;
		col.b = texture(screen, uv - off).b;
		// keskinleştirme (yumuşak süzmenin bulanıklığını telafi eder)
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 blur = (texture(screen, uv + vec2(px.x, 0)).rgb + texture(screen, uv - vec2(px.x, 0)).rgb
				+ texture(screen, uv + vec2(0, px.y)).rgb + texture(screen, uv - vec2(0, px.y)).rgb) * 0.25;
		col += (col - blur) * sharpen * fx_on;
	}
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
	col *= 1.0 - vignette * fx_on * smoothstep(0.08, 0.55, r2 * 1.6);
	// film greni (karanlıkta daha belirgin)
	float n = hash(uv * vec2(1280.0, 720.0) + fract(TIME * 7.3) * 91.7) - 0.5;
	col += n * grain * fx_on * (1.0 - lum * 0.6);
	// PS1: kanal başına 5 bit renk + iri piksellerde düzenli titreme (bant yerine desen)
	if (psx_h > 0.5) {
		// renk basamaklama + iri piksele sabit, düşük genlikli düzenli titreme (desen değil, bant kırıcı)
		float lv = psx_levels - 1.0;
		col = floor(max(col, vec3(0.0)) * lv + 0.5 + bayer4(vpix) * 0.5) / lv;
	}
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
