extends Node3D

# TE-G04 · 海边小屋猫咪陪伴正式生产与环境收口 · Godot 4.7.2 Forward+ Entry (res:// ONLY).
# Interactive Controls:
#   Left-Click = mouse look (ESC release) | WASD = walk | Shift = sprint
#   E = pet cat (when looking nearby) OR open/close door & sea window | B = pet cat directly
#   H = toggle hearth fireplace | C = sit / stand (cat may come rest nearby!)
#   R = cycle weather (day / overcast / night rainstorm) | L = fixed lights
#   U = quality tier (High / Medium / Low) | V = toggle SDFGI / VoxelGI | O = lock 0 EV
#   M = mute audio | - / = = audio volume | F = held flashlight (shared contract) | K = wind sway
#   1-4 = pick lamp | P = place (strict physics) | G = move | Q = rotate +45° | T = toggle | X = remove
#   F1 = hide/show HUD | F5 = full session save (incl. cat) | F9 = full session reload | F12 = save native PNG

const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const LightingEnvironmentScript = preload("res://scripts/lighting_env.gd")
const WorldLoaderScript = preload("res://scripts/world_loader.gd")
const LuminaireSystemScript = preload("res://scripts/luminaire_system.gd")
const AudioEnvironmentScript = preload("res://scripts/audio_environment.gd")
const PlayerControllerScript = preload("res://scripts/player_controller.gd")
const BenchmarkRunnerScript = preload("res://scripts/benchmark_runner.gd")
const C0AblationScript = preload("res://scripts/c0_ablation.gd")
const G05VerifyRunnerScript = preload("res://scripts/g05_verify_runner.gd")
const G08RunnerScript = preload("res://scripts/g08_validation.gd")
const G07RunnerScript = preload("res://scripts/g07_validation.gd")
const G07_BUILD := "te-g18-journal-g17-coast-02"
const ResidentLife = preload("res://scripts/resident_life.gd")
const G06VerifyRunnerScript = preload("res://scripts/g06_verify_runner.gd")
const InventorySystemScript = preload("res://scripts/inventory_system.gd")
const ShoreForagingScript = preload("res://scripts/shore_foraging.gd")
const DiveJournalC := preload("res://scripts/dive_journal_g34c.gd")
const DiveGearC := preload("res://scripts/dive_gear_g34c.gd")
const G34C_PREVIOUS := ".g34c-previous"
const G34C_TRANSACTION := ".g34c-transaction"
const G34C_TEMPS := [".tmp", ".bak.tmp", ".g34c-previous.tmp"]
const LifeLoopUIScript = preload("res://scripts/life_loop_ui.gd")
const CatCompanionScene = preload("res://scenes/CatCompanion.tscn")

var library
var lighting
var worlds
var luminaires
var audio_env
var player
var inventory: InventorySystem
var foraging: ShoreForaging
var residents: ResidentLife
var life_ui: LifeLoopUI
var story_modal := ""
var ending_still_seconds := 0.0
var last_story_location := ""
var play_story := false
var cat_companion = null
var cat_enabled: bool = true
var cat_mount_in_non_cottage: bool = false
var bench_runner: Node = null

# TE-G06 Production ownership, persistent cross-scene world states & strict QA isolation
var dev_tools_enabled: bool = false # Strictly FALSE in production (enable only via --dev-tools)
var qa_bridge_enabled: bool = false # Strictly FALSE in production (enable only via qa_bridge feature or --qa-bridge)
var active_place_item_id: String = "" # When non-empty, player is placing this owned inventory item!
var active_place_yaw_offset: float = 0.0
var home_life: RefCounted
# G32 resident life candidate. Off by default; requires G31 home life and the R01 town.
var resident_schedule_enabled := false
var town_story_enabled := false
var g33b_enabled := false
var g33b_import_path := ""
var g34c_enabled := false
var life_art_02_enabled := false
var life_art_03_enabled := false
var ocean_art_01_enabled := false
var g34c_import_path := ""
var _g34c_imported := false
var marine_journal: RefCounted
var dive_gear: Node3D
var _journal_restore_capture := false
var home_activity_open := false
var placed_items_by_world: Dictionary = {} # Persists placed items cleanly across scene transitions
var world_states: Dictionary = {} # Persists per-world cat, doors, hearth, seaWindow, fixtures across Cottage<->Grocery!

var session_path := SAVE_V2_PATH
var r01_import_path := ""
var r01_placed_items_pending := false
var current_world: String = "cottage"
var latest_world_mount_ms := 0.0
var current_world_def: Dictionary = {}
var selected_type_idx: int = 0
var selected_lum_id: String = ""
var hud_layer: CanvasLayer
var hud_status: Label
var hud_perf: Label
var hud_active_opt: OptionButton
var hud_type_opt: OptionButton
var hud_world_opt: OptionButton
var hud_hidden: bool = false
var load_time_ms: int = 0
var _last_usec: int = 0
var _web_wall_samples: Array = []
var _web_draw_samples: Array = []
var _web_recording: bool = false
var _web_tour_active: bool = false
var _web_tour_t: float = 0.0

func _ready() -> void:
	get_tree().auto_accept_quit = false
	var t0 = Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	var user_args := OS.get_cmdline_user_args()
	var perf_render_01_off := "--no-perf-render-01" in user_args
	var perf_render_01_vis := (not perf_render_01_off) and (not ("--no-perf-render-01-vis" in user_args))
	var perf_render_01_gi := (not perf_render_01_off) and (not ("--no-perf-render-01-gi" in user_args))

	library = AssetLibraryScript.new()
	library.perf_render_01_gi_enabled = perf_render_01_gi
	library.initialize()
	if "--g31-home-life" in user_args and "--no-g31-home-life" not in user_args:
		home_life = preload("res://scripts/home_life.gd").new(self)
		library.register_home_items()
	assert(library.import_errors.is_empty(), "AssetLibrary import errors: " + str(library.import_errors))

	lighting = LightingEnvironmentScript.new()
	lighting.name = "LightingEnvironment"
	add_child(lighting)
	lighting.setup()

	worlds = WorldLoaderScript.new()
	worlds.name = "WorldLoader"
	worlds.perf_render_01_vis_enabled = perf_render_01_vis
	worlds.perf_render_01_gi_enabled = perf_render_01_gi
	add_child(worlds)
	worlds.setup(library, lighting)
	worlds.home_life_enabled = home_life != null

	var _s2a_args := OS.get_cmdline_user_args()
	if "--no-s2a-energy-opt" in _s2a_args:
		lighting.energy_opt_enabled = false
		worlds.energy_opt_enabled = false
	elif "--low-power-30fps" in _s2a_args:
		Engine.max_fps = 30
	elif not ("--uncapped-fps" in _s2a_args):
		# Prevent macOS Metal background/non-occluded VSync runaway (>60 FPS on 60Hz display)
		# so GPU savings turn into idle thermal headroom instead of wasted extra frames.
		var hz := DisplayServer.screen_get_refresh_rate()
		Engine.max_fps = int(round(clampf(hz if hz > 0.0 else 60.0, 60.0, 120.0)))

	luminaires = LuminaireSystemScript.new()
	luminaires.name = "LuminaireSystem"
	add_child(luminaires)
	luminaires.setup(library, lighting)
	if home_life != null:
		luminaires.home_placement_guard = home_life.fit_guard
		luminaires.item_changed.connect(home_life.item_changed)

	audio_env = AudioEnvironmentScript.new()
	audio_env.name = "AudioEnvironment"
	add_child(audio_env)
	audio_env.setup()

	inventory = InventorySystemScript.new()
	inventory.name = "InventorySystem"
	add_child(inventory)

	foraging = ShoreForagingScript.new()
	foraging.name = "ShoreForaging"
	add_child(foraging)
	foraging.setup(worlds, inventory)

	player = PlayerControllerScript.new()
	foraging.observer = player
	player.world_loader_ref = worlds
	add_child(player)
	player.bind_held_flashlight_contract(luminaires)
	player.preview_home_footprint = home_life != null
	player.init_placement_preview(self)
	player.camera.current = true

	var args = OS.get_cmdline_user_args()
	var run_mode = "interactive"
	var start_world := ""
	var start_quality = "medium" # TE-G04 recommended default tier
	var start_weather = "day"
	var start_upsampling := "native"
	var resident_limit := 3
	for i in range(args.size()):
		if OS.is_debug_build() and args[i] in ["--g07-input", "--g07-reload", "--g07-water-perf", "--g08-input", "--g08-reload", "--g08-street-perf", "--g08-reef-compare", "--g08-stress"]:
			run_mode = args[i].trim_prefix("--").replace("-", "_")
		elif args[i] == "--verify": run_mode = "verify"
		elif args[i] == "--benchmark": run_mode = "benchmark"
		elif args[i] == "--bench1080": run_mode = "bench1080"
		elif args[i] == "--soak": run_mode = "soak"
		elif args[i] == "--capture-video": run_mode = "capture_video"
		elif args[i] == "--standalone-smoke": run_mode = "standalone_smoke"
		elif args[i] == "--c0-ablation": run_mode = "c0_ablation"
		elif args[i] == "--g05-verify": run_mode = "g05_verify"
		elif args[i] == "--capture-g05-video": run_mode = "capture_g05_video"
		elif args[i] == "--g06-verify": run_mode = "g06_verify"
		elif args[i] == "--g06-save-step": run_mode = "g06_save_step"
		elif args[i] == "--g06-real-input": run_mode = "g06_real_input"
		elif args[i] == "--g06-capture-video": run_mode = "g06_capture_video"
		elif args[i] == "--g06-before-after": run_mode = "g06_before_after"
		elif OS.is_debug_build() and args[i] == "--g10-qa-slot" and i + 1 < args.size() and args[i + 1].begins_with("/tmp/"):
			session_path = args[i + 1]
		elif OS.is_debug_build() and args[i] == "--resident-count" and i + 1 < args.size(): resident_limit = clampi(int(args[i + 1]), 0, 3)
		elif args[i] == "--world" and i + 1 < args.size(): start_world = args[i + 1]
		elif args[i] == "--upsampling": start_upsampling = args[i + 1] if i + 1 < args.size() else ""
		elif args[i] == "--quality" and i + 1 < args.size(): start_quality = args[i + 1]
		elif args[i] == "--weather" and i + 1 < args.size(): start_weather = args[i + 1]
		elif args[i] == "--cat" and i + 1 < args.size(): cat_enabled = (args[i + 1].to_lower() != "off")
		elif args[i] == "--dev-tools": dev_tools_enabled = true
		elif args[i] == "--qa-bridge": qa_bridge_enabled = true
		elif args[i] == "--g20-coast": worlds.g20_coast_enabled = true
		elif args[i] == "--scuba-audio": audio_env.set_scuba_mode(true)

	worlds.g22_boating_enabled = worlds.g20_coast_enabled and args.has("--g22-boating")
	worlds.g23_town_enabled = worlds.g22_boating_enabled and args.has("--g23-town")
	worlds.g23_r01_enabled = worlds.g23_town_enabled and args.has("--g23-r01")
	if "--g32-resident-life" in args and "--no-g32-resident-life" not in args:
		resident_schedule_enabled = home_life != null and worlds.g23_r01_enabled
		if not resident_schedule_enabled:
			push_warning("--g32-resident-life needs --g31-home-life and --g23-r01; resident schedule stays off")
	if "--g33-town-story" in args and "--no-g33-town-story" not in args:
		town_story_enabled = resident_schedule_enabled
		if not town_story_enabled:
			push_warning("--g33-town-story needs --g32-resident-life; town story stays off")
	if args.has("--g33b-town-residents") and not args.has("--no-g33b-town-residents"):
		if not town_story_enabled or OS.has_feature("web"):
			push_error("--g33b-town-residents requires native --g33-town-story")
			get_tree().quit(2)
			return
		g33b_enabled = true
		worlds.g33b_shops_enabled = true
		resident_limit = 6
	worlds.g24_coast_life_enabled = worlds.g23_r01_enabled and args.has("--g24-coast-life")
	worlds.g25_sea_life_enabled = worlds.g24_coast_life_enabled and args.has("--g25-sea-life")
	worlds.g26_reef_habitat_enabled = worlds.g25_sea_life_enabled and args.has("--g26-reef-habitat")
	worlds.g27_dive_experience_enabled = worlds.g26_reef_habitat_enabled and args.has("--g27-dive-experience")
	worlds.g28_wreck_interior_enabled = worlds.g27_dive_experience_enabled and args.has("--g28-wreck-interior")
	worlds.sea_art_a01_enabled = worlds.g28_wreck_interior_enabled and args.has("--sea-art-a01")
	worlds.sea_art_a02_enabled = worlds.sea_art_a01_enabled and args.has("--sea-art-a02") and not args.has("--no-sea-art-a02")
	worlds.sea_art_a03_enabled = worlds.sea_art_a02_enabled and args.has("--sea-art-a03")
	worlds.g34a_wreck_exploration_enabled = worlds.sea_art_a03_enabled and args.has("--g34a-wreck-exploration") and not args.has("--no-g34a-wreck-exploration")
	worlds.g34b_marine_ecology_enabled = worlds.sea_art_a03_enabled and args.has("--g34b-marine-ecology") and not args.has("--no-g34b-marine-ecology")
	worlds.g29_bicycle_enabled = worlds.sea_art_a03_enabled and args.has("--g29-bicycle-transit")
	worlds.g30_cat_enabled = worlds.g29_bicycle_enabled and args.has("--g30-cat-companion")
	worlds.core_cat_life_enabled = worlds.g30_cat_enabled and args.has("--core-01") and not args.has("--no-core-01")
	worlds.ocean_s2b_enabled = worlds.sea_art_a03_enabled and not args.has("--no-ocean-s2b")
	worlds.ocean_s2b_256 = args.has("--ocean-s2b-256")
	lighting.set_sea_art_a01_enabled(worlds.sea_art_a01_enabled)
	if home_life != null and session_path == SAVE_V2_PATH:
		session_path = "user://tidehaven_g31_candidate_save.json"
		r01_import_path = "user://tidehaven_g23_r01_candidate_save.json"
	if resident_schedule_enabled and session_path == "user://tidehaven_g31_candidate_save.json":
		# Isolated G32 slot: never writes the G31 candidate, its backup or the formal save.
		r01_import_path = session_path
		session_path = "user://tidehaven_g32_candidate_save.json"
	if town_story_enabled and session_path == "user://tidehaven_g32_candidate_save.json":
		r01_import_path = session_path
		session_path = "user://tidehaven_g33_candidate_save.json"
	if g33b_enabled:
		if session_path == "user://tidehaven_g33_candidate_save.json":
			g33b_import_path = session_path
			session_path = "user://tidehaven_g33b_candidate_save.json"
		elif OS.is_debug_build():
			var import_flag: int = args.find("--g33b-import-fixture")
			if import_flag >= 0 and import_flag + 1 < args.size() and args[import_flag + 1].begins_with("/tmp/") and args[import_flag + 1] != session_path:
				g33b_import_path = args[import_flag + 1]
		r01_import_path = ""
	g34c_enabled = g33b_enabled and worlds.g34b_marine_ecology_enabled and worlds.g34a_wreck_exploration_enabled \
		and args.has("--g34c-dive-journal") and not args.has("--no-g34c-dive-journal")
	life_art_02_enabled = g34c_enabled and worlds.sea_art_a01_enabled and worlds.sea_art_a02_enabled \
		and worlds.sea_art_a03_enabled and worlds.ocean_s2b_enabled and worlds.g25_sea_life_enabled \
		and worlds.g26_reef_habitat_enabled and worlds.g28_wreck_interior_enabled \
		and not args.has("--no-life-art-02")
	life_art_03_enabled = g34c_enabled and worlds.sea_art_a01_enabled and worlds.sea_art_a02_enabled \
		and worlds.sea_art_a03_enabled and worlds.ocean_s2b_enabled and worlds.g25_sea_life_enabled \
		and worlds.g26_reef_habitat_enabled and worlds.g28_wreck_interior_enabled \
		and not args.has("--no-life-art-03")
	worlds.life_art_03_enabled = life_art_03_enabled
	worlds.life_art_03_flora_enabled = life_art_03_enabled and not args.has("--no-la03-flora")
	worlds.life_art_03_coral_enabled = life_art_03_enabled and not args.has("--no-la03-coral")
	ocean_art_01_enabled = g34c_enabled and worlds.ocean_s2b_enabled and worlds.sea_art_a03_enabled \
		and not args.has("--no-ocean-art-01")
	worlds.ocean_art_01_enabled = ocean_art_01_enabled
	if g34c_enabled:
		marine_journal = DiveJournalC.new()
		if session_path == DiveJournalC.B_SLOT:
			g34c_import_path = session_path
			session_path = DiveJournalC.SLOT
		elif OS.is_debug_build() and OS.get_environment("TIDEHAVEN_THERM_STRICT") == "1":
			var import_flag: int = args.find("--g34c-import-fixture")
			var isolated_root := OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
			if import_flag >= 0 and import_flag + 1 < args.size() and isolated_root.begins_with("/tmp/") \
					and session_path == isolated_root.path_join("slot.json") \
					and args[import_flag + 1] == isolated_root.path_join("b-source.json"):
				g34c_import_path = args[import_flag + 1]
	inventory.setup(home_life != null, g34c_enabled)
	if worlds.g23_r01_enabled and session_path == SAVE_V2_PATH:
		session_path = "user://tidehaven_g23_r01_candidate_save.json"
		r01_import_path = "user://tidehaven_g23_candidate_save.json"
	if worlds.g23_town_enabled and session_path == SAVE_V2_PATH:
		session_path = "user://tidehaven_g23_candidate_save.json"
	if worlds.g22_boating_enabled and session_path == SAVE_V2_PATH:
		session_path = "user://tidehaven_g22_candidate_save.json"
	play_story = run_mode == "interactive" and not OS.has_feature("web")
	if start_world == "":
		start_world = "town" if run_mode == "interactive" or run_mode.begins_with("g08_") else "cottage"
	if run_mode.begins_with("g08_"):
		session_path = "user://g08_validation_save.json"
	elif run_mode.begins_with("g07_"):
		session_path = "user://g07_validation_save.json"
	elif worlds.g20_coast_enabled and session_path == SAVE_V2_PATH:
		# Opt-in G20 production candidate NEVER overwrites formal G18 user save!
		session_path = "user://tidehaven_g20_candidate_save.json"
	qa_bridge_enabled = qa_bridge_enabled or OS.has_feature("qa_bridge")
	worlds.reef_enabled = not (OS.is_debug_build() and args.has("--g08-no-reef"))
	residents = ResidentLife.new()
	add_child(residents)
	residents.schedule_requested = resident_schedule_enabled
	residents.g33b_residents_enabled = g33b_enabled
	residents.setup(self)
	residents.actor_limit = 0 if OS.has_feature("web") else resident_limit
	lighting.set_quality_tier(start_quality)
	match start_upsampling:
		"fsr2-77", "fsr2-67":
			if lighting.supports_upsampling():
				if start_upsampling == "fsr2-67":
					lighting.upsampling_scale = lighting.UPSAMPLING_FALLBACK
				lighting.set_upsampling_enabled(true)
			else:
				push_warning("FSR2 requires Forward+ with an active rendering device. Keeping the existing render scale.")
		"native":
			pass
		_:
			push_warning("Use --upsampling native, fsr2-77 or fsr2-67. Keeping the existing render scale.")
	load_world(start_world, true)
	lighting.set_weather(start_weather)
	load_time_ms = Time.get_ticks_msec() - t0
	_last_usec = Time.get_ticks_usec()
	print("TE_G08_READY mode=%s world=%s quality=%s cat=%s dev=%s qa=%s load_ms=%d gpu=%s" % [
		run_mode, current_world, lighting.quality_tier, str(cat_companion != null), str(dev_tools_enabled), str(qa_bridge_enabled), load_time_ms, RenderingServer.get_video_adapter_name()
	])

	if run_mode == "c0_ablation":
		player.benchmark_override = true
		bench_runner = C0AblationScript.new()
		add_child(bench_runner)
		bench_runner.start_run(self)
	elif run_mode == "g05_verify" or run_mode == "capture_g05_video":
		player.benchmark_override = true
		bench_runner = G05VerifyRunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_run(run_mode, self)
	elif run_mode.begins_with("g08_"):
		_setup_life_ui()
		bench_runner = G08RunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_g07(run_mode, self)
	elif run_mode.begins_with("g07_"):
		_setup_life_ui()
		bench_runner = G07RunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_g07(run_mode, self)
	elif run_mode.begins_with("g06_"):
		_setup_life_ui()
		if run_mode != "g06_real_input" and run_mode != "g06_capture_video":
			player.benchmark_override = true
		bench_runner = G06VerifyRunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_run(run_mode, self)
	elif run_mode != "interactive":
		player.benchmark_override = true
		bench_runner = BenchmarkRunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_run(run_mode, self)
	else:
		if dev_tools_enabled:
			_build_hud()
		_setup_life_ui()
		_refresh_hud_lists()
		if play_story and _has_session_save():
			residents.story.intro = "legacy"
		if OS.has_feature("web") and qa_bridge_enabled:
			_setup_web_bridge()

