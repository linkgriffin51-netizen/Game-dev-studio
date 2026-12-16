shader_type spatial;
// Soft grass card: sways in the wind and bends away from "pushers" (feet, balls, a finger).
// Each card is one MultiMesh instance whose origin is the root of the clump.
render_mode cull_disabled, world_vertex_coords;

const int MAX_PUSHERS = 8;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float alpha_cutoff : hint_range(0.0, 1.0) = 0.35;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.5;
uniform vec3 backlight : source_color = vec3(0.22, 0.32, 0.1);
uniform float brightness : hint_range(0.5, 2.0) = 1.25;
uniform float root_darkening : hint_range(0.0, 1.0) = 0.3;

group_uniforms wind;
uniform sampler2D wind_texture : filter_linear, repeat_enable;
// Direction the wind blows towards, on the ground plane (x, z).
uniform vec2 wind_direction = vec2(1.0, 0.0);
// How far a blade leans, as a fraction of its height (0 = upright, 1 = flat).
uniform float wind_strength : hint_range(0.0, 1.0) = 0.14;
// How fast gusts travel across the field, in metres per second.
uniform float wind_speed = 0.5;
// Size of one gust pattern on the ground, in metres.
uniform float gust_size = 1.6;
// Small fast shiver on top of the gusts.
uniform float flutter : hint_range(0.0, 0.3) = 0.04;

group_uniforms pushing;
// x, y = position on the ground (world x, z), z = radius in metres, w = strength 0..1
uniform vec4 pushers[MAX_PUSHERS];

varying float v_height;
varying float v_tint;
varying vec3 v_normal;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float height = 1.0 - UV.y;
	float blade_length = (VERTEX.y - root.y) / max(height, 0.001);
	float phase = INSTANCE_CUSTOM.x * TAU;

	// Wind: a slow gust pattern scrolling downwind, plus a little per-clump shiver.
	vec2 direction = normalize(wind_direction);
	vec2 gust_uv = (root.xz - direction * TIME * wind_speed) / gust_size;
	float gust = textureLod(wind_texture, gust_uv, 0.0).r;
	float detail = textureLod(wind_texture, gust_uv * 3.7 + vec2(0.37, 0.11), 0.0).r;
	vec2 bend = direction * wind_strength * (0.3 + 1.1 * gust + 0.4 * detail);
	bend += vec2(sin(TIME * 5.1 + phase), cos(TIME * 4.3 + phase * 1.7)) * flutter * (0.4 + gust);

	// Pushing: lean away from each pusher, lying flat right underneath it.
	float pushed = 0.0;
	for (int i = 0; i < MAX_PUSHERS; i++) {
		vec4 pusher = pushers[i];
		if (pusher.w <= 0.0) {
			continue;
		}
		vec2 away = root.xz - pusher.xy;
		float distance_to = length(away);
		float amount = (1.0 - smoothstep(pusher.z * 0.3, pusher.z, distance_to)) * pusher.w;
		vec2 away_direction = distance_to > 0.0005 ? away / distance_to : vec2(cos(phase), sin(phase));
		bend = mix(bend, away_direction * 0.97, amount);
		pushed = max(pushed, amount);
	}

	float lean = min(length(bend), 0.97);
	vec2 lean_direction = lean > 0.0001 ? bend / length(bend) : vec2(0.0);
	// Wind curves the blade (tip moves most); a push tilts the whole blade from the root.
	float curve = pow(height, mix(2.0, 1.0, pushed));
	float curve_slope = pow(height, mix(1.0, 0.0, pushed));
	VERTEX.xz += lean_direction * lean * curve * blade_length;
	VERTEX.y = root.y + height * blade_length * sqrt(1.0 - lean * lean * curve_slope * curve_slope);

	// Light the whole clump like the ground it grows from, tilted by the bend, so gusts read as
	// waves of light moving across the field.
	v_normal = normalize(vec3(bend.x * 0.8, 1.0, bend.y * 0.8));
	NORMAL = v_normal;
	v_height = height;
	v_tint = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec4 albedo = texture(albedo_texture, UV);
	vec3 tint = mix(vec3(0.82, 0.98, 0.8), vec3(1.08, 1.02, 0.78), v_tint);
	ALBEDO = albedo.rgb * tint * brightness * mix(1.0 - root_darkening, 1.0, smoothstep(0.0, 0.7, v_height));
	// Thin blades fade out in the smaller mipmaps, so thicken them with distance.
	ALPHA = clamp(albedo.a * (1.0 + length(VERTEX) * 0.12), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = alpha_cutoff;
	// Same normal on both faces, so the back of a card is not lit upside down.
	NORMAL = normalize((VIEW_MATRIX * vec4(v_normal, 0.0)).xyz);
	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	BACKLIGHT = backlight;
}
