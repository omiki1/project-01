class_name DuelFinisher
extends RefCounted

## Wave 11 胜负手「黑白一闪」: tuning constants and pure gate helpers.
## The state machine itself lives in ArenaSession (sole owner of _duel_state);
## this type only centralises the default-proposal numbers (U3 §1.1/1.2) so
## balance tuning never has to hunt through the session script.

# Trigger gates (default proposals, see U3 §1.1).
const BOSS_HP_RATIO := 0.20
const PLAYER_HP_RATIO := 0.30

# Timeline at 60Hz synthetic frames (90 frames = 1.5s, U3 §1.2).
const TOTAL_FRAMES := 90
const BW_IN_FRAMES := 6
const CROSS_START_FRAME := 18
const CROSS_END_FRAME := 42
const CLASH_FRAME := 24
const CRACK_FRAME := 42
const CRACK_SECOND_FRAME := 54
const EXECUTE_FRAME := 66

# Presentation defaults.
const DUEL_TIME_SCALE := 0.05
const RED_KEEP := 0.18
const FLASH_COUNTER_MOVE: StringName = &"flash_counter"


static func is_last_phase(boss: ChapterBoss) -> bool:
	if boss == null:
		return false
	# Warden/Kite: enrage at half HP. Swordmaster: is_enraged() already maps
	# to phase >= 2, so this one call covers every kind (U3 §1.1).
	return boss.is_enraged()


static func hp_ratios_ok(boss_hp: int, boss_max_hp: int, player_hp: int, player_max_hp: int) -> bool:
	if boss_max_hp <= 0 or player_max_hp <= 0:
		return false
	if boss_hp <= 0 or player_hp <= 0:
		return false
	var boss_ratio: float = float(boss_hp) / float(boss_max_hp)
	var player_ratio: float = float(player_hp) / float(player_max_hp)
	return boss_ratio <= BOSS_HP_RATIO and player_ratio <= PLAYER_HP_RATIO


## Black-and-white amount (0..1, before flash_scale) for a timeline frame.
static func bw_amount_at(frame: int) -> float:
	if frame <= 0:
		return 0.0
	if frame < BW_IN_FRAMES:
		return float(frame) / float(BW_IN_FRAMES)
	if frame < EXECUTE_FRAME:
		return 1.0
	if frame < TOTAL_FRAMES:
		return 1.0 - float(frame - EXECUTE_FRAME) / float(TOTAL_FRAMES - EXECUTE_FRAME)
	return 0.0