var _exit_requested := false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_game_exit()

func request_game_exit() -> void:
	if _exit_requested:
		return
	_exit_requested = true
	if worlds != null and worlds.coast_life != null and is_instance_valid(worlds.coast_life):
		worlds.coast_life.stop_for_exit()
	if worlds != null and worlds.sea_life != null and is_instance_valid(worlds.sea_life):
		worlds.sea_life.stop_for_exit()
	if worlds != null and worlds.reef_habitat != null and is_instance_valid(worlds.reef_habitat):
		worlds.reef_habitat.stop_for_exit()
	if worlds != null and worlds.dive_experience != null and is_instance_valid(worlds.dive_experience):
		worlds.dive_experience.stop_for_exit()
	if worlds != null and worlds.wreck_interior != null and is_instance_valid(worlds.wreck_interior):
		worlds.wreck_interior.stop_for_exit()
	if worlds != null and worlds.town != null and worlds.town.bicycle != null and is_instance_valid(worlds.town.bicycle):
		worlds.town.bicycle.stop_for_exit()
	if worlds != null and worlds.ocean_s2b != null and is_instance_valid(worlds.ocean_s2b):
		worlds.ocean_s2b.stop_for_exit()
	if worlds != null and worlds.sea_art_a03 != null and is_instance_valid(worlds.sea_art_a03):
		worlds.sea_art_a03.stop_for_exit()
	if worlds != null and worlds.sea_art_a02 != null and is_instance_valid(worlds.sea_art_a02):
		worlds.sea_art_a02.stop_for_exit()
	if worlds != null and worlds.sea_art_a01 != null and is_instance_valid(worlds.sea_art_a01):
		worlds.sea_art_a01.stop_for_exit()
	if is_instance_valid(audio_env):
		await audio_env.stop_for_exit()
	get_tree().quit()

func _exit_tree() -> void:
	_despawn_cat()
	if worlds != null:
		worlds.clear_all()
	if luminaires != null:
		luminaires.clear_all()
	if library != null:
		library.dispose()

func _despawn_cat() -> void:
	if cat_companion != null and is_instance_valid(cat_companion):
		remove_child(cat_companion)
		cat_companion.free()
	cat_companion = null

func set_cat_enabled(enabled: bool) -> void:
	cat_enabled = enabled
	if not enabled:
		_despawn_cat()
	elif cat_companion == null and (current_world in ["cottage", "town"] or cat_mount_in_non_cottage):
		mount_cat_for_current_world()

func mount_cat_for_current_world() -> void:
	_despawn_cat()
	if not cat_enabled or worlds.active_cat_anchors.is_empty():
		return
	if not ResourceLoader.exists("res://assets/glb/cat_domestic_tabby.glb"):
		push_warning("The local licensed cat pack is unavailable. Copy the authorized G06 artifact for full regression.")
		return
	var cat = CatCompanionScene.instantiate()
	cat.name = "CatCompanion_" + current_world
	cat.g30_enabled = worlds.g30_cat_enabled
	cat.core_life_enabled = worlds.core_cat_life_enabled and current_world in ["cottage", "town"]
	add_child(cat)
	var arch_path := "res://assets/data/cat_archetype_g30.json" if worlds.g30_cat_enabled else CatCompanion.ARCHETYPE_DEFAULT_PATH
	cat.configure("cottage" if current_world == "town" else current_world, worlds.active_cat_anchors, worlds.active_cat_hazards, worlds, player, arch_path)
	cat_companion = cat
	if home_life != null:
		home_life.attach_cat()

func _capture_current_world_state() -> void:
	if current_world == "" or worlds == null or luminaires == null:
		return
	placed_items_by_world[current_world] = luminaires.serialize().get("items", [])
	var ws: Dictionary = {
		"doors": worlds.get_doors_state_dict(),
		"hearthEnabled": worlds.hearth_enabled,
		"seaWindowOpen": worlds.sea_window_open,
		"fixturesEnabled": lighting.fixtures_enabled if lighting != null else true,
	}
	if cat_companion != null and is_instance_valid(cat_companion):
		ws["cat"] = cat_companion.serialize()
	elif world_states.has(current_world) and world_states[current_world].has("cat"):
		ws["cat"] = world_states[current_world]["cat"]
	var boat = _coastal_boat()
	if boat != null:
		ws["coastalBoat"] = boat.snapshot()
	var bike = _coastal_bicycle()
	if bike != null:
		ws["coastalBicycle"] = bike.snapshot()
	world_states[current_world] = ws

func _restore_world_state_if_present(world_name: String) -> bool:
	if not world_states.has(world_name):
		return false
	var ws: Dictionary = world_states[world_name]
	if ws.has("fixturesEnabled"):
		lighting.set_fixtures_enabled(bool(ws["fixturesEnabled"]))
	if ws.has("hearthEnabled") and worlds.is_cottage_active:
		worlds.set_hearth_enabled(bool(ws["hearthEnabled"]))
	if ws.has("seaWindowOpen") and worlds.is_cottage_active:
		worlds.sea_window_open = bool(ws["seaWindowOpen"])
	if ws.has("doors") and ws["doors"] is Dictionary:
		worlds.apply_doors_state_dict(ws["doors"])
	var cat_ok = false
	if ws.has("cat") and ws["cat"] is Dictionary and not ws["cat"].is_empty():
		if cat_companion != null and is_instance_valid(cat_companion):
			# Offline rule: cat stays gently preserved at its last valid indoor state/position instead of resetting!
			cat_ok = cat_companion.deserialize(ws["cat"])
	return cat_ok

func load_world(world_name: String, with_samples: bool = true, layout_variant: String = "default", preserve_current_items: bool = false) -> void:
	var mount_started := Time.get_ticks_usec()
	if preserve_current_items and current_world != "":
		_capture_current_world_state()
	residents.unmount()
	current_world = world_name
	last_story_location = ""
	active_place_item_id = ""
	if home_life != null:
		home_life.clear_edit()
	_despawn_cat()
	luminaires.clear_all()
	luminaires.storage_scope = world_name + "_" + layout_variant
	player.clear_boat_mode()
	player.clear_bike_mode()
	player.collision_mask = 1
	worlds.clear_all()
	dive_gear = null
	if marine_journal != null:
		marine_journal.reset_tracking()
	current_world_def = {}

	if world_name in ["cottage", "town"]:
		var rec: Dictionary = worlds.mount_town() if world_name == "town" else worlds.mount_world("cottage_a87_phase1")
		if worlds.g27_dive_experience_enabled and world_name == "town":
			worlds.dive_experience = worlds.DiveExperienceScript.new()
			worlds.dive_experience.name = "G27DiveExperience"
			worlds.add_child(worlds.dive_experience)
			worlds.dive_experience.setup(worlds, audio_env)
		if worlds.sea_art_a03_enabled and world_name == "town":
			worlds.sea_art_a03 = worlds.SeaArtA03Script.new()
			worlds.sea_art_a03.name = "SeaArtA03"
			worlds.add_child(worlds.sea_art_a03)
			worlds.sea_art_a03.setup(worlds, audio_env, g34c_enabled)
		if worlds.g34b_marine_ecology_enabled and world_name == "town" and worlds.reef_water != null and worlds.reef_water.g20_stream != null:
			worlds.g34b_marine = worlds.G34BMarine.new()
			worlds.g34b_marine.name = "G34BMarineEcology"
			worlds.add_child(worlds.g34b_marine)
			worlds.g34b_marine.setup(worlds, foraging if g34c_enabled else null)
		var la02_args := OS.get_cmdline_user_args()
		if worlds.wreck_interior != null:
			worlds.wreck_interior.life_art_02_enabled = life_art_02_enabled and not la02_args.has("--no-la02-herring")
		if worlds.sea_life != null:
			worlds.sea_life.life_art_02_enabled = life_art_02_enabled and not la02_args.has("--no-la02-turtle")
		if worlds.reef_habitat != null:
			worlds.reef_habitat.life_art_02_enabled = life_art_02_enabled and not la02_args.has("--no-la02-avoid")
		if worlds.g34b_marine != null:
			worlds.g34b_marine.life_art_02_enabled = life_art_02_enabled and not la02_args.has("--no-la02-avoid")
		if g34c_enabled:
			dive_gear = DiveGearC.new()
			worlds.add_child(dive_gear)
			dive_gear.setup()
			dive_gear.reflect(audio_env.scuba_gear_mode, worlds.dive_experience != null and worlds.dive_experience.mask_rim_enabled)
		current_world_def = rec["def"]
		var sp = current_world_def["spawnPose"]
		var eye = sp["eye"]; var look = sp["look"]
		player.place_at_look(Vector3(float(eye[0]), float(eye[1]), float(eye[2])), Vector3(float(look[0]), float(look[1]), float(look[2])), float(current_world_def.get("eyeHeight", 1.64)))
	elif world_name == "cafe":
		var rec = worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(4.2, 1.56, 7.6), Vector3(0.4, 1.45, 0.0), 1.56)
	elif world_name == "grocery":
		var rec = worlds.mount_world("coastal_grocery_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(-2.0, 1.56, 6.2), Vector3(0.0, 1.40, 0.0), 1.56)
	elif world_name == "coexist":
		worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, "default")
		worlds.mount_world("coastal_grocery_01", Vector3(11.5, 0.0, -1.0), 0.0, 1.0, true, "default")
		worlds.mount_world("rendering_lab_01", Vector3(-10.0, 0.0, -2.0), 0.0, 1.0, true, "default")
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(1.5, 1.56, 11.2), Vector3(1.0, 1.40, -1.0), 1.56)
	else:
		var rec = worlds.mount_world("rendering_lab_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(0.0, 1.56, 5.2), Vector3(0.0, 1.35, 0.0), 1.56)

	luminaires.town_layout = worlds.town
	if placed_items_by_world.has(world_name):
		_apply_world_placements(world_name)
	elif with_samples:
		luminaires.spawn_sample_set(world_name, current_world_def)
		var default_lamp_on = (lighting.current_weather != "day")
		for e in luminaires.entries:
			if not bool(e.get("ownedByPlayer", false)):
				luminaires.set_enabled(str(e["id"]), default_lamp_on)
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	lighting.set_weather(lighting.current_weather)

	if foraging != null:
		foraging.mount_for_world(world_name, worlds.town)
		if g34c_enabled and is_instance_valid(worlds.g34b_marine):
			worlds.g34b_marine.seed_abalone_renewal()
	residents.mount(worlds.town)

	# Spawn reusable domestic cat companion in Cottage (or when cross-building verification is explicitly enabled)
	if cat_enabled and (world_name in ["cottage", "town"] or cat_mount_in_non_cottage):
		mount_cat_for_current_world()

	# Restore persisted cross-scene room state (cat, doors, hearth, seaWindow, fixtures) when returning!
	if preserve_current_items:
		_restore_world_state_if_present(world_name)
		_restore_coastal_boat()
		_restore_coastal_bicycle()

	if hud_layer != null:
		_refresh_hud_lists()
	latest_world_mount_ms = float(Time.get_ticks_usec()-mount_started)/1000.0

func _process(delta: float) -> void:
	if life_ui == null or not life_ui.any_panel_open():
		inventory.simulated_seconds += delta
	if play_story and life_ui != null:
		_tick_story(delta)
	worlds.update_environment_effects(delta, player.camera.global_position)
	var water_mix: float = 0.0
	if worlds.reef_water != null:
		worlds.reef_water.update_view(delta, player.camera, lighting)
		water_mix = worlds.reef_water.water_blend
		if life_ui != null and player.water_mode == player.WaterMode.SUBMERGED and not life_ui.any_panel_open() and Engine.get_process_frames()%12 == 0:
			var site: Dictionary = worlds.reef_water.discovery_near(player.camera.global_position)
			if not site.is_empty() and not residents.story.facts.has("arrive:"+site.id):
				residents.story.record("arrive",site.id)
				life_ui.show_toast("发现 · "+site.title+"   J 查看潜海手记",3.5)
	if player.water_recovery_notice != "" and life_ui != null:
		life_ui.show_toast(player.water_recovery_notice)
		player.water_recovery_notice = ""
	var indoors_now: bool = worlds.is_player_indoors(player.camera.global_position)
	lighting.update_energy_budget(player.camera.global_position, water_mix)
	worlds.update_energy_visibility(player.camera.global_position, water_mix, indoors_now)
	worlds.update_ocean_s2b(delta, player.camera.global_position, indoors_now)
	if audio_env != null and (life_ui == null or not life_ui.is_pause_menu_open()):
		var indoors = indoors_now
		var swim_effort := clampf(player.velocity.length() / 4.2, 0.0, 1.0) if player.water_mode != player.WaterMode.LAND else 0.0
		audio_env.update_environment(
			delta,
			lighting.current_weather,
			indoors,
			worlds.is_front_door_open(),
			worlds.sea_window_open,
			worlds.hearth_enabled,
			worlds.is_cottage_active,
			water_mix,
			swim_effort
		)
		if worlds.coast_life != null and is_instance_valid(worlds.coast_life):
			worlds.coast_life.update(delta, player.global_position, player.camera.global_position, lighting.current_weather, indoors, water_mix)
		if worlds.sea_life != null and is_instance_valid(worlds.sea_life):
			worlds.sea_life.update(delta, player.global_position, player.camera.global_position, indoors, water_mix)
		if worlds.reef_habitat != null and is_instance_valid(worlds.reef_habitat):
			worlds.reef_habitat.update(delta, player.global_position, player.camera.global_position, indoors, water_mix)
		if worlds.dive_experience != null and is_instance_valid(worlds.dive_experience):
			worlds.dive_experience.update(delta, player.camera, indoors, water_mix)
		if worlds.wreck_interior != null and is_instance_valid(worlds.wreck_interior):
			worlds.wreck_interior.update(delta, player.global_position, player.camera.global_position, indoors, water_mix)
			var wtoast: String = worlds.wreck_interior.consume_pending_toast()
			if wtoast != "" and life_ui != null:
				life_ui.show_toast(wtoast, 4.2)
		if worlds.sea_art_a01 != null and is_instance_valid(worlds.sea_art_a01):
			worlds.sea_art_a01.update(delta, player.global_position, player.camera.global_position, lighting.current_weather, indoors, water_mix)
		if worlds.sea_art_a02 != null and is_instance_valid(worlds.sea_art_a02):
			worlds.sea_art_a02.update(delta, player.global_position, player.camera.global_position, lighting.current_weather, indoors, water_mix)
		if worlds.sea_art_a03 != null and is_instance_valid(worlds.sea_art_a03):
			worlds.sea_art_a03.update(delta, player.global_position, player.camera.global_position, lighting.current_weather, indoors, water_mix)
		if is_instance_valid(worlds.g34b_marine):
			worlds.g34b_marine.update(delta, player.camera.global_position, indoors, water_mix)

	if marine_journal != null and life_ui != null:
		marine_journal.update(delta, self)

	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - _last_usec) / 1000.0
	_last_usec = now_usec
	if OS.has_feature("web") and qa_bridge_enabled:
		_tick_web_bridge(delta, wall_ms)

	if player != null and (bench_runner == null or not player.benchmark_override):
		if life_ui != null and not life_ui.any_panel_open():
			_update_contextual_crosshair_and_preview()
		elif player.preview_mesh != null:
			player.preview_mesh.visible = false
		if player.shoreline_notice_text != "":
			_set_status(player.shoreline_notice_text)
			if life_ui != null: life_ui.show_toast(player.shoreline_notice_text, 2.0)

	if life_ui != null and Engine.get_process_frames() % 15 == 0:
		life_ui.update_top_status(current_world, lighting.current_weather)

	if dev_tools_enabled and hud_perf != null and not hud_hidden and Engine.get_process_frames() % 10 == 0:
		var rid = get_viewport().get_viewport_rid()
		var cpu_ms = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var fps = Engine.get_frames_per_second()
		var calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var hearth_txt = ("炉火:开" if worlds.hearth_enabled else "炉火:关") if worlds.is_cottage_active else ""
		var cat_txt = ("猫:%s" % cat_companion.state) if (cat_companion != null and is_instance_valid(cat_companion)) else "猫:关"
		var aud_txt = "静音" if audio_env.muted else ("音量:%d%%" % int(round(audio_env.master_volume * 100.0)))
		var sh_txt = "贝壳值:%d" % (inventory.get_total_shell_value() if inventory != null else 0)
		hud_perf.text = "TE-G05 Godot 4.7 | %s | %s | %s | %s | %s | %s %s | %d FPS | Wall:%.1fms CPU:%.2fms | Calls:%d" % [
			current_world, lighting.current_weather, lighting.quality_tier, sh_txt, cat_txt, hearth_txt, aud_txt,
			fps, wall_ms, cpu_ms, int(calls)
		]

