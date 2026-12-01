shader_type spatial;
// Projected paint (Locked Game Spec §6 step 4, Paint Pipeline Lock v1).
// Every painted chunk is projected onto the blockout from the exact camera it was
// captured with. Where chunks overlap, the chunk whose centre is closest wins, with only a
// very thin blend at the seam (seam_blend). A wide cross-fade ghosts details (doubled tile
// lines) whenever two paintings disagree by a few pixels.
// Unshaded: the painting carries its own baked lighting. Surfaces no chunk covers
// fall back to the blockout's grey colour.
render_mode unshaded, cull_back;

const int MAX_CHUNKS = 32;

uniform sampler2DArray paints : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 proj[MAX_CHUNKS];          // view-projection of each chunk's capture camera
uniform int chunk_count = 0;
uniform float seam_blend = 0.015;      // NDC width of the blend at a seam (0 = hard cut)
uniform float paint_strength = 1.0;     // 0 = show blockout colours (Ctrl+O toggles)
uniform float void_height = 2.5;        // uncovered surfaces above this fade into the dark sewer void
uniform vec3 void_color : source_color = vec3(0.03, 0.03, 0.035);
instance uniform vec3 fallback_color : source_color = vec3(0.5);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Pick the two chunks where this point lies furthest inside the frame.
	float best_e = -1.0;
	float second_e = -1.0;
	vec3 best_c = vec3(0.0);
	vec3 second_c = vec3(0.0);
	for (int i = 0; i < MAX_CHUNKS; i++) {
		if (i >= chunk_count) {
			break;
		}
		vec4 clip = proj[i] * vec4(world_pos, 1.0);
		if (clip.w <= 0.0) {
			continue;
		}
		vec2 ndc = clip.xy / clip.w;
		if (abs(ndc.x) > 1.0 || abs(ndc.y) > 1.0) {
			continue;
		}
		vec2 e2 = 1.0 - abs(ndc);
		float e = min(e2.x, e2.y);
		if (e <= second_e) {
			continue;
		}
		vec2 uv = vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
		vec3 c = texture(paints, vec3(uv, float(i))).rgb;
		if (e > best_e) {
			second_e = best_e;
			second_c = best_c;
			best_e = e;
			best_c = c;
		} else {
			second_e = e;
			second_c = c;
		}
	}
	bool covered = best_e >= 0.0;
	vec3 blended = best_c;
	if (second_e >= 0.0 && seam_blend > 0.0) {
		float t = clamp((best_e - second_e) / seam_blend, 0.0, 1.0);
		blended = mix(mix(best_c, second_c, 0.5), best_c, t);
	}
	// Nothing painted here: low surfaces (unpainted floors) keep the blockout colour,
	// high ones (wall tops, upper backs) sink into darkness like an FF9 backdrop edge.
	vec3 uncovered = mix(fallback_color, void_color, smoothstep(void_height, void_height + 1.5, world_pos.y));
	vec3 painted = covered ? blended : uncovered;
	ALBEDO = mix(fallback_color, painted, paint_strength);
}
