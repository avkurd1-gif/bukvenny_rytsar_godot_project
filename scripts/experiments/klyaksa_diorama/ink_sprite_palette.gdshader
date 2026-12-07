shader_type canvas_item;
render_mode unshaded;

varying vec4 draw_tint;

// Ink stays deepest in the creases. The broad planes pick up cold moonlight.
vec3 ink_color(float tone) {
	if (tone < .16) { return vec3(.055, .050, .095); }
	if (tone < .27) { return vec3(.118, .093, .188); }
	if (tone < .39) { return vec3(.182, .146, .279); }
	if (tone < .52) { return vec3(.252, .224, .376); }
	if (tone < .65) { return vec3(.347, .322, .501); }
	if (tone < .77) { return vec3(.479, .451, .635); }
	if (tone < .88) { return vec3(.67, .637, .761); }
	return vec3(.89, .827, .918);
}

void vertex() {
	draw_tint = COLOR;
}

void fragment() {
	// The shared animation also draws bubbles and the exposed core with solid-color primitives.
	if (TEXTURE_PIXEL_SIZE.x >= .5) {
		COLOR = draw_tint;
	} else {
		vec2 pixel = TEXTURE_PIXEL_SIZE;
		vec2 cell = floor(UV / (pixel * 2.0)) * 2.0;
		vec2 at = (cell + vec2(1.5, .5)) * pixel;
		vec4 profile = texture(TEXTURE, UV);
		vec4 cluster = texture(TEXTURE, at);
		vec3 source = mix(profile.rgb, cluster.rgb, smoothstep(.45, 1.0, cluster.a));
		float energy = max(source.r, source.b);
		float value = dot(source.rgb, vec3(.26, .56, .18));
		float tone = mix(value, energy, .55);
		vec3 ink = ink_color(tone);
		float rim = texture(TEXTURE, at - vec2(pixel.x * 2.0, 0.0)).a;
		float crown = texture(TEXTURE, at - vec2(0.0, pixel.y * 2.0)).a;
		float outline = step(.33, min(rim, crown));
		ink *= mix(.67, 1.0, outline);
		// Keep the eyes and fangs bright. The large body highlights stay cool and muted.
		float gleam = smoothstep(.65, .97, value) * smoothstep(.36, .77, source.g);
		ink = mix(ink, vec3(.98, .85, .99), gleam * .79);
		COLOR = vec4(ink * draw_tint.rgb, smoothstep(.26, .62, profile.a) * draw_tint.a);
	}
}