func _tick_story(delta: float) -> void:
	if worlds.town == null or life_ui.any_panel_open() or residents.story.data.is_empty():
		return
	var story = residents.story
	if story.intro == "pending":
		var card: Dictionary = story.data.introduction
		story_modal = "introduction"
		life_ui.present_dialogue(card.title, card.text, [card.read, card.skip], [_dismiss_intro.bind("read"), _dismiss_intro.bind("skipped")])
		return
	if Engine.get_process_frames() % 12 == 0 and player.water_mode == player.WaterMode.LAND:
		var location: String = worlds.town.building_at(player.global_position)
		if location == "":
			location = "town_street" if worlds.town.story_street_at(player.global_position) else ""
			for point in worlds.town.data.semanticPoints:
				if point.has("at") and str(point.id) in story.data.locations and player.global_position.distance_to(worlds.town.vector(point.at)) < 1.6:
					location = point.id
					break
		if location != last_story_location:
			last_story_location = location
			if location != "":
				story.record("arrive", location)
	if story.change_title != "":
		life_ui.show_toast(story.change_title, 3.5)
		story.change_title = ""
	if story.chapter == story.data.chapters.size() and not story.ending_seen:
		if Vector2(player.velocity.x, player.velocity.z).length() > 0.1:
			ending_still_seconds = 0.0
			return
		ending_still_seconds += delta
		if ending_still_seconds < 0.65:
			return
		var ending: Dictionary = story.ending_card()
		story_modal = "ending"
		life_ui.present_dialogue(ending.title, ending.text, [ending.close], [life_ui.close_all_panels])

func _dismiss_intro(status: String) -> void:
	residents.story.intro = status
	life_ui.close_all_panels()

func _on_story_panel_closed() -> void:
	if story_modal == "introduction" and residents.story.intro == "pending":
		residents.story.intro = "skipped"
	elif story_modal == "ending":
		residents.story.ending_seen = true
	story_modal = ""


# Read the full survey even when sectors are unmounted. A generation is
# committed only with a successful catch. Pre-cycle saves prove one per ID.
func dive_journal() -> Dictionary:
	var sites: Array[String] = []
	var counts: Dictionary = {}
	var total := 0
	var reef = worlds.reef_water
	if reef != null:
		var specs: Array = reef.survey.spawns.duplicate()
		for cell in reef.coast.cells.values():
			specs.append_array(cell.get("forage", []))
			if cell.has("discovery") and residents.story.facts.has("arrive:"+cell.discovery.id):
				sites.append(cell.discovery.title)
		for spec in specs:
			if not inventory.collected_forage.has(spec.id):
				continue
			var n := int(inventory.renewable.get(spec.id, {}).get("generation", 1))
			counts[spec.item] = int(counts.get(spec.item, 0)) + n
			total += n
		# TE-G21 dynamic streamed crabs (stable ID prefix g21_crab:<tx>:<tz>:<slot>).
		for fid in inventory.collected_forage.keys():
			var fid_s := str(fid)
			if fid_s.begins_with("g21_crab:"):
				var n := int(inventory.renewable.get(fid_s, {}).get("generation", 1))
				counts["reef_crab"] = int(counts.get("reef_crab", 0)) + n
				total += n
		if worlds.wreck_interior != null and is_instance_valid(worlds.wreck_interior) and worlds.wreck_interior.clue_observed:
			sites.append(worlds.wreck_interior.JOURNAL_NOTE)
	if g34c_enabled:
		for id in DiveJournalC.ABALONE_IDS:
			if inventory.collected_forage.has(id):
				var count := int(inventory.renewable.get(id, {}).get("generation", 1))
				counts["reef_abalone"] = int(counts.get("reef_abalone", 0)) + count
				total += count
	return {"sites":sites, "counts":counts, "total":total}

func _toggle_journal() -> void:
	if life_ui != null and not life_ui.is_dialogue_open():
		var journal := dive_journal()
		if marine_journal != null:
			var boat = _coastal_boat()
			journal.merge(marine_journal.pages(boat.cargo if is_instance_valid(boat) else {}))
			if is_instance_valid(worlds.wreck_interior) and worlds.wreck_interior.clue_observed:
				journal["transientClue"] = worlds.wreck_interior.JOURNAL_NOTE
		if not is_instance_valid(life_ui.journal_panel):
			_journal_restore_capture = player.mouse_captured
		life_ui.toggle_journal(journal)

func _setup_life_ui() -> void:
	if life_ui != null and is_instance_valid(life_ui):
		return
	life_ui = LifeLoopUIScript.new()
	add_child(life_ui)
	var has_s := _has_session_save()
	life_ui.setup(inventory, lighting.quality_tier, audio_env.master_volume, audio_env.muted, has_s)
	life_ui.journal_requested.connect(_toggle_journal)
	if lighting.supports_upsampling():
		life_ui.enable_upsampling_setting(lighting.upsampling_enabled, lighting.upsampling_scale)
		life_ui.upsampling_changed.connect(lighting.set_upsampling_enabled)
	life_ui.home_item_use_requested.connect(_use_home_inventory_item)
	life_ui.place_item_requested.connect(func(iid: String):
		if home_life != null:
			home_life.clear_edit()
			if home_life.edit_blocked():
				_home_feedback(_placement_reason_label("EDIT_BLOCKED"))
				return
		active_place_item_id = iid
		active_place_yaw_offset = 0.0
		var nm = str(inventory.get_def(iid).get("name", iid))
		_set_status("进入摆放模式「%s」：对准合法表面按 E 摆放 · Q 旋转 · Esc 取消" % nm)
		life_ui.show_toast("对准桌面或地面按 E 摆放「%s」，Q 旋转，Esc 取消" % nm)
	)
	life_ui.cargo_transfer_requested.connect(func(item: String, stow: bool):
		var result := transfer_boat_resource(item, stow)
		_refresh_boat_cargo()
		life_ui.refresh_inventory_ui()
		life_ui.set_has_save(_has_session_save())
		life_ui.show_toast(str(result.message))
	)
	life_ui.trade_offer_requested.connect(func(oid: String):
		var tres = execute_trade_offer(oid)
		life_ui.refresh_shop_ui()
		life_ui.show_toast(str(tres.get("message", "")))
		_set_status(str(tres.get("message", "")))
	)
	life_ui.save_game_requested.connect(func():
		var sr = save_session_state()
		life_ui.set_has_save(bool(sr.get("saved", false)) or _has_session_save())
		life_ui.show_toast(str(sr.get("message", "已保存进度" if sr.get("saved", false) else "保存失败")))
	)
	life_ui.load_game_requested.connect(func():
		var lr = load_session_state()
		if bool(lr.get("loaded", false)):
			life_ui.close_all_panels()
		life_ui.show_toast(str(lr.get("message", "已恢复存档进度" if lr.get("loaded", false) else "读取失败")), 4.0)
	)
	life_ui.new_game_requested.connect(func():
		residents.unmount()
		residents.reset()
		inventory.reset_new_game()
		placed_items_by_world.clear()
		r01_placed_items_pending = false
		world_states.clear()
		active_place_item_id = ""
		load_world("town" if current_world == "town" else "cottage", true, "default", false)
		lighting.set_weather("day")
		life_ui.close_all_panels()
		life_ui.show_toast("已开始新的海边小屋生活体验")
	)
	life_ui.quit_game_requested.connect(request_game_exit)
	life_ui.quality_changed.connect(func(tier: String):
		lighting.set_quality_tier(tier)
		life_ui.set_quality_display(lighting.quality_tier)
		life_ui.show_toast("画质档位已切换为 " + tier)
	)
	life_ui.volume_changed.connect(func(vol: float, muted: bool):
		audio_env.set_master_volume(vol)
		if audio_env.muted != muted:
			audio_env.toggle_mute()
	)
	life_ui.dialogue_closed.connect(residents.end_dialogue)
	life_ui.dialogue_closed.connect(_on_story_panel_closed)
	life_ui.dialogue_closed.connect(func():
		if home_activity_open:
			home_activity_open = false
			_restore_home_activity_input.call_deferred()
	)
	life_ui.journal_closed.connect(func():
		if _journal_restore_capture:
			_restore_journal_capture.call_deferred()
		_journal_restore_capture = false
	)
	life_ui.panel_visibility_changed.connect(func(any_open: bool):
		residents.process_mode = Node.PROCESS_MODE_DISABLED if life_ui.is_pause_menu_open() else Node.PROCESS_MODE_INHERIT
		player.ui_input_blocked = any_open
		audio_env.set_paused(life_ui.is_pause_menu_open())
		if is_instance_valid(cat_companion):
			cat_companion.set_audio_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.coast_life != null and is_instance_valid(worlds.coast_life):
			worlds.coast_life.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.sea_life != null and is_instance_valid(worlds.sea_life):
			worlds.sea_life.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.reef_habitat != null and is_instance_valid(worlds.reef_habitat):
			worlds.reef_habitat.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.dive_experience != null and is_instance_valid(worlds.dive_experience):
			worlds.dive_experience.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.wreck_interior != null and is_instance_valid(worlds.wreck_interior):
			worlds.wreck_interior.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.sea_art_a01 != null and is_instance_valid(worlds.sea_art_a01):
			worlds.sea_art_a01.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.sea_art_a02 != null and is_instance_valid(worlds.sea_art_a02):
			worlds.sea_art_a02.set_paused(life_ui.is_pause_menu_open())
		if worlds != null and worlds.sea_art_a03 != null and is_instance_valid(worlds.sea_art_a03):
			worlds.sea_art_a03.set_paused(life_ui.is_pause_menu_open())
		var pause_bike = _coastal_bicycle()
		if pause_bike != null and is_instance_valid(pause_bike):
			pause_bike.set_paused(life_ui.is_pause_menu_open())
		if any_open:
			if home_life != null:
				home_life.clear_edit()
			player.set_mouse_capture(false)
	)

func _placement_surface_label(surface: String) -> String:
	return {"floor": "地面", "tabletop": "桌面", "counter": "台面", "desk": "书桌",
		"bench": "长椅", "shelf": "搁板", "porch": "门廊", "terrain": "户外地面"}.get(surface, "这里")

func _placement_reason_label(reason: String) -> String:
	match reason.get_slice(":", 0):
		"NO_SURFACE_HIT_OUT_OF_RANGE": return "请靠近并对准支撑面"
		"SURFACE_TOO_STEEP_OR_WALL": return "这里太陡"
		"DISALLOWED_SURFACE": return "这个物品需要别的支撑面"
		"OVERLAP_OR_CLIPPING": return "附近有物品挡住了"
		"UNSUPPORTED_OVERHANG": return "请往支撑面中央移"
		"PRIVATE_HOME_ONLY": return "只能摆在自家室内、门廊或许可的院内位置"
		"KEEP_PASSAGE_CLEAR": return "请留出门口通道"
		"KEEP_SEAT_CLEAR": return "请给原有座位留出起身空间"
		"KEEP_BOWLS_CLEAR": return "请给猫碗留出空间"
		"NO_SAFE_ACCESS": return "请给座位或猫用品留出安全的落脚点"
		"EDIT_BLOCKED": return "请站在陆地上，并关闭面板后再布置"
		"ITEM_OCCUPIED": return "正在使用，请等它空出来"
		"AIM_AT_OWNED", "NOT_PLAYER_OWNED": return "请对准你摆放的物品"
		_: return "请另选一个位置"

func _update_contextual_crosshair_and_preview() -> void:
	var ray = player.get_aim_ray()
	var space = get_world_3d().direct_space_state
	if home_life != null and home_life.moving_id != "":
		var rec: Dictionary = luminaires.by_id.get(home_life.moving_id, {})
		if rec.is_empty() or home_life.edit_blocked():
			home_life.clear_edit()
		else:
			var move_pose: Dictionary = home_life.preview(ray, rec.assetId, rec.id)
			player.update_preview(move_pose)
			var verb: String = "旋转" if home_life.rotate_in_place else "移动"
			var hint := "[E] 确认%s · [Q] 转 45°" % verb if move_pose.valid else _placement_reason_label(move_pose.reason)
			life_ui.set_prompt("「%s」 %s · [Esc] 取消" % [luminaires.get_label(rec.assetId), hint])
			return
	if active_place_item_id != "":
		var def = inventory.get_def(active_place_item_id)
		var aid = str(def.get("assetId", ""))
		if aid != "":
			if home_life != null and home_life.edit_blocked():
				home_life.clear_edit()
				return
			var vr = home_life.preview(ray, aid) if home_life != null else luminaires.validate_placement(space, ray["origin"], ray["dir"], aid)
			player.update_preview(vr)
			var nm = str(def.get("name", active_place_item_id))
			if bool(vr.get("valid", false)):
				life_ui.set_prompt("[E] 摆放「%s」(%s) · [Q] 旋转 · [Esc] 取消" % [nm, _placement_surface_label(str(vr.get("surfaceType", "")))])
			else:
				life_ui.set_prompt("不可摆放「%s」(%s) · [Esc] 取消" % [nm, _placement_reason_label(str(vr.get("reason", "")))])
			return
	elif dev_tools_enabled:
		var ptypes = luminaires.get_placeable_types()
		if selected_type_idx < ptypes.size():
			var vr = luminaires.validate_placement(space, ray["origin"], ray["dir"], ptypes[selected_type_idx])
			player.update_preview(vr)
	else:
		if player.preview_mesh != null:
			player.preview_mesh.visible = false

	var boat = _coastal_boat()
	if boat != null:
		var boat_prompt: String = boat.prompt(player)
		if not boat_prompt.is_empty():
			life_ui.set_prompt(boat_prompt)
			return
	var bike = _coastal_bicycle()
	if bike != null:
		var bike_prompt: String = bike.prompt(player)
		if not bike_prompt.is_empty():
			life_ui.set_prompt(bike_prompt)
			return

	# Contextual prompt priority (real physics occlusion + strict facing cone!)
	var ftarget = foraging.find_forage_target(ray["origin"], ray["dir"], 2.6, space, player.water_mode == player.WaterMode.SUBMERGED) if foraging != null else {}
	if not ftarget.is_empty():
		var fd = inventory.get_def(str(ftarget["item_id"]))
		var action := "捕捞" if ftarget.has("water_id") else "拾取"
		life_ui.set_prompt("[E] %s %s（+%d 贝壳值）" % [action, str(fd.get("name", "")), int(fd.get("shellValue", 1))])
		return
	if player.water_mode != player.WaterMode.LAND:
		life_ui.set_prompt(player.water_notice)
		return
	if is_instance_valid(dive_gear) and dive_gear.target(ray, foraging, space):
		life_ui.set_prompt("[E] 放回水肺" if audio_env.scuba_gear_mode else "[E] 选用水肺")
		return
	var resident := residents.find_resident(ray["origin"], ray["dir"], space) if not residents.actors.is_empty() else ""
	if resident != "":
		life_ui.set_prompt("[E] 与%s交谈" % residents.specs[resident]["name"])
		return
	var ztarget = foraging.find_zone_target(player.global_position, ray["dir"], space, ray["origin"]) if foraging != null else {}
	if not ztarget.is_empty():
		life_ui.set_prompt("[E] " + str(ztarget["label"]))
		return
	var itarget = luminaires.find_item_at_ray(space, ray["origin"], ray["dir"])
	if not itarget.is_empty():
		var lbl = luminaires.get_label(str(itarget["assetId"]))
		if home_life != null:
			var item_spec: Dictionary = luminaires.get_item_spec(itarget.assetId)
			var controls := {"seat": "[C] 落座", "read": "[E] 阅读", "toy": "[E] 轻拨", "planter": "[E] 观察"}
			var action: String = "[E] 开关" if itarget.isLuminaire else controls.get(item_spec.get("use", ""), "")
			var edit := " · [G] 移动 · [Q] 旋转 · [Z] 收回" if itarget.ownedByPlayer and not home_life.edit_blocked() else ""
			life_ui.set_prompt("%s「%s」%s" % [action, lbl, edit])
			return
		var own_hint = " · [Z] 收回背包" if bool(itarget.get("ownedByPlayer", false)) else ""
		if bool(itarget.get("isLuminaire", false)):
			life_ui.set_prompt("[E] 开关「%s」%s · [G] 移动 · [Q] 旋转" % [lbl, own_hint])
		else:
			life_ui.set_prompt("「%s」%s · [G] 移动 · [Q] 旋转" % [lbl, own_hint])
		return
	if cat_companion != null and is_instance_valid(cat_companion):
		var bowl: String = cat_companion.find_bowl_target(ray["origin"], ray["dir"])
		if not bowl.is_empty():
			life_ui.set_prompt(cat_companion.bowl_prompt(bowl))
			return
		var to_c = cat_companion.pet_focus() - ray["origin"]
		if to_c.length() <= 2.10 and ray["dir"].normalized().dot(to_c.normalized()) >= 0.58:
			life_ui.set_prompt(cat_companion.pet_prompt())
			return
	life_ui.set_prompt("")

