shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://scripts/experiments/library_diorama/lab_paving.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(.35, .37, .40, 1.0);
uniform bool paving = false;
uniform vec3 ink_position = vec3(0, .6, -6);
uniform sampler2D knight_art : filter_linear, repeat_disable;
uniform vec3 knight_feet;
uniform vec4 knight_cell;
uniform vec2 knight_anchor = vec2(.5,.9375);
uniform vec2 knight_extent = vec2(2.432);
uniform vec3 actor_right = vec3(1.,0.,0.);
uniform int shadow_quality = 1;
uniform float warm_light = 1.0;
uniform float ink_light = 1.0;
uniform vec3 moon_direction = vec3(.29, .90, .33);
uniform float moon_reflection = 1.0;
varying vec3 world;
varying vec3 block_position;

float grain(vec2 p) {
	vec3 key = fract(vec3(p.xyx) * vec3(.1031, .11369, .13787));
	key += dot(key, key.yzx + 19.19);
	return fract((key.x + key.y) * key.z);
}

float infection_at(vec2 point) {
	// The mask selects affected areas. The seam profile below confines the emission to joints.
	float rim = smoothstep(.56, 1.08, max(abs(point.x) / 7.65, abs(point.y) / 5.54));
	float spread = .53 + .24 * sin(point.x * .72 + point.y * .36) * cos(point.y * .54 - .4)
		+ .19 * sin(point.x * .41 - point.y * .97 + 1.6) + .14 * rim;
	return smoothstep(.386, .606, spread);
}

float perimeter_shade(vec2 point) {
	float sides = smoothstep(5.4, 11.5, abs(point.x));
	float near = smoothstep(4.4, 8.3, point.y);
	float far = smoothstep(7.0, 13.3, -point.y) * .78;
	return max(sides, max(near, far));
}

// Large, irregular pools of moonlight through gaps in the broken parapet.
float shaft(vec2 p) {
	float across = p.x + .64*p.y;
	float noise = sin(p.y*1.17+p.x*.47) * .19 + sin(1.7*p.x-1.42*p.y)*.055;
	float beam = (across - .16 + noise) * .31;
	float slice = (across - 5.85 + noise) * .56;
	float glint = (across + 6.7 + noise) * .71;
	return clamp(exp(-beam*beam) + .61*exp(-slice*slice) + .53*exp(-glint*glint),0.,1.);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(cell),grain(cell+vec2(1,0)),blend.x),mix(grain(cell+vec2(0,1)),grain(cell+vec2(1)),blend.x),blend.y);
}

float cover(vec2 uv) {
	vec2 sample_at = knight_cell.xy + clamp(uv,vec2(.01),vec2(.99)) * knight_cell.zw;
	return textureLod(knight_art,sample_at,0.).a;
}

// Project the active atlas frame away from the moon, with a soft short penumbra.
float cast_shadow(vec3 offset) {
	vec3 forward = cross(actor_right,vec3(0.,1.,0.));
	float projected = dot(-moon_direction,forward);
	if (shadow_quality == 0 || projected < .04 || dot(offset,offset) > 5.2) { return 0.; }
	float reach = dot(offset,forward)/projected;
	vec3 point = offset+reach*moon_direction;
	vec2 at = knight_anchor+vec2(dot(point,actor_right),-point.y)/knight_extent;
	if (any(greaterThan(abs(at-.5),vec2(.5)))) { return 0.; }
	float penumbra = smoothstep(0.,knight_extent.y,point.y);
	vec2 pad = vec2(.012+.026*penumbra,.009+.019*penumbra);
	float shade = .40*cover(at) + .15*(cover(at+pad)+cover(at-pad)+cover(at+vec2(pad.x,-pad.y))+cover(at+vec2(-pad.x,pad.y)));
	return shade*mix(.73,.38,penumbra);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	block_position = VERTEX;
}

