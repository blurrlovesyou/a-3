shader_type canvas_item;
render_mode unshaded;
uniform sampler2D chroma : filter_linear, repeat_disable;
uniform int encoding = 0;
uniform int effect = 0;
uniform bool mirrored = true;
uniform bool grid = false;
uniform vec2 crop = vec2(1.0);

float heart(vec2 p) {
	p.y = -p.y;
	p.x = abs(p.x);
	return 1.0 - step(0.86, length(vec2(p.x, p.y - 0.72 * sqrt(p.x) + 0.17)));
}

float glint(vec2 p) {
	p = abs(p);
	return 1.0 - step(1.0, sqrt(p.x) + sqrt(p.y));
}

void fragment() {
	vec2 uv = UV;
	int fx = effect;
	if (grid) {
		ivec2 cell = ivec2(floor(uv * 3.0));
		fx = cell.y * 3 + cell.x;
		uv = fract(uv * 3.0);
	}
	vec2 p = (uv - 0.5) * vec2(1.333333, 1.0);
	float r = length(p);
	vec2 q = p;
	if (fx == 3) {
		q *= mix(0.36, 1.0, smoothstep(0.0, 0.5, r));
	} else if (fx == 4) {
		q.x = (abs(uv.x - 0.5) * 2.0 - 0.5) * 1.333333;
	} else if (fx == 5) {
		float a = 3.8 * (1.0 - smoothstep(0.0, 0.50, r));
		q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q;
	} else if (fx == 6) {
		q = (floor(q * 60.0) + 0.5) / 60.0;
	} else if (fx == 7) {
		q = (fract(uv * 2.0) - 0.5) * vec2(1.333333, 1.0);
	}
	if (mirrored) { q.x = -q.x; }
	vec2 st = clamp(q * vec2(0.75, 1.0) * crop + 0.5, vec2(0.001), vec2(0.999));
	vec3 c = texture(TEXTURE, st).rgb;
	if (encoding == 1) {
		c = vec3(c.r);
	} else if (encoding >= 2) {
		vec2 cb = (encoding == 3 ? texture(chroma, st).rg : c.gb) - 0.5;
		c = clamp(vec3(c.r + 1.402 * cb.y, c.r - 0.344136 * cb.x - 0.714136 * cb.y, c.r + 1.772 * cb.x), 0.0, 1.0);
	}
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	if (fx == 1 || fx == 2) {
		c = fx == 1 ? c * vec3(1.04, 0.86, 0.90) + vec3(0.09, 0.055, 0.085) : mix(c, vec3(y), 0.15) * vec3(0.88, 0.90, 1.08) + vec3(0.07, 0.07, 0.12);
		vec2 tiles = uv * vec2(8.0, 6.0);
		vec2 id = floor(tiles);
		float seed = fract(sin(dot(id, vec2(24.41, 79.28))) * 417.64);
		vec2 d = fract(tiles) - 0.5 + 0.12 * vec2(sin(seed * 26.0), cos(seed * 46.0));
		if (abs(p.x) > 0.47 || abs(p.y) > 0.33) {
			float s = 0.18 + 0.12 * seed + 0.035 * sin(TIME * 3.0 + seed * 18.0);
			d = floor(d * 32.0 + 0.5) / 32.0;
			if (fx == 1 && seed > 0.27) {
				c = mix(c, vec3(1.0, 0.96, 0.94), heart(d / (s + 0.055)));
				c = mix(c, mix(vec3(1.0, 0.17, 0.40), vec3(1.0, 0.68, 0.8), seed), heart(d / s));
			} else {
				c = mix(c, vec3(1.0, 0.98, 0.71), glint(d / (s * 1.2)));
				c = mix(c, vec3(1.0), glint((d - vec2(0.23, -0.21)) / 0.11));
			}
		}
	} else if (fx == 6) {
		c = floor(c * 5.0 + 0.5) / 5.0;
	} else if (fx == 7) {
		vec3 low = uv.y < 0.5 ? vec3(0.26, 0.05, 0.35) : vec3(0.04, 0.15, 0.36);
		vec3 high = uv.x < 0.5 ? vec3(1.0, 0.88, 0.25) : vec3(0.35, 1.0, 0.91);
		if (uv.y > 0.5) { high = uv.x < 0.5 ? vec3(1.0, 0.42, 0.69) : vec3(1.0, 0.66, 0.39); }
		c = mix(low, high, floor(clamp(y * 1.3, 0.0, 1.0) * 4.0) / 4.0);
	} else if (fx == 8) {
		c = vec3(smoothstep(0.045, 0.95, y)) * vec3(1.0, 0.97, 0.91) * (1.0 - 0.45 * r * r) + vec3(0.05, 0.04, 0.065);
	}
	COLOR = vec4(c, 1.0);
}
