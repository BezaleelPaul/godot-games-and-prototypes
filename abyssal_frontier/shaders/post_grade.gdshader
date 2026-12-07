shader_type canvas_item;
render_mode unshaded;

// Screen-space grade for the 3D viewport. Sits on a CanvasLayer below the HUD,
// so the interface stays crisp while the world gets film treatment.
//
// No glow/SSAO on the Compatibility renderer, so the lens character is built
// here: edge aberration, split-tone tint, contrast, vignette and grain.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

uniform float contrast = 1.08;
uniform float saturation = 0.90;
uniform float aberration = 1.0;
uniform float vignette = 0.45;
uniform float grain = 0.020;
uniform float lift = 0.004;
uniform vec3 tint = vec3(1.0);
uniform vec3 shadow_tint = vec3(0.92, 0.99, 1.04);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);

	// Lateral chromatic aberration, stronger at the edges.
	vec2 off = c * 0.0028 * aberration;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;

	col = (col - 0.5) * contrast + 0.5 + lift;

	float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(l), col, saturation);

	// Cold shadows, untouched highlights: the trench reads deep, not tinted.
	col *= mix(shadow_tint, vec3(1.0), smoothstep(0.0, 0.55, l));
	col *= tint;

	float v = clamp(length(c) * 1.45, 0.0, 1.0);
	col *= 1.0 - vignette * pow(v, 2.3);

	float g = hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 91.7);
	col += (g - 0.5) * grain;

	COLOR = vec4(col, 1.0);
}
