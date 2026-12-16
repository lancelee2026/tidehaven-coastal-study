shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// TE-OCEAN-ART-01-R02: Historical S2-B / legacy fallback compiled variant (OA01 OFF).
// Shares single-source body with coastal_ocean_oa01.gdshader; zero OA01 code compiled here.
#include "res://shaders/coastal_ocean_common.gdshaderinc"