func travel_to_world(target_world: String) -> void:
	load_world(target_world, true, "default", true)
	var msg = "已前往海边杂货铺（显式场景切换，走近柜台按 E 兑换）" if target_world == "grocery" else "已返回海边小屋（按 I 打开背包摆放物品）"
	_set_status(msg)
	if life_ui != null: life_ui.show_toast(msg)

func execute_trade_offer(offer_id: String) -> Dictionary:
	var res = inventory.try_trade_offer(offer_id)
	if bool(res.get("ok", false)):
		residents.story.record("trade", offer_id)
		if foraging != null:
			foraging.play_trade_chime()
	return res

func place_owned_item_at_ray(item_id: String, ray_origin: Vector3, ray_dir: Vector3, simulate_spawn_fail: bool = false) -> Dictionary:
	if home_life != null and home_life.edit_blocked():
		return {"ok": false, "reason": "EDIT_BLOCKED", "message": _placement_reason_label("EDIT_BLOCKED")}
	if player.water_mode != player.WaterMode.LAND:
		return {"ok": false, "reason": "WATER_PLACEMENT", "message": "请返岸后摆放物品"}
	if inventory.get_count(item_id) <= 0:
		inventory.stats["placementsRejected"] = int(inventory.stats["placementsRejected"]) + 1
		return {"ok": false, "reason": "NOT_OWNED_IN_INVENTORY", "message": "背包中没有该物品"}
	var def = inventory.get_def(item_id)
	var aid = str(def.get("assetId", ""))
	if aid == "" or not def.get("placeable", false):
		inventory.stats["placementsRejected"] = int(inventory.stats["placementsRejected"]) + 1
		return {"ok": false, "reason": "NOT_PLACEABLE", "message": "该物品不可摆放"}
	var vr = home_life.preview({"origin": ray_origin, "dir": ray_dir}, aid) if home_life != null 		else luminaires.validate_placement(get_world_3d().direct_space_state, ray_origin, ray_dir, aid)
	if not bool(vr.get("valid", false)):
		inventory.stats["placementsRejected"] = int(inventory.stats["placementsRejected"]) + 1
		return {"ok": false, "reason": str(vr.get("reason", "INVALID")), "message": "未摆放 · " + _placement_reason_label(str(vr.get("reason", "INVALID"))) }
	# Transactional deduct + spawn with real rollback if spawn fails!
	var inv_snap = inventory.snapshot_state()
	var rem = inventory.remove_item(item_id, 1)
	if not bool(rem.get("ok", false)):
		inventory.restore_snapshot(inv_snap)
		return {"ok": false, "reason": "DEDUCT_FAILED"}
	var meta: Dictionary = rem.get("meta", {})
	var init_on = bool(meta.get("enabled", true))
	var init_scale = float(meta.get("intensityScale", 1.0))
	var custom_id = str(meta.get("instanceId", ""))
	var rec: Dictionary = {}
	if home_life != null and not simulate_spawn_fail:
		custom_id = _home_instance_id(custom_id, aid)
		simulate_spawn_fail = custom_id == ""
	if not simulate_spawn_fail:
		rec = luminaires.spawn(aid, vr["at"], float(vr["yaw"]) + (active_place_yaw_offset if home_life == null else 0.0), init_on, init_scale, custom_id, str(vr["surfaceType"]), true, item_id)
	if rec.is_empty() or not rec.has("id") or not luminaires.by_id.has(str(rec["id"])):
		inventory.restore_snapshot(inv_snap)
		inventory.stats["placementsRejected"] = int(inventory.stats["placementsRejected"]) + 1
		return {"ok": false, "reason": "SPAWN_FAILED_ROLLED_BACK", "message": "摆放生成失败，已自动回滚背包"}
	selected_lum_id = rec["id"]
	placed_items_by_world[current_world] = luminaires.serialize().get("items", [])
	inventory.stats["placementsCompleted"] = int(inventory.stats["placementsCompleted"]) + 1
	residents.story.record("place", item_id)
	if home_life != null:
		home_life.clear_edit()
	elif inventory.get_count(item_id) <= 0 and active_place_item_id == item_id:
		active_place_item_id = ""
	_refresh_hud_lists()
	if life_ui != null: life_ui.refresh_inventory_ui()
	return {"ok": true, "instanceId": rec["id"], "surfaceType": str(vr["surfaceType"]), "remaining": inventory.get_count(item_id), "message": "已摆放「%s」至 %s" % [str(def.get("name", item_id)), str(vr["surfaceType"])]}

func _home_instance_id(reclaimed_id: String, asset_id: String) -> String:
	var used: Dictionary = luminaires.by_id.duplicate()
	for world in placed_items_by_world:
		if world != current_world:
			for item in placed_items_by_world[world]:
				used[item.instanceId] = true
	for list in inventory.stored_instance_meta.values():
		for meta in list:
			used[str(meta.get("instanceId", ""))] = true
	if reclaimed_id != "":
		return "" if used.has(reclaimed_id) else reclaimed_id
	var serial: int = luminaires.seq + 1
	var uid := "%s-%s-%d" % [luminaires.storage_scope, asset_id, serial]
	while used.has(uid):
		serial += 1
		uid = "%s-%s-%d" % [luminaires.storage_scope, asset_id, serial]
	return uid

func reclaim_placed_item(uid: String) -> Dictionary:
	if uid == "" or not luminaires.by_id.has(uid):
		return {"ok": false, "reason": "NOT_FOUND", "message": "未找到目标物品"}
	var rec = luminaires.by_id[uid]
	if home_life != null:
		var blocked: String = home_life.mutable_reason(rec)
		if blocked.is_empty() and home_life.edit_blocked():
			blocked = "EDIT_BLOCKED"
		if not blocked.is_empty():
			return {"ok": false, "reason": blocked, "message": _placement_reason_label(blocked)}
	if not bool(rec.get("ownedByPlayer", false)) and not dev_tools_enabled:
		return {"ok": false, "reason": "NOT_PLAYER_OWNED", "message": "该固定样例物品不可收回"}
	var iid = str(rec.get("catalogItemId", ""))
	if iid == "":
		iid = inventory.get_item_id_for_asset(str(rec["assetId"]))
	if iid == "":
		return {"ok": false, "reason": "NO_CATALOG_ID"}
	var preserve_meta = {
		"instanceId": uid,
		"enabled": bool(rec.get("enabled", true)),
		"intensityScale": float(rec.get("intensityScale", 1.0)),
	}
	var add_r = inventory.add_item(iid, 1, preserve_meta)
	if not bool(add_r.get("ok", false)):
		# Reclaim failed -> placed world item MUST remain untouched!
		return {"ok": false, "reason": "INVENTORY_FULL", "message": "背包已满，无法收回（场景物品保留原位）"}
	luminaires.remove(uid)
	placed_items_by_world[current_world] = luminaires.serialize().get("items", [])
	inventory.stats["reclaimsCompleted"] = int(inventory.stats["reclaimsCompleted"]) + 1
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	if life_ui != null: life_ui.refresh_inventory_ui()
	return {"ok": true, "item_id": iid, "instanceId": uid, "count": inventory.get_count(iid), "message": "已将「%s」收回背包（保留原属性）" % str(inventory.get_def(iid).get("name", iid))}

const SAVE_V2_PATH := "user://tidehaven_save_v2.json"
# A valid save that belongs to a candidate which is off is refused as incompatible,
# never archived as damaged and never overwritten (G31 rule, extended to G32).
const INCOMPATIBLE_TOWN_STORY_REASONS := ["INCOMPATIBLE_TOWN_STORY", "INVALID_TOWN_STORY_STATE", "INVALID_G33B_STATE"]
const INCOMPATIBLE_REASONS := ["INCOMPATIBLE_HOME_LIFE", "INCOMPATIBLE_RESIDENT_SCHEDULE",
	"INCOMPATIBLE_TOWN_STORY", "INVALID_TOWN_STORY_STATE", "INVALID_G33B_STATE", "INCOMPATIBLE_G34C", "INVALID_G34C_STATE"]
const SUPPORTED_SCHEMAS := ["2.0.0", "2.1.0"]
const VALID_WORLDS := ["cottage", "grocery", "cafe", "lab", "coexist", "town"]
const VALID_WEATHERS := ["day", "overcast", "night"]

func _is_valid_vec3_arr(v: Variant) -> bool:
	if not (v is Array) or v.size() != 3:
		return false
	for c in v:
		if typeof(c) != TYPE_INT and typeof(c) != TYPE_FLOAT:
			return false
		var f = float(c)
		if is_nan(f) or is_inf(f) or abs(f) > 500.0:
			return false
	return true

func validate_save_payload(d: Variant, allow_v1_legacy: bool = false, importing_g33a := false, importing_g34b := false) -> Dictionary:
	if not (d is Dictionary):
		return {"valid": false, "reason": "CORRUPTED_JSON_NOT_DICT"}
	var c_owned := DiveJournalC.owns_payload(d)
	if c_owned and (not g34c_enabled or importing_g34b):
		return {"valid": false, "reason": "INCOMPATIBLE_G34C"}
	if g34c_enabled and not importing_g34b:
		if d.get("diveJournal") != DiveJournalC.MARKER or d.get("schemaVersion") != "2.1.0" \
				or not DiveJournalC.valid_observations(d.get("diveObservationsV1")):
			return {"valid": false, "reason": "INVALID_G34C_STATE"}
	var resident_data: Variant = d.get("residentLife")
	var has_town_story_tags := ResidentLife.has_town_story_tags(resident_data)
	var marker: Variant = d.get("townStory")
	var has_b_state := ResidentLife.has_g33b_state(resident_data)
	if marker == "g33b" and not g33b_enabled:
		return {"valid": false, "reason": "INCOMPATIBLE_TOWN_STORY"}
	if has_b_state and marker != "g33b":
		return {"valid": false, "reason": "INVALID_G33B_STATE"}
	if g33b_enabled:
		var version: Variant = resident_data.get("version") if resident_data is Dictionary else null
		var version_ok: bool = typeof(version) in [TYPE_INT, TYPE_FLOAT] and (float(version) == 3.0
			or (importing_g33a and float(version) == 2.0))
		if marker != ("g33" if importing_g33a else "g33b") or not version_ok or d.get("residentSchedule") != "g32":
			return {"valid": false, "reason": "INVALID_G33B_STATE"}
	if d.has("townStory") or has_town_story_tags:
		if not town_story_enabled or (d.has("townStory") and marker not in ["g33", "g33b"]):
			return {"valid": false, "reason": "INCOMPATIBLE_TOWN_STORY"}
		if not d.has("townStory") or not residents.valid_town_story_tags(resident_data):
			return {"valid": false, "reason": "INVALID_TOWN_STORY_STATE"}
	if d.has("homeLife") and (home_life == null or d.homeLife != "g31"):
		return {"valid": false, "reason": "INCOMPATIBLE_HOME_LIFE"}
	if d.has("residentSchedule") and (not resident_schedule_enabled or d.residentSchedule != "g32"):
		return {"valid": false, "reason": "INCOMPATIBLE_RESIDENT_SCHEDULE"}
	# A version-3 resident section is owned by the resident schedule candidate even when
	# its marker is missing: refuse it as incompatible instead of treating it as damaged.
	var resident_version: Variant = d.residentLife.get("version", 0) if d.get("residentLife") is Dictionary else 0
	if not resident_schedule_enabled and typeof(resident_version) in [TYPE_INT, TYPE_FLOAT] and float(resident_version) == 3.0:
		return {"valid": false, "reason": "INCOMPATIBLE_RESIDENT_SCHEDULE"}
	var sv = str(d.get("schemaVersion", ""))
	if allow_v1_legacy and sv == "":
		sv = "1.0.0"
	if not (sv in SUPPORTED_SCHEMAS) and not (allow_v1_legacy and sv == "1.0.0"):
		return {"valid": false, "reason": "UNSUPPORTED_SCHEMA:" + sv}
	var w = str(d.get("world", ""))
	if not (w in VALID_WORLDS):
		return {"valid": false, "reason": "INVALID_WORLD_ID:" + w}
	if d.has("townLayout"):
		var compatible: bool = worlds.g23_town_enabled and (d.townLayout == "g23-v3"
			or (worlds.g23_r01_enabled and d.townLayout == WorldLoaderScript.TownScript.R01_SAVE_LAYOUT))
		if not compatible:
			return {"valid": false, "reason": "INCOMPATIBLE_TOWN_LAYOUT"}
	var wt = str(d.get("weather", "day"))
	if not (wt in VALID_WEATHERS):
		return {"valid": false, "reason": "INVALID_WEATHER:" + wt}
	if d.has("player"):
		var pd = d["player"]
		if not (pd is Dictionary) or (pd.has("pos") and not _is_valid_vec3_arr(pd["pos"])):
			return {"valid": false, "reason": "INVALID_PLAYER_POSE"}
	if d.has("inventory"):
		var iv = inventory.validate_serialized_dict(d["inventory"])
		if not bool(iv.get("valid", false)):
			return iv
	if d.has("legacyR01TownState") and (d.get("townLayout") != WorldLoaderScript.TownScript.R01_SAVE_LAYOUT
		or not d.legacyR01TownState is bool or w == "town"):
		return {"valid": false, "reason": "INVALID_R01_MIGRATION_STATE"}
	var corrected_actors: bool = d.get("townLayout") == WorldLoaderScript.TownScript.R01_SAVE_LAYOUT and not d.get("legacyR01TownState", false)
	if d.has("residentLife") and not residents.validate(d["residentLife"], corrected_actors):
		if g33b_enabled:
			return {"valid": false, "reason": "INVALID_G33B_STATE"}
		return {"valid": false, "reason": "INVALID_RESIDENT_LIFE"}
	var seen_ids: Dictionary = {}
	if d.get("homeLife") == "g31":
		var inv: Dictionary = d.get("inventory", {})
		var metadata = inv.get("storedInstanceMeta", {})
		if not metadata is Dictionary:
			return {"valid": false, "reason": "INVALID_INSTANCE_METADATA"}
		for iid in metadata:
			var records = metadata[iid]
			if not records is Array or records.size() > int(inv.get("stacks", {}).get(iid, 0)):
				return {"valid": false, "reason": "INVALID_INSTANCE_METADATA"}
			for meta in records:
				if not meta is Dictionary or str(meta.get("instanceId", "")) == "" or seen_ids.has(str(meta.instanceId)):
					return {"valid": false, "reason": "DUPLICATE_OR_MISSING_STORED_INSTANCE_ID"}
				seen_ids[str(meta.instanceId)] = true
	if d.has("placedByWorld"):
		var pbw = d["placedByWorld"]
		if not (pbw is Dictionary):
			return {"valid": false, "reason": "PLACED_BY_WORLD_NOT_DICT"}
		for wn in pbw.keys():
			if not (str(wn) in VALID_WORLDS):
				return {"valid": false, "reason": "INVALID_PLACED_WORLD:" + str(wn)}
			var arr = pbw[wn]
			if not (arr is Array):
				return {"valid": false, "reason": "PLACED_LIST_NOT_ARRAY:" + str(wn)}
			for item in arr:
				if not (item is Dictionary):
					return {"valid": false, "reason": "PLACED_ITEM_NOT_DICT"}
				var iid = str(item.get("instanceId", item.get("id", "")))
				var aid = str(item.get("assetId", ""))
				if iid == "" or aid == "":
					return {"valid": false, "reason": "PLACED_ITEM_MISSING_ID_OR_ASSET"}
				if seen_ids.has(iid):
					return {"valid": false, "reason": "DUPLICATE_INSTANCE_ID:" + iid}
				seen_ids[iid] = true
				if not luminaires.contract["items"].has(aid):
					return {"valid": false, "reason": "UNKNOWN_PLACED_ASSET:" + aid}
				if luminaires.contract["items"][aid].get("feature") == "g31":
					if home_life == null or not d.has("homeLife"):
						return {"valid": false, "reason": "INCOMPATIBLE_HOME_LIFE"}
					var key: String = str(item.get("catalogItemId", ""))
					if not item.get("ownedByPlayer", false) or inventory.get_def(key).get("assetId") != aid or not library.has_asset(aid):
						return {"valid": false, "reason": "INVALID_HOME_ITEM_OWNERSHIP:" + iid}
				if typeof(item.get("yaw")) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(item.yaw)):
					return {"valid": false, "reason": "INVALID_ITEM_YAW:" + iid}
				var building_id: String = str(item.get("buildingInstanceId", ""))
				if building_id != "":
					var buildings: Array = WorldLoaderScript.TownScript.definition()["buildings"]
					var known := buildings.any(func(rec): return str(rec["instanceId"]) == building_id)
					if not known and worlds.g23_town_enabled:
						var lots: Array = WorldLoaderScript.TownScript.production_definition()["buildings"]
						known = lots.any(func(lot): return lot.get("interior", false) and str(lot.id) == building_id)
					if str(wn) != "town" or not known:
						return {"valid": false, "reason": "INVALID_BUILDING_SCOPE:" + building_id}
					if not _is_valid_vec3_arr(item.get("localAt")) or typeof(item.get("localYaw")) not in [TYPE_FLOAT, TYPE_INT]:
						return {"valid": false, "reason": "INVALID_BUILDING_LOCAL_POSE:" + iid}
				var pos_v = item.get("at", item.get("pos", null))
				if not _is_valid_vec3_arr(pos_v):
					return {"valid": false, "reason": "INVALID_PLACED_ITEM_POS:" + iid}
	if d.has("cat") and d["cat"] is Dictionary and not d["cat"].is_empty():
		if d["cat"].has("pos") and not _is_valid_vec3_arr(d["cat"]["pos"]):
			return {"valid": false, "reason": "INVALID_CAT_POS"}
	var saved_boat: Dictionary = {}
	if d.has("worldStates"):
		var wss = d["worldStates"]
		if not (wss is Dictionary):
			return {"valid": false, "reason": "WORLD_STATES_NOT_DICT"}
		for wn in wss.keys():
			var ws = wss[wn]
			if ws is Dictionary and ws.has("coastalBoat"):
				if wn != "town" or not worlds.g22_boating_enabled or not WorldLoaderScript.CoastalBoatScript.validate_snapshot(ws["coastalBoat"], inventory):
					return {"valid": false, "reason": "INVALID_COASTAL_BOAT"}
				saved_boat = ws["coastalBoat"]
			if ws is Dictionary and ws.has("coastalBicycle") and worlds.g29_bicycle_enabled:
				if wn != "town" or not WorldLoaderScript.CoastalBicycleScript.validate_snapshot(ws["coastalBicycle"]):
					return {"valid": false, "reason": "INVALID_COASTAL_BICYCLE"}
			if ws is Dictionary and ws.has("cat") and ws["cat"] is Dictionary and ws["cat"].has("pos"):
				if not _is_valid_vec3_arr(ws["cat"]["pos"]):
					return {"valid": false, "reason": "INVALID_WORLD_STATE_CAT_POS:" + str(wn)}
	if d.get("player", {}).has("aboard"):
		var pd: Dictionary = d["player"]
		if w != "town" or saved_boat.is_empty() or pd["aboard"] != saved_boat.id or not pd.has("pos"):
			return {"valid": false, "reason": "INVALID_BOAT_RIDER"}
		if Vector2(pd.pos[0], pd.pos[2]).distance_to(Vector2(saved_boat.xz[0], saved_boat.xz[1])) > 0.02:
			return {"valid": false, "reason": "BOAT_RIDER_POSITION_MISMATCH"}
	return {"valid": true, "schemaVersion": sv}

