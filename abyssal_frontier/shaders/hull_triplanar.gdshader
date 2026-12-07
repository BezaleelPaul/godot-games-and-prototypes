shader_type spatial;
render_mode cull_back, diffuse_burley;

// Painted-metal hull. Triplanar so the exported GLB needs no UVs, with
// dominant-plane detail, chipped-paint metalness and a cold Fresnel rim that
// separates the boat from the water.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_tex : filter_linear_mipmap, repeat_enable;

uniform float tex_scale = 0.36;
uniform float normal_strength = 0.8;
uniform vec3 rim_col : source_color = vec3(0.30, 0.68, 0.82);
uniform float rim = 0.32;
uniform float paint_gain = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-4);

	vec2 ux = v_world.zy;
	vec2 uy = v_world.xz;
	vec2 uz = v_world.xy;

	vec3 albedo = texture(albedo_tex, ux * tex_scale).rgb * w.x
		+ texture(albedo_tex, uy * tex_scale).rgb * w.y
		+ texture(albedo_tex, uz * tex_scale).rgb * w.z;
	albedo *= paint_gain;

	float ao = texture(ao_tex, ux * tex_scale).r * w.x
		+ texture(ao_tex, uy * tex_scale).r * w.y
		+ texture(ao_tex, uz * tex_scale).r * w.z;
	albedo *= mix(0.40, 1.0, ao);

	// Detail from the dominant plane only: cheap and invisible on a hull.
	vec3 an = abs(wn);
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

	vec3 tn = texture(normal_tex, uv_dom * tex_scale).xyz * 2.0 - 1.0;
	vec3 N = normalize(wn + (t_dom * tn.x + b_dom * tn.y) * normal_strength);

	ROUGHNESS = clamp(texture(rough_tex, uv_dom * tex_scale).r, 0.12, 1.0);
	METALLIC = texture(metal_tex, uv_dom * tex_scale).r;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
	ALBEDO = albedo;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_col * fres * rim;
	AO = mix(1.0, ao, 0.5);
	AO_LIGHT_AFFECT = 0.25;
}
