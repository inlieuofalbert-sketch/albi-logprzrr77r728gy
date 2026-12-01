shader_type canvas_item;
// 32-bit look (Paint Pipeline / Style A-32): the 3D world is shown on a coarse
// pixel grid (~640x360 art pixels) by sampling the screen once per block.
// HUD CanvasLayers sit above this (layer >= 9), so UI text stays crisp.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float block = 3.0;   // screen pixels per art pixel
uniform bool enabled = true;

void fragment() {
	vec2 uv = SCREEN_UV;
	if (enabled) {
		vec2 b = block * SCREEN_PIXEL_SIZE;
		uv = (floor(SCREEN_UV / b) + 0.5) * b;
	}
	COLOR = vec4(texture(screen_tex, uv).rgb, 1.0);
}
