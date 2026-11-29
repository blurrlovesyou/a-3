shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec4 dark_color : source_color = vec4(0.06, 0.07, 0.09, 1.0);
uniform vec4 mid_color : source_color = vec4(0.16, 0.18, 0.22, 1.0);
uniform vec2 scroll_speed = vec2(0.03, 0.015);
uniform float noise_scale = 1.5;
uniform float edge_softness = 2.2;
uniform float opacity = 0.9;

void fragment() {
	vec2 uv1 = UV * noise_scale + TIME * scroll_speed;
	vec2 uv2 = UV * (noise_scale * 2.1) - TIME * (scroll_speed * 0.7);

	float n1 = texture(cloud_noise, uv1).r;
	float n2 = texture(cloud_noise, uv2).r;
	float cloud = clamp((n1 * 0.65 + n2 * 0.35), 0.0, 1.0);

	// Soften silhouette edges so the box corners do not read as hard polygons
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel_fade = pow(ndotv, edge_softness);

	ALBEDO = mix(dark_color.rgb, mid_color.rgb, smoothstep(0.35, 0.85, cloud));
	ROUGHNESS = 0.95;
	ALPHA = smoothstep(0.25, 0.75, cloud) * fresnel_fade * opacity;
}