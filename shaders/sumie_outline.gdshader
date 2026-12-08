shader_type spatial;
render_mode cull_front, unshaded;

// Sumi-e Inverted-Hull Ink Outline Pass (attach as material next_pass)
// Gives ninjas and focal architectural pieces crisp brush-ink silhouettes from top-down camera.

uniform vec4 outline_color : source_color = vec4(0.03, 0.04, 0.06, 1.0);
uniform float outline_width : hint_range(0.0, 0.08) = 0.022;

void vertex() {
	VERTEX += normalize(NORMAL) * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
