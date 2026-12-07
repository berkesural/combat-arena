shader_type spatial;
// Rakip okunurluğu: kenarlarda (fresnel) ince kırmızı parlama, gölgeli/karanlık haritada silüet seçilsin.
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec3 rim_color : source_color = vec3(1.0, 0.22, 0.12);
uniform float power = 1.7;
uniform float strength = 1.5;

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = rim_color * f * strength;
}
