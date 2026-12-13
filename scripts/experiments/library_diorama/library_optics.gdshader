shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

#define LIBRARY_OPTICS
#include "res://scripts/experiments/diorama/tilt_shift.gdshaderinc"