void fragment() {
	vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 pixel = floor(world * 61.0) / 61.0;
	vec2 surface = abs(normal_world.y) > .6 ? pixel.xz : vec2(pixel.x + pixel.z * .91, pixel.y);
	float salt = grain(floor(surface * 44.0));
	float chips = grain(floor(surface * 8.0));
	float wear = grain(floor(surface * 2.25));
	float scar = abs(sin(surface.x * 5.1 + surface.y * 4.7 + sin(surface.y * 7.7 + sin(surface.x * 2.1)) * 1.06));
	float fracture = (1.0 - smoothstep(.009, .083, scar)) * step(.61, wear);
	float ink = pow(max(1.0 - length((world - ink_position) * vec3(.80, 1.0, .72)) / 6.3, 0.0), 2.0);
	float perimeter = perimeter_shade(world.xz);
	float stone_light = mix(.94, .46, perimeter);
	float strata = cloud(surface * vec2(3.2, 6.2) + wear*.06);
	float air = cloud(surface * .77);
	float moon = shaft(world.xz);
	float heat = .72 + .32 * sin(world.x * 2.4 - world.z * 1.7 + TIME*.77);
	if (paving && normal_world.y > .72) {
		vec2 grid = lab_paving_grid(world.xz);
		vec2 local = fract(grid) - .5;
		vec2 seam = abs(local);
		vec2 tile_cell = floor(grid);
		float joint = max(seam.x, seam.y) + lab_paving_corner(seam);
		float tile = grain(tile_cell);
		float broken = grain(tile_cell + vec2(29, 17));
		float side_wear = smoothstep(3.0, 7.8, abs(world.x));
		vec2 broken_corner = vec2(tile > .5 ? 1.0 : -1.0, broken > .5 ? -1.0 : 1.0);
		float corner_loss = smoothstep(.925 - side_wear * .16, .995, broken)
			* smoothstep(.31, .76, dot(local, broken_corner) + (chips - .5) * .17);
		float chipped = smoothstep(.33, .50, joint) * smoothstep(.46, .93, chips);
		float border = joint + (grain(floor(surface * 24.0)) - .5) * .037 + chipped * .030 + corner_loss * .34;
		float face = 1.0 - smoothstep(.437, .504, border);
		float bevel = smoothstep(.327, .457, border) * face;
		float hollow = smoothstep(.446, .521, border);
		float split_axis = local.x * (broken_corner.x * .58) + local.y + sin(local.x * 17.0 + tile * 6.0) * .063;
		float slate_split = (1.0 - smoothstep(.012, .035 + corner_loss * .048, abs(split_axis)))
			* smoothstep(.84 - side_wear * .12, .94, broken);
		// Keep the laboratory bond. The rock has one lighting normal for each bevel,
		// with a softer gradient on the broken, sunken edge of an old slab.
		float stone = .78 + .33*tile + (strata-.5)*.24 + (salt-.5)*.094 + (air-.5)*.18;
		vec3 rock = stone_color.rgb * stone * (1.0 - max(fracture*.31,slate_split*.52)*face);
		rock += vec3(-.015,.002,.021)*(tile-.29);
		vec2 shoulder = smoothstep(vec2(.395),vec2(.489),seam + .018*chips + corner_loss*.17);
		vec2 grit = vec2(grain(floor(surface*28.)+71.)-.5,salt-.5)*.23;
		vec2 cut = sign(local)*shoulder + grit + vec2(strata-.5,wear-.5)*.18;
		vec3 tile_normal = normalize(vec3(cut.x,1.,cut.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(normal_world,tile_normal,face),0.0)).xyz);
		float edge_lit = max(0., dot(cut, normalize(moon_direction.xz)));
		float shade = .69 + moon*.55 + .19*(air-.5);
		rock *= (1.0 - .28*bevel) * shade;
		rock += vec3(.098,.134,.18)*edge_lit*bevel*(.36+moon*.64);
		vec3 bed = vec3(.020,.022,.035)*(.60+chips*.48+salt*.46);
		ALBEDO = mix(bed,rock,face)*stone_light;
		AO = mix(.97 - chipped*.17, .37, hollow);
		float smooth_grain = smoothstep(.34,.79,strata*.53+salt*.47);
		ROUGHNESS = mix(.97,.64,face*smooth_grain);
		SPECULAR = face * (.20+.13*smooth_grain);
		// Only the deepest, intact parts of a joint feed light back onto its edges.
		float blocking = cast_shadow(world-knight_feet);
		ALBEDO *= 1.-blocking;
		SPECULAR *= 1.-blocking;
		float stain = infection_at(world.xz);
		float pulse = .88 + .12*sin(TIME*1.15+world.x*1.8-world.z*2.7);
		float bleed = smoothstep(.22,.77,air*.26+strata*.5+chips*.24);
		float width = max(.003,min(.023,fwidth(joint)*.45));
		float crack = smoothstep(.486-width, .511+width, border) * smoothstep(.454,.50,joint);
		float thread = mix(.32,1.,bleed) * (.50+.50*heat);
		float core = stain * pulse * thread * warm_light;
		float pool = (.24 + .86*perimeter + .97*ink);
		float spill = smoothstep(.31,.50,joint) * face * (.36+bleed*.64) * pool;
		EMISSION = vec3(1.,.026,.082)*core*crack*(.62+pool*1.18);
		EMISSION += vec3(.63,.024,.053)*spill*core;
		EMISSION += vec3(.28,.014,.025)*ink*ink_light*(.43+bevel*.88);
		vec3 half_moon = normalize(normalize(CAMERA_POSITION_WORLD-world) + moon_direction);
		float polished = pow(max(dot(tile_normal,half_moon),0.),14.);
		float fleck = smoothstep(.72,.93,salt*.65 + chips*.35);
		float sheen = (1.-blocking)*(.18 + .82*moon)*face*(.16+smooth_grain*.30+fleck*.70);
		EMISSION += vec3(.30,.39,.49) * sheen * polished * moon_reflection * (1.-.86*perimeter);
	} else {
		// Vary the shading across the stone but leave a narrow silver edge on its crown.
		float height = block_position.y;
		float outcrop = max(abs(block_position.x), abs(block_position.z));
		float lip = smoothstep(.385,.478,outcrop) * smoothstep(.245,.498,height);
		float groove = 1.-smoothstep(.0,.032,abs(height-.30));
		float ledge = .77+.28*smoothstep(-.48,.49,height);
		float shade = 1.06*ledge*(.75 + strata*.37 + (chips-.5)*.17 + (salt-.5)*.16 - .31*fracture);
		float crags = smoothstep(.45,.87, .39*strata+.31*salt+.30*chips);
		float light_facing = smoothstep(-.08,.87,dot(normal_world,moon_direction));
		float cut = smoothstep(.078,.58,world.y)*(1.-smoothstep(14.,35.,-world.z));
		float accent = (.26+strata*.49+crags*.53) * (.41+.59*light_facing);
		float flute = max(0.,dot(normal_world,normalize(vec3(.82,.1,-.5))));
		float carved = smoothstep(.56,.78,outcrop);
		float gloss = cut * (.15+.32*flute)*carved * (.39+strata*.61) + cut * accent * (lip*.87 + groove*.24 + light_facing*.36);
		ALBEDO = stone_color.rgb * shade * mix(1.,.69,perimeter);
		ROUGHNESS = clamp(.88 - crags*.18 - gloss*.10,.54,.97);
		SPECULAR = .24 + gloss*.13;
		AO = mix(ledge,.52,fracture*.71);
		float vent = smoothstep(5.5,8.35,abs(world.x)) + smoothstep(7.5,10.,-world.z);
		float under = exp(-1.55*max(0.,world.y)) * (1.-.58*light_facing) * (.13+air*.87);
		float under_glow = min(1.,vent) * under * heat * (1.-smoothstep(10.,19.,length(world.xz)));
		EMISSION = vec3(.36,.028,.045)*ink*ink_light*(.22+.43*fracture);
		EMISSION += vec3(.48,.018,.039)*under_glow*warm_light;
		vec3 rear = (world-ink_position-vec3(0,1.3,-4.))*vec3(.35,.47,.42);
		float backlight = exp(-dot(rear,rear));
		EMISSION += vec3(.43,.025,.042)*backlight*ink_light*(.28+air*.41+lip*.84);
		EMISSION += vec3(.22,.30,.41)*gloss*moon_reflection;
	}
}
