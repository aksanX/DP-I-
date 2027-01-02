shader_type canvas_item;
// Red damage at the edges of the screen. The more damage, the further it creeps in.
// Uneven like smeared blood, and it pulses like a heartbeat when health is low.

uniform float damage : hint_range(0.0, 1.0) = 0.0;   // 0 = full health, 1 = wrecked
uniform float beat : hint_range(0.0, 1.0) = 0.0;     // heartbeat pulse (set from GDScript)
uniform vec3 blood : source_color = vec3(0.45, 0.02, 0.02);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 centred = (UV - 0.5) * 2.0;                        // -1 to 1, the middle of the screen is 0
	float edge = length(centred * vec2(0.85, 1.0)) / 1.3;   // 0 in the middle, about 1 in the corners
	float ragged = noise(UV * vec2(9.0, 6.0)) * 0.25;       // uneven edge, like smeared blood
	float reach = 1.0 - damage * 0.4 - beat * 0.08;        // where the red starts
	float amount = smoothstep(reach, reach + 0.35, edge + ragged);
	float strength = smoothstep(0.15, 0.9, damage) * 0.7 + beat * 0.25;
	COLOR = vec4(blood * (0.6 + 0.4 * noise(UV * 20.0)), amount * strength);
}
