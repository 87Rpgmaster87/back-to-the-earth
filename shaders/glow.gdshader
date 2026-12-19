shader_type canvas_item;
render_mode blend_add, unshaded;

// Night bioluminescence: emissive layer, fades in with darkness.
uniform float strength : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb * c.a * strength, 1.0);
}
