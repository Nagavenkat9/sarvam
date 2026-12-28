shader_type canvas_item;
render_mode unshaded;

// VeerOS kit box: rounded rectangle with vertical gradient, border, inner glow,
// glossy top band, dotted focus rectangle and optional dim. Drawn crisp at any scale.

uniform vec2 box_size = vec2(100.0, 30.0);
uniform float r_tl = 0.0;
uniform float r_tr = 0.0;
uniform float r_br = 0.0;
uniform float r_bl = 0.0;
uniform vec4 col_top : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 col_mid : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 col_bottom : source_color = vec4(0.925, 0.922, 0.902, 1.0);
uniform float mid_pos = 0.5;
uniform vec4 border_col : source_color = vec4(0.0, 0.235, 0.455, 1.0);
uniform float border_w = 1.0;
uniform vec4 border2_col : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float border2_w = 0.0;
uniform vec4 glow_col : source_color = vec4(1.0, 0.6, 0.1, 0.0);
uniform float glow_w = 0.0;
uniform vec4 gloss_col : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float gloss_h = 0.0;
uniform float gloss_radius = 0.0;
uniform float gloss_alpha = 1.0;
uniform float focus = 0.0;
uniform float focus_inset = 3.0;
uniform vec4 focus_col : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float top_line = 0.0;
uniform vec4 top_line_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float alpha = 1.0;
uniform float dim = 0.0;

float sd_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float corner_r(vec2 p) {
	if (p.x < 0.0) {
		return p.y < 0.0 ? r_tl : r_bl;
	}
	return p.y < 0.0 ? r_tr : r_br;
}

void fragment() {
	vec2 px = UV * box_size;
	vec2 p = px - box_size * 0.5;
	float r = corner_r(p);
	float d = sd_box(p, box_size * 0.5, r);
	float inside = clamp(0.5 - d, 0.0, 1.0);
	float t = clamp(UV.y, 0.0, 1.0);
	vec4 fill;
	if (col_mid.a > 0.0) {
		if (t < mid_pos) {
			fill = mix(col_top, col_mid, clamp(t / max(mid_pos, 0.001), 0.0, 1.0));
		} else {
			fill = mix(col_mid, col_bottom, clamp((t - mid_pos) / max(1.0 - mid_pos, 0.001), 0.0, 1.0));
		}
	} else {
		fill = mix(col_top, col_bottom, t);
	}
	vec3 col = fill.rgb;
	if (gloss_h > 0.0 && gloss_col.a > 0.0) {
		float gr = min(gloss_radius, gloss_h * 0.5);
		float gd = sd_box(vec2(p.x, px.y - gloss_h * 0.5), vec2(box_size.x * 0.5, gloss_h * 0.5), gr);
		float g = clamp(0.5 - gd, 0.0, 1.0);
		col = mix(col, gloss_col.rgb, gloss_col.a * g * gloss_alpha);
	}
	if (glow_w > 0.0 && glow_col.a > 0.0) {
		float g = clamp(1.0 + d / glow_w, 0.0, 1.0);
		g = g * g;
		col = mix(col, glow_col.rgb, glow_col.a * g);
	}
	if (top_line > 0.0) {
		float tl = clamp(1.0 - abs(px.y - (border_w + 0.5)) / 0.75, 0.0, 1.0);
		col = mix(col, top_line_col.rgb, top_line_col.a * tl * top_line);
	}
	if (border2_w > 0.0 && border2_col.a > 0.0) {
		float c = border_w + border2_w * 0.5;
		float b2 = clamp(1.0 - abs(-d - c) / (border2_w * 0.5 + 0.5), 0.0, 1.0);
		col = mix(col, border2_col.rgb, border2_col.a * b2);
	}
	float a = fill.a;
	if (border_w > 0.0 && border_col.a > 0.0) {
		float inset = clamp(0.5 - (d + border_w), 0.0, 1.0);
		float bm = clamp(inside - inset, 0.0, 1.0);
		col = mix(col, border_col.rgb, border_col.a * bm);
		a = max(a, border_col.a * bm);
	}
	if (focus > 0.5) {
		vec2 fp = px - vec2(focus_inset);
		vec2 fs = box_size - vec2(focus_inset * 2.0);
		float on_edge = 0.0;
		if (fp.x >= 0.0 && fp.y >= 0.0 && fp.x <= fs.x && fp.y <= fs.y) {
			float ex = min(fp.x, fs.x - fp.x);
			float ey = min(fp.y, fs.y - fp.y);
			if (min(ex, ey) < 1.0) {
				on_edge = 1.0;
			}
		}
		float dot = mod(floor(px.x) + floor(px.y), 2.0);
		if (on_edge > 0.5 && dot < 0.5) {
			col = focus_col.rgb;
			a = 1.0;
		}
	}
	col = mix(col, vec3(0.35, 0.35, 0.35), dim);
	COLOR = vec4(col, a * inside * alpha);
}
