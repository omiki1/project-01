extends Node

## Real OpenGL 3.3 visual QA screenshot harness for Chapter 1 《月湖残亭》 rooms & props.
## Captures 5 key gameplay moments into user scratch dir and exits cleanly.

const OUT_DIR := "C:/Users/freeing1/.gemini/antigravity/brain/3dd85c30-e031-4165-aff6-398c207f8e49/scratch/qa_ch1"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR.path_join(filename))
	print("CAPTURED: %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _run() -> void:
	var arena_scene: PackedScene = load("res://scenes/combat_arena/CombatArena.tscn")
	var arena: CombatArena = arena_scene.instantiate()
	add_child(arena)
	arena.player.test_mode = true
	await _frames(4)

	# 1. R0 Opening Vista: distant Torii landmark + trial L1 balcony + Shoji Screen + golden exit gate
	arena.start_chapter_campaign(0)
	arena.player.global_position = Vector2(-120.0, CombatArena.FLOOR_Y)
	arena.camera_rig.snap_to_target()
	await _frames(6)
	await _snap("01_r0_bridge_vista.png")

	# 2. R2 Bamboo Courtyard: bamboo midground + fg eaves + locked RoomGate + BowAshigaru laser + burning oil HazardZone!
	arena.load_chapter_room(2, false)
	arena.player.global_position = Vector2(-80.0, CombatArena.FLOOR_Y)
	arena.camera_rig.snap_to_target()
	await _frames(4)
	# Shatter left oil brazier to show active amber fire HazardZone
	if arena.prop_container.get_child_count() >= 2:
		var brazier := arena.prop_container.get_child(1) as BreakableProp
		brazier.take_hit(1, 1)
	await _frames(18)
	await _snap("02_r2_bamboo_oil_bow.png")

	# 3. C1 Broken Bridge Corridor: Tea Shrine jade glow + misty broken bridge gap + distant Torii landmark
	arena.load_chapter_room(3, false)
	arena.player.global_position = Vector2(-180.0, CombatArena.FLOOR_Y)
	arena.camera_rig.snap_to_target()
	await _frames(8)
	await _snap("03_c1_broken_bridge_shrine.png")

	# 4. R3 Vertical Tower: L0/L1/L2 hanging rafter + central Bamboo Spring + hovering SkyTengu wings!
	arena.load_chapter_room(4, false)
	arena.player.global_position = Vector2(-120.0, CombatArena.FLOOR_Y)
	arena.camera_rig.snap_to_target()
	await _frames(14)
	await _snap("04_r3_tower_tengu_spring.png")

	# 5. R4 Crimson Shrine Boss Hall: crimson moon tint + locked talisman gates + elite trio clash
	arena.load_chapter_room(5, false)
	arena.player.global_position = Vector2(-80.0, CombatArena.FLOOR_Y)
	arena.camera_rig.snap_to_target()
	await _frames(14)
	await _snap("05_r4_crimson_shrine.png")

	get_tree().quit(0)
