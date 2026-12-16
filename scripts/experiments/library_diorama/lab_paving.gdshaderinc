vec2 lab_paving_grid(vec2 surface) {
	vec2 grid = surface / vec2(1.05, .72);
	grid.x += .49 * mod(floor(grid.y), 2.0);
	return grid + vec2(sin(grid.y * 7.92), sin(grid.x * 6.81)) * .032;
}

float lab_paving_corner(vec2 seam) {
	return max(0.0, seam.x + seam.y - .77) * .28;
}