func _read_and_validate_save_file(path: String, allow_v1_legacy: bool = false, importing_g33a := false, importing_g34b := false) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "reason": "FILE_NOT_FOUND"}
	var raw = FileAccess.get_file_as_string(path)
	if raw.strip_edges() == "":
		return {"ok": false, "reason": "EMPTY_FILE"}
	var parsed = JSON.parse_string(raw)
	if parsed == null:
		return {"ok": false, "reason": "CORRUPTED_JSON_PARSE_FAILED"}
	var val = validate_save_payload(parsed, allow_v1_legacy, importing_g33a, importing_g34b)
	if not bool(val.get("valid", false)):
		return {"ok": false, "reason": str(val.get("reason", "SCHEMA_INVALID"))}
	return {"ok": true, "data": parsed, "raw": raw}

func _atomic_write_verified_json(dst_path: String, json_str: String, simulate_write_fail: bool = false, simulate_rename_fail: bool = false) -> Dictionary:
	if simulate_write_fail:
		return {"ok": false, "reason": "WRITE_OPEN_FAILED_SIMULATED"}
	var tmp_path = dst_path + ".tmp"
	var f = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "reason": "WRITE_OPEN_FAILED:" + str(FileAccess.get_open_error())}
	f.store_string(json_str)
	f.flush()
	f.close()
	# Re-read and verify temp file BEFORE touching destination!
	var ver = _read_and_validate_save_file(tmp_path)
	if not bool(ver.get("ok", false)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return {"ok": false, "reason": "TEMP_VERIFY_FAILED:" + str(ver.get("reason", ""))}
	var abs_tmp = ProjectSettings.globalize_path(tmp_path)
	var abs_dst = ProjectSettings.globalize_path(dst_path)
	if simulate_rename_fail:
		DirAccess.remove_absolute(abs_tmp)
		return {"ok": false, "reason": "ATOMIC_RENAME_FAILED_SIMULATED"}
	var ren_err = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if ren_err != OK:
		if OS.has_feature("web") and not g34c_enabled:
			# Web IDBFS fallback: ONLY return ok if direct write AND post-write re-read validation BOTH succeed!
			var fw = FileAccess.open(dst_path, FileAccess.WRITE)
			if fw == null:
				return {"ok": false, "reason": "WEB_DIRECT_WRITE_FAILED"}
			fw.store_string(json_str)
			fw.flush()
			fw.close()
			var ver_w = _read_and_validate_save_file(dst_path)
			if not bool(ver_w.get("ok", false)):
				return {"ok": false, "reason": "WEB_VERIFY_FAILED"}
			return {"ok": true}
		DirAccess.remove_absolute(abs_tmp)
		return {"ok": false, "reason": "ATOMIC_RENAME_FAILED:" + str(ren_err)}
	# Final verification of committed file
	var post_ver = _read_and_validate_save_file(dst_path)
	if not bool(post_ver.get("ok", false)):
		return {"ok": false, "reason": "POST_COMMIT_VERIFY_FAILED:" + str(post_ver.get("reason", ""))}
	return {"ok": true}

func _restore_journal_capture() -> void:
	if is_instance_valid(life_ui) and not life_ui.any_panel_open() and get_window().has_focus():
		player.set_mouse_capture(true)


func _incompatible_message(reason: String, backup: bool = false) -> String:
	if reason in ["INCOMPATIBLE_G34C", "INVALID_G34C_STATE"]:
		return "潜海手记存档版本或标记不兼容，主备档已保留"
	if reason == "INCOMPATIBLE_TOWN_STORY":
		return "此备份需要开启小镇故事候选" if backup else "此存档需要开启小镇故事候选，原档保留"
	if reason in ["INVALID_TOWN_STORY_STATE", "INVALID_G33B_STATE"]:
		return "小镇故事的存档状态无法识别，原档保留"
	if reason == "INCOMPATIBLE_RESIDENT_SCHEDULE":
		return "此备份需要开启居民日程候选" if backup else "此存档需要开启居民日程候选，原档保留"
	return "此备份需要开启小屋家装候选" if backup else "此存档需要开启小屋家装候选，原档保留"

func save_session_state(custom_path: String = "", opts: Dictionary = {}) -> Dictionary:
	_capture_current_world_state()
	var sess_path = custom_path if custom_path != "" else session_path
	var bak_path = sess_path + ".bak"
	if not _g34c_path_allowed(sess_path):
		return {"saved": false, "reason": "INCOMPATIBLE_G34C", "message": _incompatible_message("INCOMPATIBLE_G34C")}
	if g34c_enabled and _g34c_has_recovery(sess_path):
		return {"saved": false, "reason": "G34C_RECOVERY_PENDING",
			"message": "保存已暂停，恢复文件已保留。请按 F9 检查恢复状态。"}
	if not g34c_enabled and _g34c_has_recovery(sess_path, true):
		return {"saved": false, "reason": "INCOMPATIBLE_G34C", "message": _incompatible_message("INCOMPATIBLE_G34C")}
	if g34c_enabled and not _g34c_slot_exists(sess_path) and _slot_pair_exists(g34c_import_path) and not _g34c_imported:
		return {"saved": false, "reason": "G34C_IMPORT_REQUIRED", "message": "请先用 F9 载入已有进度"}
	var prev_check := _read_and_validate_save_file(sess_path)
	var primary_reason := str(prev_check.get("reason", ""))
	var backup_reason := str(_read_and_validate_save_file(bak_path).get("reason", "")) if FileAccess.file_exists(bak_path) else ""
	# A valid older primary can coexist with a newer candidate backup. Preserve both.
	var guarded_backup: bool = backup_reason in INCOMPATIBLE_TOWN_STORY_REASONS or backup_reason in ["INCOMPATIBLE_G34C", "INVALID_G34C_STATE"] \
		or ((g34c_enabled or not prev_check.get("ok", false)) and backup_reason in INCOMPATIBLE_REASONS)
	if primary_reason in INCOMPATIBLE_REASONS or guarded_backup:
		var blocked: String = primary_reason if primary_reason in INCOMPATIBLE_REASONS else backup_reason
		return {"saved": false, "path": sess_path, "reason": blocked, "message": _incompatible_message(blocked)}
	if g33b_enabled and not prev_check.get("ok", false) and (FileAccess.file_exists(sess_path) or (g34c_enabled and FileAccess.file_exists(bak_path))) \
			and not _read_and_validate_save_file(bak_path).get("ok", false):
		return {"saved": false, "path": sess_path, "reason": primary_reason, "message": "当前存档校验失败，原档保留"}
	var cat_payload = cat_companion.serialize() if (cat_companion != null and is_instance_valid(cat_companion)) else (world_states.get("cottage", {}).get("cat", {}))
	var payload = {
		"schemaVersion": "2.1.0",
		"savedAtUnix": int(Time.get_unix_time_from_system()),
		"world": current_world,
		"weather": lighting.current_weather,
		"qualityTier": lighting.quality_tier,
		"fixturesEnabled": lighting.fixtures_enabled,
		"hearthEnabled": worlds.hearth_enabled if worlds.is_cottage_active else bool(world_states.get("cottage", {}).get("hearthEnabled", false)),
		"seaWindowOpen": worlds.sea_window_open if worlds.is_cottage_active else bool(world_states.get("cottage", {}).get("seaWindowOpen", false)),
		"doors": worlds.get_doors_state_dict() if worlds.is_cottage_active else world_states.get("cottage", {}).get("doors", {}),
		"player": player.get_pose_dict(),
		"audio": audio_env.get_state_dict(),
		"cat": cat_payload,
		"inventory": inventory.serialize(),
		"residentLife": residents.serialize(),
		"placedByWorld": placed_items_by_world.duplicate(true),
		"worldStates": world_states.duplicate(true),
		"luminaireCount": luminaires.entries.size(),
	}
	if home_life != null:
		payload["homeLife"] = "g31"
		# G31 guard, independent of the resident schedule candidate: a mobile chair only
		# saves behind a real safe standing spot, otherwise the save is refused.
		if player.is_seated and player.active_seat.get("mobile", false):
			var exit: Vector3 = home_life.mobile_chair_exit()
			if not exit.is_finite():
				return {"saved": false, "reason": "UNSAFE_HOME_CHAIR_EXIT", "message": "座椅旁暂无安全落脚点，原档保留"}
			payload.player.pos = [exit.x, exit.y, exit.z]
			payload.player.isSeated = false
			payload.player.seatId = ""
	# The G32 marker is set on its own; it never gates the home-life guard above.
	if resident_schedule_enabled:
		payload["residentSchedule"] = "g32"
	if town_story_enabled:
		payload["townStory"] = "g33b" if g33b_enabled else "g33"
	if worlds.g23_r01_enabled and player.is_seated and player.active_seat.has("building"):
		payload.player.pos = player.active_seat.standPos
		payload.player.isSeated = false
	if player.boat_riding:
		payload["player"]["aboard"] = WorldLoaderScript.CoastalBoatScript.ID
	if player.bike_riding:
		var bike_for_save = _coastal_bicycle()
		if bike_for_save != null:
			var safe_res: Dictionary = bike_for_save.find_safe_dismount_pos(player)
			if not bool(safe_res.get("ok", false)):
				return {
					"saved": false,
					"path": sess_path,
					"backupUpdated": false,
					"reason": "BIKE_UNSAFE_DISMOUNT_SPOT",
					"message": "当前骑行周边无安全站立空间，请稍微移动或停车后再保存（原存档未改动）",
				}
			var sp_v: Vector3 = safe_res["pos"]
			payload["player"]["pos"] = [snapped(sp_v.x, 0.001), snapped(sp_v.y, 0.001), snapped(sp_v.z, 0.001)]
			payload["player"]["isSeated"] = false
	if worlds.g23_town_enabled:
		payload["townLayout"] = WorldLoaderScript.TownScript.R01_SAVE_LAYOUT if worlds.g23_r01_enabled else "g23-v3"
		if current_world != "town" and (r01_placed_items_pending or residents.r01_legacy_poses_pending):
			payload["legacyR01TownState"] = true
	if g34c_enabled:
		payload["diveJournal"] = DiveJournalC.MARKER
		payload["diveObservationsV1"] = marine_journal.observed.duplicate()
	var pv = validate_save_payload(payload)
	if not bool(pv.get("valid", false)):
		return {"saved": false, "path": sess_path, "reason": "PAYLOAD_INVALID:" + str(pv.get("reason", "")), "message": "存档数据校验失败，未写入磁盘"}

	# Preserve last verified good primary into .bak BEFORE replacing primary!
	var backup_updated = false
	if not g34c_enabled and bool(prev_check.get("ok", false)):
		var bak_res = _atomic_write_verified_json(bak_path, str(prev_check["raw"]))
		backup_updated = bool(bak_res.get("ok", false))

	var json_str = JSON.stringify(payload, "  ") + "\n"
	var sim_w = bool(opts.get("simulateWriteFail", false))
	var sim_r = bool(opts.get("simulateRenameFail", false))
	var wr := _write_g34c_pair(sess_path, prev_check, json_str, sim_w, sim_r) if g34c_enabled \
		else _atomic_write_verified_json(sess_path, json_str, sim_w, sim_r)
	if g34c_enabled:
		backup_updated = wr.get("backupUpdated", false)
	if not bool(wr.get("ok", false)):
		var reason = str(wr.get("reason", "UNKNOWN_WRITE_ERROR"))
		return {
			"saved": false,
			"path": sess_path,
			"backupUpdated": backup_updated,
			"reason": reason,
			"message": wr.get("message", "保存失败（原存档未被破坏）: " + reason),
		}
	return {
		"saved": true,
		"path": sess_path,
		"backupPath": bak_path,
		"backupUpdated": backup_updated,
		"luminaireCount": luminaires.entries.size(),
		"payload": payload,
		"message": wr.get("message", "已安全保存进度（含备份校验、背包、布置与猫咪状态）"),
	}

func _slot_pair_exists(path: String) -> bool:
	return not path.is_empty() and (FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak"))


func _g34c_path_allowed(path: String) -> bool:
	if g34c_enabled:
		return path == session_path
	var canonical := DiveJournalC.SLOT.get_file()
	for part in path.split("/"):
		if part == canonical or part.begins_with(canonical + ".") \
				or part.ends_with(G34C_TRANSACTION) or part.ends_with(G34C_PREVIOUS) or part.ends_with(G34C_PREVIOUS + ".tmp"):
			return false
	return true


# FileAccess.file_exists alone misses directories that can obstruct an atomic rename.
func _g34c_stamp(path: String) -> String:
	var absolute := ProjectSettings.globalize_path(path)
	var parent := DirAccess.open(absolute.get_base_dir())
	if parent != null and parent.is_link(absolute.get_file()):
		return "link"
	if FileAccess.file_exists(path):
		var digest := FileAccess.get_sha256(path)
		return digest if not digest.is_empty() else "unreadable"
	return "directory" if DirAccess.dir_exists_absolute(absolute) else "missing"


func _g34c_has_recovery(path: String, c_off := false) -> bool:
	for suffix in [G34C_PREVIOUS, G34C_TRANSACTION, G34C_PREVIOUS + ".tmp"]:
		if _g34c_stamp(path + suffix) != "missing":
			return true
	for suffix in G34C_TEMPS:
		if c_off:
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + suffix)) if FileAccess.file_exists(path + suffix) else null
			if data is Dictionary and DiveJournalC.owns_payload(data):
				return true
		elif _g34c_stamp(path + suffix) != "missing":
			return true
	return false


func _g34c_slot_exists(path: String) -> bool:
	return _g34c_stamp(path) != "missing" or _g34c_stamp(path + ".bak") != "missing" or _g34c_has_recovery(path)


func _g34c_write_failure(reason: String, preserved: bool, recoverable := false) -> Dictionary:
	var message := "保存失败，无法确认恢复。文件已保留，请关闭游戏后检查存档。"
	if preserved:
		message = "保存失败，已核验原主备档保持原样。"
	elif recoverable:
		message = "保存失败，已保留上次主档的恢复副本。按 F9 检查，只读恢复期间暂停保存。"
	return {"ok": false, "reason": reason, "message": message}


func _g34c_finish_transaction(path: String, previous_hash: String) -> bool:
	for suffix in G34C_TEMPS:
		if _g34c_stamp(path + suffix) != "missing":
			return false
	var pending := path + G34C_PREVIOUS
	var digest := _g34c_stamp(pending)
	if digest != "missing" and (digest != previous_hash or DirAccess.remove_absolute(ProjectSettings.globalize_path(pending)) != OK):
		return false
	var transaction := ProjectSettings.globalize_path(path + G34C_TRANSACTION)
	for child in ["backup", "intent"]:
		var file := transaction.path_join(child)
		if FileAccess.file_exists(file) and DirAccess.remove_absolute(file) != OK:
			return false
	return DirAccess.remove_absolute(transaction) == OK


