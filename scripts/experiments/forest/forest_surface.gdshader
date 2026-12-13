shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 deep : source_color = vec3(.027, .046, .069);
uniform vec3 light : source_color = vec3(.15, .20, .24);
uniform bool water = false;
uniform bool puddle = false;
uniform bool cobblestones = false;
uniform bool soft_patch = false;
uniform vec3 moonlight : source_color = vec3(.60, .69, .79);
varying vec3 world;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pixel = floor(world.xz * vec2(14.0, 18.0)) / vec2(14.0, 18.0);
	float detail = grain(floor(pixel * 8.5));
	float patches = grain(floor(pixel * 1.7 + detail * .09));
	float coarse = sin(pixel.x * 2.85 + sin(pixel.y * 1.2) * 2.0) * sin(pixel.y * 2.2);
	vec3 surface = mix(deep, light, clamp(detail * .15 + patches * .42 + coarse * .18, 0.0, 1.0));
	if (puddle) {
		vec2 edge = (UV - vec2(.5)) * 2.0;
		if (length(edge) > .85 + coarse * .25) discard;
	}
	if (water) {
		float streaks = grain(vec2(floor(pixel.x * 1.7), floor(pixel.y * 17.0 - TIME * 1.4)));
		float ripples = sin(pixel.y * 31.0 + sin(pixel.x * 0.86) * 2.6 + TIME * 1.6);
		float shine = smoothstep(.18, .99, ripples) * smoothstep(.24, .81, streaks);
		float drift = sin(pixel.y * 1.67 - TIME * .9) * 1.3;
		float beam = exp(-abs(pixel.x + 5.0 + drift) * .55);
		surface = mix(deep, light, .24 + shine * .5);
		surface += moonlight * shine * beam * (puddle ? .06 : .67);
	} else if (cobblestones) {
		vec2 stones = pixel * vec2(3.2, 2.38);
		stones.x += mod(floor(stones.y), 2.0) * .5;
		vec2 tile = floor(stones);
		vec2 edge = abs(fract(stones) - .5);
		float seam = smoothstep(.40, .49, max(edge.x, edge.y) + (detail - .5) * .07);
		float color_shift = grain(tile + 3.2);
		vec3 stone = mix(deep, light, .21 + color_shift * .47 + detail * .17);
		surface = mix(stone, deep * .65, seam * .73);
	} else {
		float verge = sin(-pixel.y * .103) * 1.8 + sin(-pixel.y * .047) * 1.28;
		float glint = exp(-abs(pixel.x - verge) * .43);
		float ruts = pow(.5 + .5 * sin((pixel.x - verge) * 1.8), 3.0);
		surface += light * glint * (.10 + detail * .21) * (1.0 - ruts * .46);
		float lz = max(max(exp(-abs(pixel.y + 5.0) * .64), exp(-abs(pixel.y + 31.0) * .64)),
			max(max(exp(-abs(pixel.y + 57.0) * .64), exp(-abs(pixel.y + 74.0) * .64)), exp(-abs(pixel.y + 87.0) * .64)));
		float lx = exp(-abs(pixel.x - verge - 2.0) * 1.0);
		float flicker = .93 + sin(TIME * 6.3) * .05;
		surface += vec3(.34, .18, .058) * lx * lz * flicker * (.83 + detail * .17);
	}
	ALBEDO = surface;
	if (soft_patch) {
		float rim = length((UV - .5) * 2.0) + (patches - .5) * .17;
		if (rim > .91 + (detail - .5) * .17) discard;
	}
}
