shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// TE-OCEAN-ART-01-R02: Compile-time specialized OA01 ON variant (s2b_optics_weight=1, oa01_optics_weight=1).
// Shares single-source body with coastal_ocean.gdshader; zero dead legacy S2-B branches compiled here.
#define OCEAN_OA01_VARIANT
#include "res://shaders/coastal_ocean_common.gdshaderinc"
