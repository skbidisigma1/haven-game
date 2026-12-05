shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
// 0 = clean, 1 = falling apart. Animate this.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
// 0 = normal, 1 = fully black. Animate this at the very end.
uniform float black : hint_range(0.0, 1.0) = 0.0;

float rand(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float t = floor(TIME * 12.0);          // new glitch pattern 12 times a second
	float band = floor(uv.y * 40.0);       // screen cut into 40 strips
	// Some strips jump sideways.
	if (rand(vec2(band, t)) < amount * 0.6)
		uv.x += (rand(vec2(t, band)) - 0.5) * 0.15 * amount;
	// Red and blue pull apart.
	float split = 0.01 * amount;
	vec3 col = vec3(
		texture(screen_tex, uv + vec2(split, 0.0)).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - vec2(split, 0.0)).b);
	// Black blocks eat the screen, more and more as amount rises.
	vec2 block = floor(SCREEN_UV * vec2(16.0, 9.0));
	if (rand(block + t) < amount * amount * 0.8) col = vec3(0.0);
	COLOR = vec4(mix(col, vec3(0.0), black), 1.0);
}