func _write_g34c_pair(path: String, previous: Dictionary, text: String, fail_write: bool, fail_rename: bool) -> Dictionary:
	var pending := path + G34C_PREVIOUS
	var transaction := ProjectSettings.globalize_path(path + G34C_TRANSACTION)
	var backup := path + ".bak"
	var has_previous: bool = previous.get("ok", false)
	var old_hash := str(previous.raw).sha256_text() if has_previous else ""
	var new_hash := text.sha256_text()
	# Exclusive directory creation also prevents two running instances from writing this C slot.
	if _g34c_has_recovery(path) or DirAccess.make_dir_absolute(transaction) != OK:
		return _g34c_write_failure("G34C_RECOVERY_PENDING", false)
	var original_primary := _g34c_stamp(path)
	var original_backup := _g34c_stamp(backup)
	if original_primary in ["link", "directory", "unreadable"] or original_backup in ["link", "unreadable"] \
			or (has_previous and original_primary != old_hash):
		return _g34c_write_failure("G34C_SLOT_CONFLICT", false)
	# Retain the previous backup independently until the new primary and rotation are both verified.
	if original_backup not in ["missing", "directory"]:
		var archived := transaction.path_join("backup")
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(backup), archived) != OK or _g34c_stamp(archived) != original_backup:
			return _g34c_write_failure("G34C_BACKUP_STAGE_FAILED", false)
	var intent := {"previous": old_hash, "backup": original_backup, "candidate": new_hash}
	var record := transaction.path_join("intent")
	var file := FileAccess.open(record, FileAccess.WRITE)
	if file == null:
		return _g34c_write_failure("G34C_INTENT_WRITE_FAILED", false)
	var record_text := JSON.stringify(intent)
	file.store_string(record_text)
	file.flush()
	file.close()
	if FileAccess.get_sha256(record) != record_text.sha256_text():
		return _g34c_write_failure("G34C_INTENT_VERIFY_FAILED", false)

	var result := {"ok": true}
	if has_previous:
		result = _atomic_write_verified_json(pending, previous.raw)
		if result.ok and _g34c_stamp(pending) != old_hash:
			result = {"ok": false, "reason": "G34C_PREVIOUS_VERIFY_FAILED"}
	if result.ok:
		result = _atomic_write_verified_json(path, text, fail_write, fail_rename)
		if result.ok and _g34c_stamp(path) != new_hash:
			result = {"ok": false, "reason": "POST_COMMIT_VERIFY_FAILED:PRIMARY_BYTES"}
	if result.ok and has_previous:
		var rotation := _atomic_write_verified_json(backup, previous.raw)
		if not rotation.ok or _g34c_stamp(backup) != old_hash:
			result = {"ok": false, "reason": "BACKUP_ROTATION_FAILED", "ioReason": rotation.get("reason", "BACKUP_BYTES")}
	if result.ok:
		var verified_backup := old_hash if has_previous else original_backup
		if _g34c_stamp(path) != new_hash or _g34c_stamp(backup) != verified_backup:
			return _g34c_write_failure("G34C_FINAL_PAIR_VERIFY_FAILED", false, has_previous)
		if _g34c_finish_transaction(path, old_hash):
			return {"ok": true, "backupUpdated": has_previous}
		return {"ok": true, "backupUpdated": has_previous, "cleanupPending": true,
			"message": "进度已写入并校验。仍有事务文件，请退出游戏检查后再保存。"}

	var reason: String = result.reason
	var can_restore := has_previous and _g34c_stamp(pending) == old_hash
	if _g34c_stamp(path) != original_primary and can_restore and _g34c_stamp(backup) == original_backup:
		var restore_text := FileAccess.get_file_as_string(pending)
		if restore_text.sha256_text() != old_hash:
			return _g34c_write_failure("G34C_PREVIOUS_VERIFY_FAILED", false)
		var restored := _atomic_write_verified_json(path, restore_text)
		if not restored.ok or _g34c_stamp(path) != old_hash:
			var failed := _g34c_write_failure("SAVE_ROLLBACK_FAILED", false, true)
			failed.merge({"cause": reason, "rollbackReason": restored.get("reason", "PRIMARY_BYTES")})
			return failed
	var verified_originals := _g34c_stamp(path) == original_primary and _g34c_stamp(backup) == original_backup
	if verified_originals and _g34c_finish_transaction(path, old_hash):
		return _g34c_write_failure(reason, true)
	return _g34c_write_failure(reason, verified_originals, can_restore)


func _load_g34c_recovery(path: String) -> Dictionary:
	# This path never edits a file. A crash, an active writer, and external edits can all leave artifacts.
	var blocked := {"loaded": false, "reason": "G34C_RECOVERY_UNCONFIRMED",
		"message": "无法确认存档恢复版本。已保留所有文件，暂停保存。请退出游戏后检查恢复文件。"}
	var transaction := path + G34C_TRANSACTION
	if not FileAccess.file_exists(transaction.path_join("intent")):
		return blocked
	var intent: Variant = JSON.parse_string(FileAccess.get_file_as_string(transaction.path_join("intent")))
	var pending_path := path + G34C_PREVIOUS
	var pending := _read_and_validate_save_file(pending_path)
	if not intent is Dictionary or not pending.ok or str(pending.raw).sha256_text() != intent.get("previous") \
			or _g34c_stamp(pending_path) != intent.get("previous") \
			or not intent.get("candidate") is String or intent.candidate.length() != 64:
		return blocked
	var backup := _g34c_stamp(path + ".bak")
	var prior: Variant = intent.get("backup")
	if not prior is String or prior == "directory" or (prior != "missing" and _g34c_stamp(transaction.path_join("backup")) != prior):
		return blocked
	if backup != prior and backup != intent.previous:
		return blocked
	var primary := _g34c_stamp(path)
	if primary not in ["missing", intent.previous, intent.get("candidate")]:
		var problem := str(_read_and_validate_save_file(path).get("reason", ""))
		if problem not in ["EMPTY_FILE", "CORRUPTED_JSON_PARSE_FAILED", "CORRUPTED_JSON_NOT_DICT"]:
			return blocked
	var loaded := _apply_validated_save_dict(pending.data)
	var message := "已只读载入上次校验的主档。恢复文件仍保留，请退出游戏处理后再保存。"
	if not player.water_recovery_notice.is_empty():
		message += player.water_recovery_notice
		player.water_recovery_notice = ""
	loaded.merge({"loaded": true, "recoveryReadOnly": true, "state": pending.data, "message": message}, true)
	return loaded


func _has_session_save() -> bool:
	return (g34c_enabled and _g34c_slot_exists(session_path)) or _slot_pair_exists(g34c_import_path) or _slot_pair_exists(session_path) \
		or (r01_import_path != "" and (FileAccess.file_exists(r01_import_path) or FileAccess.file_exists(r01_import_path + ".bak"))) \
		or (g33b_import_path != "" and (FileAccess.file_exists(g33b_import_path) or FileAccess.file_exists(g33b_import_path + ".bak")))

func _apply_world_placements(world_name: String) -> void:
	if world_name == "town" and r01_placed_items_pending and worlds.town != null:
		for item in placed_items_by_world[world_name]:
			worlds.town.migrate_legacy_placed_item(item)
		r01_placed_items_pending = false
	luminaires.apply_serialized_items(placed_items_by_world[world_name])

func _apply_validated_save_dict(d: Dictionary) -> Dictionary:
	if marine_journal != null:
		marine_journal.observed = d.get("diveObservationsV1", []).duplicate()
		marine_journal.reset_tracking()
	if home_life != null:
		home_life.clear_edit()
	var target_world = str(d.get("world", current_world))
	var legacy_town_layout: bool = worlds.g23_r01_enabled and (d.get("townLayout") != WorldLoaderScript.TownScript.R01_SAVE_LAYOUT
		or d.get("legacyR01TownState", false))
	if d.has("inventory") and d["inventory"] is Dictionary:
		inventory.deserialize(d["inventory"])
	if d.has("placedByWorld") and d["placedByWorld"] is Dictionary:
		placed_items_by_world = d["placedByWorld"].duplicate(true)
	if legacy_town_layout:
		# Preserve the source file and defer conversion until the target town is mounted.
		r01_placed_items_pending = true
	else:
		r01_placed_items_pending = false
	if d.has("worldStates") and d["worldStates"] is Dictionary:
		world_states = d["worldStates"].duplicate(true)
	else:
		world_states.clear()
		if d.has("cat") and d["cat"] is Dictionary and not d["cat"].is_empty():
			world_states["cottage"] = {
				"cat": d["cat"].duplicate(true),
				"doors": d.get("doors", {}).duplicate(true),
				"hearthEnabled": bool(d.get("hearthEnabled", false)),
				"seaWindowOpen": bool(d.get("seaWindowOpen", false)),
				"fixturesEnabled": bool(d.get("fixturesEnabled", true)),
			}

	if target_world != current_world:
		load_world(target_world, false, "default", false)
	elif placed_items_by_world.has(current_world):
		_apply_world_placements(current_world)
	if foraging != null:
		foraging.refresh_forage_visibility()
	if life_ui != null and life_ui.is_dialogue_open():
		life_ui.close_all_panels()
	last_story_location = ""
	ending_still_seconds = 0.0
	var resident_data: Dictionary = d.get("residentLife", {})
	var restore_current_residents: bool = (d.get("residentSchedule") == "g32" and d.get("townLayout") == WorldLoaderScript.TownScript.R01_SAVE_LAYOUT
		and not legacy_town_layout and int(resident_data.get("version", 0)) == 3 and target_world == "town")
	if not restore_current_residents:
		residents.restore(resident_data, legacy_town_layout)
	if d.has("qualityTier"):
		lighting.set_quality_tier(str(d["qualityTier"]))
		if life_ui != null: life_ui.set_quality_display(lighting.quality_tier)
	if d.has("weather"):
		lighting.set_weather(str(d["weather"]))
	if d.has("fixturesEnabled"):
		lighting.set_fixtures_enabled(bool(d["fixturesEnabled"]))
	if d.has("hearthEnabled") and worlds.is_cottage_active:
		worlds.set_hearth_enabled(bool(d["hearthEnabled"]))
	if d.has("seaWindowOpen") and worlds.is_cottage_active:
		worlds.sea_window_open = bool(d["seaWindowOpen"])
	if d.has("doors") and d["doors"] is Dictionary and worlds.is_cottage_active:
		worlds.apply_doors_state_dict(d["doors"])
	if restore_current_residents:
		residents.restore(resident_data, false, true)
	if d.has("audio") and d["audio"] is Dictionary:
		audio_env.apply_state_dict(d["audio"])
		if is_instance_valid(dive_gear):
			dive_gear.reflect(audio_env.scuba_gear_mode, worlds.dive_experience != null and worlds.dive_experience.mask_rim_enabled)
	player.clear_boat_mode()
	player.clear_bike_mode()
	_restore_coastal_boat()
	_restore_coastal_bicycle()
	if d.has("player") and d["player"] is Dictionary:
		var safe_fb = Vector3(-5.03, 2.68, -0.92) if current_world in ["cottage", "town"] else Vector3(0.0, 0.0, 4.0)
		var kept_pose: Dictionary = d["player"]
		if worlds.town != null:
			var original: Vector3 = WorldLoaderScript.TownScript.vector(kept_pose.get("pos", [safe_fb.x, safe_fb.y, safe_fb.z]))
			if legacy_town_layout and not kept_pose.has("aboard"):
				var moved: Dictionary = worlds.town.migrate_legacy_town_position(original, float(kept_pose.get("yaw", 0.0)))
				if not moved.is_empty():
					kept_pose = kept_pose.duplicate()
					kept_pose["pos"] = moved.at
					kept_pose["yaw"] = moved.yaw
					original = WorldLoaderScript.TownScript.vector(moved.at)
			var supported: Vector3 = worlds.town.restore_ground_pose(original)
			if not original.is_equal_approx(supported):
				kept_pose = kept_pose.duplicate()
				kept_pose["pos"] = [supported.x, supported.y, supported.z]
		player.apply_pose_dict(kept_pose, safe_fb)
		var boat = _coastal_boat()
		if boat != null and kept_pose.get("aboard") == boat.ID:
			boat.board(player, false)
	var cat_restored = false
	var cat_data: Dictionary = {}
	if current_world == "cottage" and world_states.has("cottage") and world_states["cottage"].has("cat"):
		cat_data = world_states["cottage"]["cat"]
	elif d.has("cat") and d["cat"] is Dictionary:
		cat_data = d["cat"]
	if not cat_data.is_empty() and cat_companion != null and is_instance_valid(cat_companion):
		cat_restored = cat_companion.deserialize(cat_data)
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	if life_ui != null:
		_refresh_boat_cargo()
		life_ui.refresh_inventory_ui()
	return {"catRestored": cat_restored, "luminaireCount": luminaires.entries.size()}

func load_session_state(custom_path: String = "") -> Dictionary:
	var sess_path = custom_path if custom_path != "" else session_path
	var bak_path = sess_path + ".bak"
	var migrated_v1 = false
	if not _g34c_path_allowed(sess_path):
		return {"loaded": false, "reason": "INCOMPATIBLE_G34C", "message": _incompatible_message("INCOMPATIBLE_G34C")}
	if not g34c_enabled and _g34c_has_recovery(sess_path, true):
		return {"loaded": false, "reason": "INCOMPATIBLE_G34C", "message": _incompatible_message("INCOMPATIBLE_G34C")}
	if g34c_enabled:
		if _g34c_has_recovery(sess_path):
			return _load_g34c_recovery(sess_path)
		if not _g34c_slot_exists(sess_path) and _slot_pair_exists(g34c_import_path):
			for from in [g34c_import_path, g34c_import_path + ".bak"]:
				var candidate := _read_and_validate_save_file(from, false, false, true)
				if candidate.get("ok", false):
					_g34c_imported = true
					var imported := _apply_validated_save_dict(candidate.data)
					imported.merge({"loaded": true, "importedG34B": true, "state": candidate.data,
						"message": "已载入原进度。下次保存将写入独立潜海手记存档。"}, true)
					return imported
			return {"loaded": false, "reason": "INVALID_G34B_IMPORT", "message": "原存档未通过校验，已保留"}
		if FileAccess.file_exists(bak_path):
			var paired_backup := _read_and_validate_save_file(bak_path)
			var why: String = paired_backup.get("reason", "")
			if why in INCOMPATIBLE_REASONS:
				return {"loaded": false, "reason": why, "message": _incompatible_message(why, true)}
	if custom_path == "" and not g34c_enabled and g33b_import_path != "" and not FileAccess.file_exists(sess_path) and not FileAccess.file_exists(bak_path):
		for path in [g33b_import_path, g33b_import_path + ".bak"]:
			var candidate := _read_and_validate_save_file(path, false, true)
			if candidate.get("ok", false):
				var imported := _apply_validated_save_dict(candidate.data)
				imported.merge({"loaded": true, "importedG33A": true, "state": candidate.data,
					"message": "已载入小镇故事进度。下次保存将写入盐风街独立存档。"}, true)
				return imported
			var reason: String = candidate.get("reason", "")
			if reason in INCOMPATIBLE_TOWN_STORY_REASONS:
				return {"loaded": false, "reason": reason, "message": _incompatible_message(reason)}
	if custom_path == "" and r01_import_path != "" and not FileAccess.file_exists(sess_path) and not FileAccess.file_exists(bak_path):
		for from in [r01_import_path, r01_import_path + ".bak"]:
			var checked := _read_and_validate_save_file(from)
			if checked.get("ok", false):
				var imported := _apply_validated_save_dict(checked.data)
				var message := "已载入旧盐风街进度。下次保存将写入 R01 独立存档。"
				if town_story_enabled:
					message = "已载入旧进度。下次保存将写入小镇故事独立存档。"
				imported.merge({"loaded":true, "migratedTownLayout":true, "state":checked.data, "message":message}, true)
				return imported

	# Case 1: Primary missing -> check legacy G04 v1 migration (preserving original + .v1.bak) or .bak recovery
	if not FileAccess.file_exists(sess_path):
		var v1_path = "user://te_g04_session_" + current_world + ".json"
		if custom_path == "" and sess_path == SAVE_V2_PATH and FileAccess.file_exists(v1_path):
			var v1_check = _read_and_validate_save_file(v1_path, true)
			if bool(v1_check.get("ok", false)):
				var bak1 = FileAccess.open(v1_path + ".v1.bak", FileAccess.WRITE)
				if bak1 != null:
					bak1.store_string(str(v1_check["raw"])); bak1.flush(); bak1.close()
				var ap1 = _apply_validated_save_dict(v1_check["data"])
				migrated_v1 = true
				# Persist migrated v2.1 save cleanly on disk
				var mig_save = save_session_state(sess_path)
				return {
					"loaded": true,
					"migratedV1": true,
					"migratedSaved": bool(mig_save.get("saved", false)),
					"recoveredFromBackup": false,
					"luminaireCount": ap1["luminaireCount"],
					"catRestored": ap1["catRestored"],
					"state": v1_check["data"],
					"message": "已自动迁移旧版存档并生成新版校验存档",
				}
		var bak_only = _read_and_validate_save_file(bak_path)
		if str(bak_only.get("reason", "")) in INCOMPATIBLE_REASONS:
			var why: String = str(bak_only.get("reason", ""))
			return {"loaded": false, "reason": why, "message": _incompatible_message(why, true)}
		if bool(bak_only.get("ok", false)):
			var apb = _apply_validated_save_dict(bak_only["data"])
			return {
				"loaded": true,
				"recoveredFromBackup": true,
				"primaryError": "PRIMARY_MISSING",
				"luminaireCount": apb["luminaireCount"],
				"catRestored": apb["catRestored"],
				"state": bak_only["data"],
				"message": "主存档缺失，已从上次校验备份恢复进度",
			}
		return {"loaded": false, "recoveredFromBackup": false, "unrecoverable": false, "reason": "NO_SAVE_FILE", "message": "暂无已保存的进度"}

	# Case 2: Primary exists -> validate strictly before touching ANY live game state!
	var prim = _read_and_validate_save_file(sess_path)
	if bool(prim.get("ok", false)):
		var ap = _apply_validated_save_dict(prim["data"])
		return {
			"loaded": true,
			"migratedV1": migrated_v1,
			"recoveredFromBackup": false,
			"luminaireCount": ap["luminaireCount"],
			"catRestored": ap["catRestored"],
			"state": prim["data"],
			"message": "已恢复存档进度",
		}

	# Case 3: Primary corrupted / truncated / invalid schema -> try verified .bak recovery!
	var prim_err = str(prim.get("reason", "CORRUPTED_PRIMARY"))
	# Incompatible is not damaged: the file is kept, nothing is archived as .corrupt.
	if prim_err in INCOMPATIBLE_REASONS:
		return {"loaded": false, "reason": prim_err, "message": _incompatible_message(prim_err)}
	var bak_check = _read_and_validate_save_file(bak_path)
	if str(bak_check.get("reason", "")) in INCOMPATIBLE_REASONS:
		var why: String = str(bak_check.get("reason", ""))
		return {"loaded": false, "reason": why, "primaryError": prim_err, "message": _incompatible_message(why, true)}
	if bool(bak_check.get("ok", false)):
		# Archive broken primary for forensics, restore real historical progress from verified backup!
		var corrupt_raw = FileAccess.get_file_as_string(sess_path)
		var cf = FileAccess.open(sess_path + ".corrupt", FileAccess.WRITE)
		if cf != null:
			cf.store_string(corrupt_raw); cf.flush(); cf.close()
		var ap_rec = _apply_validated_save_dict(bak_check["data"])
		return {
			"loaded": true,
			"recoveredFromBackup": true,
			"primaryError": prim_err,
			"luminaireCount": ap_rec["luminaireCount"],
			"catRestored": ap_rec["catRestored"],
			"state": bak_check["data"],
			"message": "主存档受损（%s），已从上次校验备份恢复实际进度！" % prim_err,
		}

	# Case 4: Primary corrupted AND no valid backup -> DO NOT overwrite file, DO NOT pollute live state!
	return {
		"loaded": false,
		"recoveredFromBackup": false,
		"unrecoverable": true,
		"reason": prim_err,
		"backupError": str(bak_check.get("reason", "NO_BACKUP")),
		"message": "存档已损坏且无可用备份（%s），未覆盖原文件" % prim_err,
	}

