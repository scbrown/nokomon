shader_type canvas_item;
// Only the outline of a creature that nobody has seen yet, filled with ink.

uniform vec4 ink : source_color = vec4(0.169, 0.129, 0.106, 1.0);

void fragment() {
	COLOR = vec4(ink.rgb, step(0.5, texture(TEXTURE, UV).a));
}
