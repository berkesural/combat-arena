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
	// vinyet
	col *= 1.0 - vignette * smoothstep(0.08, 0.55, r2 * 1.6);
	// film greni (karanlıkta daha belirgin)
	float n = hash(uv * vec2(1280.0, 720.0) + fract(TIME * 7.3) * 91.7) - 0.5;
	col += n * grain * (1.0 - lum * 0.6);
	COLOR = vec4(max(col, vec3(0.0)), 1.0);
}