func _action_pet_cat() -> void:
	if cat_companion == null or not is_instance_valid(cat_companion):
		_set_status("当前场景没有陪伴猫咪")
		return
	var ray = player.get_aim_ray()
	var res = cat_companion.try_pet(ray["origin"], ray["dir"])
	if res.get("accepted", false):
		residents.story.record("cat", "companion")
	_set_status(str(res.get("message", "")))

func _action_take_screenshot() -> void:
	var was_hidden = hud_hidden
	if hud_layer != null:
		hud_layer.visible = false
	await get_tree().process_frame
	var dir_path = ProjectSettings.globalize_path("user://screenshots")
	DirAccess.make_dir_recursive_absolute(dir_path)
	var fname = "tidehaven_g04_%s_%s_%d.png" % [current_world, lighting.current_weather, Time.get_ticks_msec()]
	var full = dir_path.path_join(fname)
	var img = get_viewport().get_texture().get_image()
	img.save_png(full)
	if hud_layer != null:
		hud_layer.visible = not was_hidden
	_set_status("截图已保存: " + full)

func _unhandled_input(event: InputEvent) -> void:
	if bench_runner != null and player.benchmark_override:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J:
			if g34c_enabled and life_ui != null and life_ui.any_panel_open() and not is_instance_valid(life_ui.journal_panel):
				return
			_toggle_journal()
			return
		if event.keycode == KEY_I or event.keycode == KEY_TAB:
			if g34c_enabled and life_ui != null and is_instance_valid(life_ui.journal_panel):
				return
			if life_ui != null and not life_ui.is_dialogue_open():
				_refresh_boat_cargo()
				life_ui.toggle_inventory()
			return
		if event.keycode == KEY_ESCAPE:
			if life_ui != null and life_ui.any_panel_open():
				life_ui.close_all_panels()
				return
			if active_place_item_id != "" or (home_life != null and home_life.moving_id != ""):
				if home_life != null:
					home_life.clear_edit()
				else:
					active_place_item_id = ""
				_set_status("已取消摆放模式")
				if life_ui != null: life_ui.show_toast("已取消摆放模式")
				return
			if life_ui != null:
				life_ui.toggle_menu()
				return
		# Block all world keys while Inventory, Shop, or Menu UI is open!
		if life_ui != null and life_ui.any_panel_open():
			return
		match event.keycode:
			KEY_R:
				var order = ["day", "overcast", "night"]
				lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
				var w_zh = {"day": "晴朗海面", "overcast": "阴雨微风", "night": "海边雨夜"}.get(lighting.current_weather, lighting.current_weather)
				if life_ui != null: life_ui.show_toast("天气切换：" + w_zh)
				_set_status("切换天气 -> " + lighting.current_weather)
			KEY_H:
				if worlds.is_cottage_active:
					var hon = worlds.toggle_hearth()
					var msg = "壁炉炉火已点燃" if hon else "壁炉炉火已熄灭"
					_set_status(msg)
					if life_ui != null: life_ui.show_toast(msg)
			KEY_C:
				if player.boat_riding:
					return
				if player.bike_riding:
					if life_ui != null: life_ui.show_toast("请先停车下车后再落座")
					return
				if home_life != null:
					home_life.clear_edit()
					if player.water_mode != player.WaterMode.LAND:
						return
				if player.is_seated:
					var exit := Vector3.INF
					if home_life != null and player.active_seat.get("mobile", false):
						exit = home_life.mobile_chair_exit()
						if not exit.is_finite():
							_home_feedback("起身的位置被挡住了，请稍等")
							return
					player.stand_up(exit)
					_set_status("已起身")
				else:
					var seat: Dictionary = home_life.aimed_seat(player.get_aim_ray()) if home_life != null else {}
					if seat.is_empty() and home_life != null:
						var aimed: Dictionary = home_life.target(player.get_aim_ray())
						if home_life.seats.has(aimed.get("id", "")):
							_home_feedback("请靠近木椅，给起身留出一点空间")
							return
					if seat.is_empty():
						seat = worlds.find_nearest_seat(player.global_position)
					if seat.is_empty():
						if life_ui != null: life_ui.show_toast("附近无座位（可靠近观海窗榻、沙发或门廊木椅按 C）")
					else:
						player.sit_at(seat)
						if life_ui != null: life_ui.show_toast("已坐下：" + str(seat["label"]) + "（再按 C 起身）")
			KEY_B:
				if player.bike_riding:
					var bell_bike = _coastal_bicycle()
					if bell_bike != null:
						bell_bike.ring_bell()
				else:
					_action_pet_cat()
			KEY_Z:
				var ray = player.get_aim_ray()
				var itarget = luminaires.find_item_at_ray(get_world_3d().direct_space_state, ray["origin"], ray["dir"])
				var target_uid = str(itarget.get("id", selected_lum_id if home_life == null else ""))
				if home_life != null and (home_life.moving_id != "" or active_place_item_id != ""):
					return
				var rres = reclaim_placed_item(target_uid)
				_set_status(str(rres.get("message", "")))
				if life_ui != null: life_ui.show_toast(str(rres.get("message", "")))
			KEY_E:
				_action_contextual_interact()
			KEY_M:
				var m_on = audio_env.toggle_mute()
				if life_ui != null: life_ui.show_toast("音频已静音" if m_on else "音频已恢复")
			KEY_N:
				var scuba_on = _toggle_dive_mode()
				if life_ui != null:
					if worlds.g27_dive_experience_enabled:
						life_ui.show_toast("水肺潜水模式：呼吸与气泡已开启（按 N 切回自由潜 · 按 Y 开关面镜边）" if scuba_on else "自由潜模式：安静自然潜游（按 N 开启水肺体验）")
					else:
						life_ui.show_toast("水肺呼吸音效：开启（可选装备体验）" if scuba_on else "水肺呼吸音效：关闭（自由潜模式）")
			KEY_Y:
				if worlds.dive_experience != null and is_instance_valid(worlds.dive_experience):
					var mask_on: bool = worlds.dive_experience.toggle_mask_rim()
					if is_instance_valid(dive_gear):
						dive_gear.reflect(audio_env.scuba_gear_mode, mask_on)
					if life_ui != null:
						life_ui.show_toast("潜水镜边框：开启（低遮挡）" if mask_on else "潜水镜边框：关闭")
			KEY_MINUS:
				audio_env.set_master_volume(audio_env.master_volume - 0.1)
				if life_ui != null: life_ui.show_toast("主音量：%d%%" % int(round(audio_env.master_volume * 100.0)))
			KEY_EQUAL:
				audio_env.set_master_volume(audio_env.master_volume + 0.1)
				if life_ui != null: life_ui.show_toast("主音量：%d%%" % int(round(audio_env.master_volume * 100.0)))
			KEY_L:
				lighting.set_fixtures_enabled(not lighting.fixtures_enabled)
				if life_ui != null: life_ui.show_toast("室内固定照明：" + ("开启" if lighting.fixtures_enabled else "关闭"))
			KEY_V:
				if not dev_tools_enabled: return
				var nxt = "voxelgi" if lighting.gi_mode == "sdfgi" else "sdfgi"
				if nxt == "voxelgi":
					var bms = worlds.bake_all_voxel_gi()
					_set_status("切换 VoxelGI (局部体素烘焙 %.0f ms)" % bms)
				else:
					_set_status("切换 GI -> SDFGI")
				lighting.set_gi_mode(nxt)
			KEY_U:
				var tiers = ["high", "medium", "low"]
				var nt = tiers[(tiers.find(lighting.quality_tier) + 1) % tiers.size()]
				lighting.set_quality_tier(nt)
				if life_ui != null: life_ui.set_quality_display(lighting.quality_tier)
				if life_ui != null: life_ui.show_toast("画质档位：" + nt)
			KEY_O:
				if not dev_tools_enabled: return
				lighting.set_lock_exposure(not lighting.lock_exposure)
				_set_status("曝光模式: " + ("锁定 0 EV" if lighting.lock_exposure else "产品自动曝光"))
			KEY_F:
				var on = player.toggle_held_flashlight()
				if life_ui != null: life_ui.show_toast("手持手电：" + ("开启" if on else "关闭"))
			KEY_K:
				if not dev_tools_enabled: return
				worlds.wind_enabled = not worlds.wind_enabled
				_set_status("植物风动: " + ("开" if worlds.wind_enabled else "冻结"))
			KEY_F1:
				hud_hidden = not hud_hidden
				if hud_layer != null: hud_layer.visible = not hud_hidden
				if life_ui != null: life_ui.visible = not hud_hidden
			KEY_F12:
				_action_take_screenshot()
			KEY_1, KEY_2, KEY_3, KEY_4:
				if not dev_tools_enabled:
					return
				selected_type_idx = event.keycode - KEY_1
				if hud_type_opt: hud_type_opt.selected = selected_type_idx
				_set_status("[开发态] 已选物品: " + luminaires.get_label(luminaires.get_placeable_types()[selected_type_idx]))
			KEY_P: _action_place_luminaire()
			KEY_G:
				if home_life != null and not dev_tools_enabled:
					_begin_home_edit(false)
				else:
					_action_move_luminaire()
			KEY_Q:
				if active_place_item_id != "" or (home_life != null and home_life.moving_id != ""):
					active_place_yaw_offset = wrapf(active_place_yaw_offset + PI * 0.25, -PI, PI)
					if life_ui != null: life_ui.show_toast("摆放朝向旋转 +45°", 1.2)
				elif home_life != null and not dev_tools_enabled:
					_begin_home_edit(true)
				else:
					_action_rotate_luminaire()
			KEY_T:
				if home_life == null or dev_tools_enabled:
					_action_toggle_luminaire()
			KEY_X:
				if not dev_tools_enabled: return
				_action_remove_luminaire()
			KEY_F5:
				var sr = save_session_state()
				if life_ui != null:
					life_ui.set_has_save(bool(sr.get("saved", false)) or FileAccess.file_exists(session_path))
					life_ui.show_toast(str(sr.get("message", "")))
			KEY_F9:
				var lr = load_session_state()
				if life_ui != null:
					life_ui.show_toast(str(lr.get("message", "")), 4.0)

func _coastal_boat():
	return worlds.town.boat if worlds.town != null else null

func _coastal_bicycle():
	return worlds.town.bicycle if worlds.town != null else null

func _restore_coastal_boat() -> void:
	var boat = _coastal_boat()
	if boat != null:
		boat.restore(world_states.get("town", {}).get("coastalBoat", {}))

func _restore_coastal_bicycle() -> void:
	var bike = _coastal_bicycle()
	if bike != null:
		bike.restore(world_states.get("town", {}).get("coastalBicycle", {}))

func _refresh_boat_cargo() -> void:
	var boat = _coastal_boat()
	if boat != null and player.boat_riding:
		life_ui.set_boat_cargo(boat.cargo, boat.cargo_count(), boat.CARGO_CAPACITY)
	else:
		life_ui.set_boat_cargo({}, 0, 0)

func transfer_boat_resource(item: String, stow: bool, save_options: Dictionary = {}) -> Dictionary:
	var boat = _coastal_boat()
	if boat == null or boat.hull == null or not player.boat_riding:
		return {"ok": false, "reason": "NOT_ABOARD", "message": "请先登船"}
	var bag_before := inventory.snapshot_state()
	var cargo_before: Dictionary = boat.cargo.duplicate()
	var result: Dictionary = boat.transfer_resource(inventory, item, stow)
	if not result.ok:
		return result
	if not save_session_state("", save_options).saved:
		inventory.restore_snapshot(bag_before)
		boat.cargo = cargo_before
		_capture_current_world_state()
		return {"ok": false, "reason": "SAVE_FAILED", "message": "保存失败，背包和货仓均已恢复"}
	return result

func _toggle_dive_mode() -> bool:
	var scuba: bool = audio_env.toggle_scuba_mode()
	if is_instance_valid(dive_gear):
		dive_gear.reflect(scuba, worlds.dive_experience != null and worlds.dive_experience.mask_rim_enabled)
	return scuba


func _action_contextual_interact() -> void:
	var ray = player.get_aim_ray()
	var space = get_world_3d().direct_space_state
	# 1. Confirm placement of active inventory item
	if home_life != null and home_life.moving_id != "":
		_confirm_home_edit(ray)
		return
	if active_place_item_id != "":
		var pres = place_owned_item_at_ray(active_place_item_id, ray["origin"], ray["dir"])
		_set_status(str(pres.get("message", "")))
		if life_ui != null: life_ui.show_toast(str(pres.get("message", "")))
		return
	var boat = _coastal_boat()
	if boat != null:
		if player.boat_riding:
			var message: String = boat.disembark(player)
			if life_ui != null:
				life_ui.show_toast(message)
			return
		if not player.bike_riding and boat.can_board(player):
			boat.board(player)
			return
	var bike = _coastal_bicycle()
	if bike != null:
		if player.bike_riding:
			var dres: Dictionary = bike.dismount(player)
			if life_ui != null:
				life_ui.show_toast(str(dres.get("message", "")))
			return
		if bike.can_mount(player):
			bike.mount(player)
			return
	# 2. Intertidal beach foraging pickup (occlusion + facing cone enforced!)
	var ftarget = foraging.find_forage_target(ray["origin"], ray["dir"], 2.6, space, player.water_mode == player.WaterMode.SUBMERGED) if foraging != null else {}
	if not ftarget.is_empty():
		var fres = foraging.try_collect_forage_node(str(ftarget["id"]))
		if bool(fres.get("ok", false)):
			residents.story.record("forage", str(ftarget["id"]))
			var verb := "捕捞了" if ftarget.has("water_id") else "拾取了"
			var msg = "%s %s（当前总贝壳值: %d）" % [verb, str(fres["name"]), int(fres["totalShellValue"])]
			_set_status(msg)
			if life_ui != null: life_ui.show_toast(msg)
		elif life_ui != null and fres.get("reason") in ["STACK_FULL", "RESOURCE_HISTORY_FULL"]:
			life_ui.show_toast("该物品已达叠加上限" if fres.reason == "STACK_FULL" else "采集历史已满")
		return
	if player.water_mode != player.WaterMode.LAND:
		return
	if is_instance_valid(dive_gear) and dive_gear.target(ray, foraging, space):
		var scuba := _toggle_dive_mode()
		if life_ui != null:
			life_ui.show_toast("已选用水肺" if scuba else "已放回水肺")
		return
	var resident := residents.find_resident(ray["origin"], ray["dir"], space) if not residents.actors.is_empty() else ""
	if resident != "":
		residents.begin_dialogue(resident)
		return
	# 3. Travel signpost or Grocery trade counter (occlusion + distance enforced!)
	var ztarget = foraging.find_zone_target(player.global_position, ray["dir"], space, ray["origin"]) if foraging != null else {}
	if not ztarget.is_empty():
		var kind = str(ztarget["kind"])
		if kind == "travel_grocery":
			travel_to_world("grocery")
		elif kind == "travel_cottage":
			travel_to_world("cottage")
		elif kind == "open_shop" and life_ui != null:
			life_ui.open_shop()
		return
	# 4. Toggle placed luminaire under crosshair
	var itarget = luminaires.find_item_at_ray(space, ray["origin"], ray["dir"])
	if not itarget.is_empty() and bool(itarget.get("isLuminaire", false)):
		selected_lum_id = str(itarget["id"])
		var on = luminaires.toggle_enabled(selected_lum_id)
		_refresh_hud_lists()
		var msg = "%s %s" % [luminaires.get_label(str(itarget["assetId"])), "已开启" if on else "已关闭"]
		_set_status(msg)
		if life_ui != null: life_ui.show_toast(msg, 1.5)
		return
	if home_life != null and not itarget.is_empty() and itarget.ownedByPlayer:
		if _use_placed_home_item(itarget):
			return
	# 5. Close unobstructed cat petting
	if cat_companion != null and is_instance_valid(cat_companion):
		var bowl: String = cat_companion.find_bowl_target(ray["origin"], ray["dir"])
		if not bowl.is_empty():
			var bowl_message: String = cat_companion.refill_bowl(bowl)
			_set_status(bowl_message)
			if life_ui != null: life_ui.show_toast(bowl_message)
			return
		var to_c = cat_companion.pet_focus() - ray["origin"]
		if to_c.length() <= 2.10 and ray["dir"].normalized().dot(to_c.normalized()) >= 0.58:
			var pres = cat_companion.try_pet(ray["origin"], ray["dir"])
			if pres.get("accepted", false):
				residents.story.record("cat", "companion")
			_set_status(str(pres.get("message", "")))
			if life_ui != null: life_ui.show_toast(str(pres.get("message", "")))
			return
	# 5b. Optional non-persistent G28 wreck interior observation clue (underwater inside aft hold)
	if worlds.wreck_interior != null and is_instance_valid(worlds.wreck_interior) and player.water_mode == player.WaterMode.SUBMERGED:
		var clue_msg: String = worlds.wreck_interior.inspect_clue_if_near(player.camera.global_position)
		if clue_msg != "":
			_set_status(clue_msg)
			if life_ui != null: life_ui.show_toast(clue_msg, 4.2)
			return
	# 6. Nearest door or sea window
	var dmsg = worlds.toggle_nearest_door_or_window(player.global_position)
	_set_status(dmsg)
	if life_ui != null and dmsg != "": life_ui.show_toast(dmsg, 1.8)

