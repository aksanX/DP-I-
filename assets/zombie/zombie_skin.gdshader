shader_type spatial;
// Paints the zombie body without any texture file: rotting skin, torn dirty clothes and blood.
// Every zombie gets a different "seed", so no two look exactly the same.

uniform vec3 skin_light : source_color = vec3(0.46, 0.49, 0.39);
uniform vec3 skin_dark : source_color = vec3(0.2, 0.22, 0.17);
uniform vec3 bruise_color : source_color = vec3(0.27, 0.17, 0.24);
uniform vec3 shirt_color : source_color = vec3(0.26, 0.24, 0.21);
uniform vec3 pants_color : source_color = vec3(0.11, 0.12, 0.14);
uniform vec3 blood_color : source_color = vec3(0.2, 0.015, 0.01);
uniform float seed = 0.0;
uniform float body_height = 1.5;   // height of the model in its own units
uniform bool head_mode = false;    // true for the head parts: all skin, with patchy hair on top
uniform float head_height = 0.12;  // half the height of the skull shape

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;   // position on the body, after the walking animation has moved it
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
	               mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
	               mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float value = 0.0;
	float amount = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amount * noise(p);
		p *= 2.03;
		amount *= 0.5;
	}
	return value;
}

void fragment() {
	vec3 p = local_pos + vec3(seed * 7.31, seed * 3.17, seed * 5.53);
	float h = local_pos.z / body_height;   // 0 = feet, 1 = top of the head
	float side = abs(local_pos.y);          // distance from the middle of the body

	// Skin: blotchy grey-green with purple bruises
	vec3 skin = mix(skin_dark, skin_light, smoothstep(0.3, 0.75, fbm(p * 14.0)));
	skin = mix(skin, bruise_color, smoothstep(0.6, 0.8, fbm(p * 22.0 + 4.0)) * 0.6);

	// Clothes: shirt on the upper body, trousers below, with holes torn in them
	float tear = smoothstep(0.66, 0.7, fbm(p * 6.0 + 11.0));
	float is_hand = step(0.19, side) * step(h, 0.6);
	float shirt = step(0.47, h) * step(h, 0.82) * (1.0 - tear) * (1.0 - is_hand);
	float pants = step(0.05, h) * step(h, 0.47) * (1.0 - tear * 0.6) * (1.0 - is_hand);
	float shoes = step(h, 0.05);
	float hair = step(0.95, h) * step(0.45, fbm(p * 18.0));

	vec3 cloth = shirt_color * (0.7 + 0.5 * fbm(p * 30.0));
	vec3 color = skin;
	color = mix(color, cloth, shirt);
	color = mix(color, pants_color * (0.8 + 0.4 * fbm(p * 25.0)), pants);
	color = mix(color, vec3(0.05), shoes);
	color = mix(color, vec3(0.06, 0.05, 0.04), hair);

	// Blood: dried stains, mostly on the upper body
	float blood = smoothstep(0.62, 0.7, fbm(p * 5.0 + 3.0)) * smoothstep(0.35, 0.6, h);
	blood = max(blood, smoothstep(0.7, 0.75, fbm(p * 9.0 + 7.0)) * 0.7);
	color = mix(color, blood_color, blood);

	// Dirt over everything
	float dirt = fbm(p * 9.0);
	color *= 0.7 + 0.45 * dirt;

	float is_cloth = max(shirt, pants);
	float rough = mix(mix(0.5, 0.95, is_cloth), 0.25, blood);   // skin a little wet, blood shiny

	if (head_mode) {
		// Head parts: all skin, patchy hair on top, a few open wounds
		float top = local_pos.y / head_height;   // -1 = chin, 1 = top of the skull
		float hair_patch = step(0.35, top) * step(0.42, fbm(p * 16.0));
		float cut = smoothstep(0.68, 0.74, fbm(p * 8.0 + 2.0));
		color = mix(skin, vec3(0.05, 0.045, 0.04), hair_patch);
		color = mix(color, blood_color, cut) * (0.75 + 0.4 * fbm(p * 12.0));
		rough = mix(0.5, 0.25, cut);
	}

	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
}
