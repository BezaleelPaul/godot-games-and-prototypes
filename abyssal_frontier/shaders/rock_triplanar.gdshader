shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// Triplanar rock: macro + micro albedo, normal, cavity AO and roughness.
// The shell has no UVs, so everything is projected in world space and blended
// by the geometric normal.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform float macro_scale = 0.030;
uniform float micro_scale = 0.34;
uniform float normal_strength = 0.95;
uniform float sand_amount = 0.72;
uniform float texture_gain = 1.0;
uniform vec3 fog_col : source_color = vec3(0.012, 0.045, 0.058);
uniform float fog_start = 10.0;
uniform float fog_end = 66.0;

varying vec3 v_world;
varying vec3 v_col;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR.rgb;
}

void fragment() {
	// Two-sided geometric normal: whichever face is visible is lit from its
	// own side, so mirrored or inverted triangles never go black.
	vec3 gn = normalize(cross(dFdx(v_world), dFdy(v_world)));
	vec3 to_cam = CAMERA_POSITION_WORLD - v_world;
	if (dot(gn, to_cam) < 0.0) {
		gn = -gn;
	}

	vec3 w = pow(abs(gn), vec3(5.0));
	w /= max(w.x + w.y + w.z, 1e-4);

	vec2 ux = v_world.zy;
	vec2 uy = v_world.xz;
	vec2 uz = v_world.xy;

	// Macro colour carries the formation; the micro sample adds the fine
	// value break-up that stops big facets reading as painted plastic.
	vec3 a_macro = texture(albedo_tex, ux * macro_scale).rgb * w.x
		+ texture(albedo_tex, uy * macro_scale).rgb * w.y
		+ texture(albedo_tex, uz * macro_scale).rgb * w.z;

	// Detail pass reads from the dominant plane only: one sample instead of
	// three, which matters on weak GPUs and is invisible on rough rock.
	vec3 an = abs(gn);
	vec2 uv_dom;
	vec3 t_dom;
	vec3 b_dom;
	if (an.x >= an.y && an.x >= an.z) {
		uv_dom = ux;
		t_dom = vec3(0.0, 0.0, 1.0);
		b_dom = vec3(0.0, 1.0, 0.0);
	} else if (an.y >= an.z) {
		uv_dom = uy;
		t_dom = vec3(1.0, 0.0, 0.0);
		b_dom = vec3(0.0, 0.0, 1.0);
	} else {
		uv_dom = uz;
		t_dom = vec3(1.0, 0.0, 0.0);
		b_dom = vec3(0.0, 1.0, 0.0);
	}

	vec3 tn = texture(normal_tex, uv_dom * macro_scale).xyz * 2.0 - 1.0;
	float relief = clamp(length(tn.xy), 0.0, 1.0);
	vec3 albedo = a_macro * (0.80 + 0.55 * relief) * v_col * texture_gain;

	// Sediment settles on up-facing interior surfaces.
	float up = smoothstep(0.18, 0.78, gn.y);
	vec3 sand = texture(sand_tex, uv_dom * macro_scale * 1.7).rgb;
	albedo = mix(albedo, sand * v_col * texture_gain, up * sand_amount);

	vec3 N = normalize(gn + (t_dom * tn.x + b_dom * tn.y) * normal_strength);

	float ao = texture(ao_tex, uv_dom * macro_scale).r;
	albedo *= mix(1.0, ao, 0.55);

	float rough = texture(rough_tex, uv_dom * macro_scale * 2.0).r;

	float dist = length(to_cam);
	float fog = smoothstep(fog_start, fog_end, dist);
	ALBEDO = mix(albedo, fog_col, fog * 0.78);
	EMISSION = fog_col * fog * 0.65;
	ROUGHNESS = clamp(rough + 0.18, 0.55, 1.0);
	METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);

	AO = mix(1.0, ao, 0.6);
	AO_LIGHT_AFFECT = 0.35;
}