func _home_feedback(message: String) -> void:
	_set_status(message)
	if life_ui != null:
		life_ui.show_toast(message)

func _begin_home_edit(rotate_only: bool) -> void:
	if home_life.edit_blocked():
		_home_feedback(_placement_reason_label("EDIT_BLOCKED"))
		return
	if active_place_item_id != "" or home_life.moving_id != "":
		return
	var rec: Dictionary = home_life.target(player.get_aim_ray())
	var reason: String = home_life.mutable_reason(rec)
	if not reason.is_empty():
		_home_feedback(_placement_reason_label(reason))
		return
	home_life.moving_id = str(rec.id)
	home_life.fixed_yaw = rec.root.rotation.y
	home_life.rotate_in_place = rotate_only
	active_place_yaw_offset = PI * .25 if rotate_only else 0.0

func _confirm_home_edit(ray: Dictionary) -> Dictionary:
	var uid: String = home_life.moving_id
	var rec: Dictionary = luminaires.by_id.get(uid, {})
	var blocked: String = home_life.mutable_reason(rec)
	if not blocked.is_empty():
		_home_feedback(_placement_reason_label(blocked))
		return {"ok": false, "reason": blocked}
	var pose: Dictionary = home_life.preview(ray, rec.assetId, uid)
	if not pose.valid:
		_home_feedback(_placement_reason_label(pose.reason))
		return {"ok": false, "reason": pose.reason}
	luminaires.move_luminaire(uid, pose.at, pose.yaw, pose.surfaceType)
	placed_items_by_world[current_world] = luminaires.serialize().get("items", [])
	home_life.clear_edit()
	_home_feedback("已调整「%s」" % luminaires.get_label(rec.assetId))
	return {"ok": true, "instanceId": uid}

func _restore_home_activity_input() -> void:
	if life_ui != null and not life_ui.any_panel_open() and life_ui.visible:
		player.set_mouse_capture(true)

func _read_home_book() -> void:
	home_activity_open = true
	life_ui.present_dialogue("《退潮以后》", "傍晚退潮了。我把雨靴留在门外，免得把沙带进屋。\n\n礁石之间剩着几汪水，倒映着没亮起来的灯。等我走回门廊，猫已经坐在椅脚边。今天没找到特别的贝壳。我坐了一会儿，也觉得够了。",
		["合上书"], [life_ui.close_all_panels])

func _use_home_inventory_item(iid: String) -> void:
	if home_life == null or player.water_mode != player.WaterMode.LAND or player.boat_riding or player.bike_riding:
		_home_feedback("可以回到陆地，找个地方慢慢休息")
		return
	if inventory.get_count(iid) <= 0 or life_ui.any_panel_open():
		return
	match str(inventory.get_def(iid).get("use", "")):
		"read":
			_read_home_book()
		"drink":
			home_activity_open = true
			life_ui.present_dialogue("柠檬海盐茶", "杯沿有一圈细小的盐粒。要现在喝掉这一杯吗？",
				["喝一杯", "留着以后喝"], [_drink_home_tea.bind(iid), life_ui.close_all_panels])

func _drink_home_tea(iid: String) -> void:
	if not life_ui.is_dialogue_open() or inventory.get_def(iid).get("use") != "drink":
		return
	var result := inventory.remove_item(iid, 1)
	life_ui.close_all_panels()
	if result.ok:
		inventory.stats["homeDrinksUsed"] = int(inventory.stats.get("homeDrinksUsed", 0)) + 1
		_home_feedback("喝完了一杯海盐茶。柠檬的清香还留在杯口。")

func _use_placed_home_item(rec: Dictionary) -> bool:
	var spec: Dictionary = luminaires.get_item_spec(rec.assetId)
	match str(spec.get("use", "")):
		"read":
			if life_ui != null:
				_read_home_book()
		"toy":
			var visual: Node3D = rec.root.get_child(0)
			var tween := visual.create_tween()
			tween.tween_property(visual, "rotation:z", -.15, .12)
			tween.tween_property(visual, "rotation:z", 0.0, .22)
			var noticed: bool = is_instance_valid(cat_companion) and cat_companion.notice_home_toy(rec.id)
			_home_feedback("浮球晃了几下。等猫有空，也许会过来。" if noticed else "浮球晃了晃。猫现在没法走过来。")
		"planter":
			_home_feedback("捻一下迷迭香，指尖留了一点清香。")
		_:
			return false
	return true

func _action_place_luminaire() -> void:
	if active_place_item_id != "":
		var ray = player.get_aim_ray()
		var pres = place_owned_item_at_ray(active_place_item_id, ray["origin"], ray["dir"])
		_set_status(str(pres.get("message", "")))
		return
	if not dev_tools_enabled:
		_set_status("生产模式禁用无限生成物品 — 请先赶海拾取、前往杂货铺兑换并按 I 选择摆放")
		if life_ui != null: life_ui.show_toast("请按 I 打开背包选择已兑换物品摆放")
		return
	var aid = luminaires.get_placeable_types()[selected_type_idx]
	var ray = player.get_aim_ray()
	var vr = luminaires.validate_placement(get_world_3d().direct_space_state, ray["origin"], ray["dir"], aid)
	if not bool(vr.get("valid", false)):
		_set_status("拒绝摆放(%s): %s" % [luminaires.get_label(aid), str(vr.get("reason", "INVALID"))])
		return
	var rec = luminaires.spawn(aid, vr["at"], vr["yaw"], true, 1.0, "", str(vr["surfaceType"]), false, "")
	selected_lum_id = rec["id"]
	_refresh_hud_lists()
	_set_status("[开发态] 已摆放[%s] -> %s" % [str(vr["surfaceType"]), selected_lum_id])

func _action_move_luminaire() -> void:
	if selected_lum_id == "" or not luminaires.by_id.has(selected_lum_id): return
	var aid = luminaires.by_id[selected_lum_id]["assetId"]
	var ray = player.get_aim_ray()
	var vr = luminaires.validate_placement(get_world_3d().direct_space_state, ray["origin"], ray["dir"], aid, selected_lum_id)
	if not bool(vr.get("valid", false)):
		_set_status("移动失败(保留原位): " + str(vr.get("reason", "INVALID")))
		return
	luminaires.move_luminaire(selected_lum_id, vr["at"], vr["yaw"], str(vr["surfaceType"]))
	_set_status("已移至[%s]: %s" % [str(vr["surfaceType"]), selected_lum_id])

func _action_rotate_luminaire() -> void:
	if selected_lum_id == "": return
	luminaires.rotate_by(selected_lum_id, PI * 0.25)
	_set_status("旋转 +45°: " + selected_lum_id)

func _action_toggle_luminaire() -> void:
	if selected_lum_id == "": return
	var on = luminaires.toggle_enabled(selected_lum_id)
	_refresh_hud_lists()
	_set_status(selected_lum_id + (" 开启" if on else " 关闭"))

func _action_remove_luminaire() -> void:
	if selected_lum_id == "": return
	var old = selected_lum_id
	luminaires.remove(old)
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	_set_status("已移除: " + old)

func _set_status(msg: String) -> void:
	if hud_status != null:
		hud_status.text = msg

func _refresh_hud_lists() -> void:
	if hud_active_opt == null: return
	hud_active_opt.clear()
	if luminaires.entries.is_empty():
		hud_active_opt.add_item("无已摆放物品")
		selected_lum_id = ""
		return
	var sel_idx = 0
	for i in range(luminaires.entries.size()):
		var e = luminaires.entries[i]
		hud_active_opt.add_item(e["id"] + (" · 开" if e["enabled"] else " · 关"))
		hud_active_opt.set_item_metadata(i, e["id"])
		if e["id"] == selected_lum_id:
			sel_idx = i
	hud_active_opt.selected = sel_idx
	selected_lum_id = str(hud_active_opt.get_item_metadata(sel_idx))

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.72)
	cross.size = Vector2(4, 4)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	hud_layer.add_child(cross)

	var top_panel = PanelContainer.new()
	top_panel.position = Vector2(10, 10)
	var top_vb = VBoxContainer.new()
	top_panel.add_child(top_vb)
	hud_perf = Label.new()
	hud_perf.text = "TE-G04 Godot 4.7 Forward+"
	top_vb.add_child(hud_perf)
	hud_status = Label.new()
	hud_status.text = "左键环视(ESC) | WASD | E交互(抚摸猫/门窗) | B轻抚猫 | H壁炉 | C落座 | R天气 | M静音 | F1隐HUD | F5存/F9读 | F12截图"
	top_vb.add_child(hud_status)
	hud_layer.add_child(top_panel)

	var panel = PanelContainer.new()
	panel.position = Vector2(920, 68)
	panel.custom_minimum_size = Vector2(346, 0)
	var vb = VBoxContainer.new()
	panel.add_child(vb)

	var row0 = HBoxContainer.new()
	hud_world_opt = OptionButton.new()
	var world_keys = ["cottage", "cafe", "grocery", "coexist"]
	for w in world_keys:
		hud_world_opt.add_item("场景: " + w)
	hud_world_opt.selected = max(0, world_keys.find(current_world))
	hud_world_opt.item_selected.connect(func(idx):
		load_world(world_keys[idx], true)
		_set_status("切换场景 -> " + world_keys[idx])
	)
	row0.add_child(hud_world_opt)
	var btn_w = Button.new(); btn_w.text = "天气(R)"; btn_w.pressed.connect(func():
		var order = ["day", "overcast", "night"]
		lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
	)
	row0.add_child(btn_w)
	var btn_u = Button.new(); btn_u.text = "画质(U)"; btn_u.pressed.connect(func():
		var tiers = ["high", "medium", "low"]
		lighting.set_quality_tier(tiers[(tiers.find(lighting.quality_tier) + 1) % tiers.size()])
	)
	row0.add_child(btn_u)
	vb.add_child(row0)

	var row1 = HBoxContainer.new()
	hud_type_opt = OptionButton.new()
	for aid in luminaires.get_placeable_types():
		hud_type_opt.add_item(luminaires.get_label(aid))
	hud_type_opt.item_selected.connect(func(idx): selected_type_idx = idx)
	row1.add_child(hud_type_opt)
	var btn_p = Button.new(); btn_p.text = "摆放(P)"; btn_p.pressed.connect(_action_place_luminaire)
	row1.add_child(btn_p)
	vb.add_child(row1)

	var row2 = HBoxContainer.new()
	hud_active_opt = OptionButton.new()
	hud_active_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_active_opt.item_selected.connect(func(idx):
		var meta = hud_active_opt.get_item_metadata(idx)
		if meta != null: selected_lum_id = str(meta)
	)
	row2.add_child(hud_active_opt)
	vb.add_child(row2)

	var row3 = HBoxContainer.new()
	for spec in [["移至准星(G)", _action_move_luminaire], ["转45°(Q)", _action_rotate_luminaire], ["开关(T)", _action_toggle_luminaire], ["移除(X)", _action_remove_luminaire]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row3.add_child(b)
	vb.add_child(row3)

	var row4 = HBoxContainer.new()
	for spec in [["抚摸猫(B)", _action_pet_cat], ["壁炉(H)", func():
		if worlds.is_cottage_active:
			_set_status("壁炉: " + ("开" if worlds.toggle_hearth() else "关"))
	], ["门窗(E)", func(): _set_status(worlds.toggle_nearest_door_or_window(player.global_position))], ["静音(M)", func():
		_set_status("音频: " + ("静音" if audio_env.toggle_mute() else "恢复"))
	]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row4.add_child(b)
	vb.add_child(row4)

	var row5 = HBoxContainer.new()
	for spec in [["保存(F5)", func():
		var sr = save_session_state()
		_set_status("已保存完整存档 (%d件+猫)" % sr["luminaireCount"])
	], ["恢复(F9)", func():
		var lr = load_session_state()
		_set_status("已恢复完整存档" if lr["loaded"] else "无存档")
	], ["截图(F12)", _action_take_screenshot]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row5.add_child(b)
	vb.add_child(row5)

	hud_layer.add_child(panel)

func _setup_web_bridge() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("window.__teWebReady = true; window.__teWebCmd = null; window.__teWebLastRes = null; window.__teWebState = {};", true)

func _tick_web_bridge(delta: float, wall_ms: float) -> void:
	if _web_tour_active:
		_web_tour_t += delta * 0.42
		player.benchmark_override = true
		player.set_camera_free_pose(
			Vector3(-4.8 + sin(_web_tour_t) * 1.15, 4.15, -1.6 + cos(_web_tour_t) * 0.85),
			Vector3(-4.2 + cos(_web_tour_t * 0.7) * 2.2, 3.25, -4.4)
		)
	if _web_recording:
		_web_wall_samples.append(snapped(wall_ms, 0.02))
		_web_draw_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

	if Engine.get_process_frames() % 6 == 0:
		var st = {
			"ready": true,
			"renderer": RenderingServer.get_current_rendering_method(),
			"gpu": RenderingServer.get_video_adapter_name(),
			"viewport": [get_viewport().size.x, get_viewport().size.y],
			"coldLoadMs": load_time_ms,
			"world": current_world,
			"weather": lighting.current_weather,
			"qualityTier": lighting.quality_tier,
			"lockExposure": lighting.lock_exposure,
			"webLightmap": lighting.web_lightmap_enabled,
			"fps": Engine.get_frames_per_second(),
			"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			"vramMB": snapped(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.1),
			"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			"hearthEnabled": worlds.hearth_enabled,
			"luminaires": luminaires.entries.size(),
			"catState": cat_companion.state if (cat_companion != null and is_instance_valid(cat_companion)) else "none",
			"catOnFloor": cat_companion.is_on_floor() if (cat_companion != null and is_instance_valid(cat_companion)) else false,
			"catPos": [snapped(cat_companion.global_position.x, 0.01), snapped(cat_companion.global_position.y, 0.01), snapped(cat_companion.global_position.z, 0.01)] if (cat_companion != null and is_instance_valid(cat_companion)) else [],
			"audioMuted": audio_env.muted if audio_env != null else true,
			"recordingCount": _web_wall_samples.size(),
		}
		JavaScriptBridge.eval("window.__teWebState = " + JSON.stringify(st) + ";", true)

	var cmd_raw = JavaScriptBridge.eval("var _c = window.__teWebCmd; window.__teWebCmd = null; _c || '';", true)
	if typeof(cmd_raw) != TYPE_STRING or cmd_raw == "":
		return
	var cmd = JSON.parse_string(cmd_raw)
	if not (cmd is Dictionary):
		return
	var act = str(cmd.get("action", ""))
	var res: Dictionary = {"action": act, "ok": true}
	if act == "set_hud":
		hud_hidden = not bool(cmd.get("visible", true))
		if hud_layer != null: hud_layer.visible = not hud_hidden
	elif act == "set_weather":
		var w = str(cmd.get("weather", "day"))
		lighting.set_weather(w)
		var l_on = (w != "day")
		for e in luminaires.entries:
			if not bool(e.get("ownedByPlayer", false)):
				luminaires.set_enabled(str(e["id"]), l_on)
		worlds.set_hearth_enabled(l_on)
	elif act == "set_quality":
		lighting.set_quality_tier(str(cmd.get("tier", "medium")))
	elif act == "set_lock_exposure":
		lighting.set_lock_exposure(bool(cmd.get("locked", false)))
	elif act == "set_lightmap":
		lighting.set_web_lightmap_enabled(bool(cmd.get("enabled", false)))
	elif act == "set_cam":
		var p = cmd.get("pos", [-3.5, 4.1, -0.8])
		var l = cmd.get("look", [-6.0, 3.6, -4.5])
		player.benchmark_override = true
		player.set_camera_free_pose(Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(l[0]), float(l[1]), float(l[2])))
	elif act == "set_cat":
		if cat_companion != null:
			var cp = cmd.get("pos", [-4.95, 2.68, -2.30])
			cat_companion.global_position = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
			cat_companion.rotation.y = float(cmd.get("yaw", -2.55))
			cat_companion.force_state(str(cmd.get("state", "idle")), 20.0)
	elif act == "move_table_lamp":
		var mp = cmd.get("pos", [-10.35, 3.30, -2.75])
		var target_id = ""
		for e in luminaires.entries:
			if str(e.get("assetId", "")) == "shared_coastal_table_lamp":
				target_id = str(e["id"]); break
		if target_id != "":
			luminaires.move_luminaire(target_id, Vector3(float(mp[0]), float(mp[1]), float(mp[2])))
			luminaires.set_enabled(target_id, bool(cmd.get("on", true)))
			res["lampId"] = target_id
		else:
			res["ok"] = false
	elif act == "save_session":
		res["save"] = save_session_state()
	elif act == "load_session":
		res["load"] = load_session_state()
	elif act == "start_perf":
		_web_wall_samples.clear()
		_web_draw_samples.clear()
		_web_tour_t = 0.0
		_web_tour_active = bool(cmd.get("tour", true))
		_web_recording = true
	elif act == "stop_perf":
		_web_recording = false
		_web_tour_active = false
		var sorted_w = _web_wall_samples.duplicate()
		sorted_w.sort()
		var n = sorted_w.size()
		var avg_w = 0.0
		for v in sorted_w: avg_w += float(v)
		avg_w = avg_w / float(max(1, n))
		var avg_dc = 0.0
		for d in _web_draw_samples: avg_dc += float(d)
		avg_dc = avg_dc / float(max(1, _web_draw_samples.size()))
		res["frames"] = n
		res["avgWallMs"] = snapped(avg_w, 0.02)
		res["p50WallMs"] = sorted_w[int(n * 0.50)] if n > 0 else 0.0
		res["p95WallMs"] = sorted_w[int(min(n - 1, n * 0.95))] if n > 0 else 0.0
		res["p99WallMs"] = sorted_w[int(min(n - 1, n * 0.99))] if n > 0 else 0.0
		res["maxWallMs"] = sorted_w[n - 1] if n > 0 else 0.0
		res["avgDrawCalls"] = snapped(avg_dc, 0.1)
	JavaScriptBridge.eval("window.__teWebLastRes = " + JSON.stringify(res) + ";", true)
