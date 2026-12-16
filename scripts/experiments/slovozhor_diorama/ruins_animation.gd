extends RefCounted

const Art := preload("res://scripts/battle_lab/slovozhor_art.gd")
const Energy := preload("res://scripts/battle_lab/slovozhor_energy.gd")
const Attacks := preload("res://scripts/battle_lab/slovozhor_ruins_attacks.gd")

const IDLE := preload("res://assets/battle_lab/fighters/slovozhor/animations/idle.png")
const HIT := preload("res://assets/battle_lab/fighters/slovozhor/animations/hit.png")
const SLAB := preload("res://assets/battle_lab/fighters/slovozhor/animations/slab_attack.png")
const RIFT := preload("res://assets/battle_lab/fighters/slovozhor/animations/rift_attack.png")
const PALM := preload("res://assets/battle_lab/fighters/slovozhor/animations/palm_attack.png")
const SHIFT := preload("res://assets/battle_lab/fighters/slovozhor/animations/phase_shift.png")
const EXTRACT_ONE := preload("res://assets/battle_lab/fighters/slovozhor/animations/extract_missing.png")
const EXTRACT_ALL := preload("res://assets/battle_lab/fighters/slovozhor/animations/extract_all.png")
const SCATTER := preload("res://assets/battle_lab/fighters/slovozhor/animations/scatter_letters.png")
const DEFEAT := preload("res://assets/battle_lab/fighters/slovozhor/animations/defeat.png")

const CELL := 128
const COLUMNS := 5
const FRAME_COUNT := 25
const FEET := Vector2(64, 110)
const ACTOR_SCALE := 1.42
const ATTACKS := {
	Attacks.SLAB: {"texture": SLAB, "strike_frame": 17, "recovery": .34},
	Attacks.RIFT: {"texture": RIFT, "strike_frame": 10, "recovery": .60},
	Attacks.PALM: {"texture": PALM, "strike_frame": 7, "recovery": .66},
}


static func attack_frame(kind: String, time: float, windup_start: float, strike_time: float) -> float:
	var animation: Dictionary = ATTACKS[kind]
	var strike_frame := float(animation["strike_frame"])
	if time < strike_time:
		return strike_frame * clampf(inverse_lerp(windup_start, strike_time, time), 0.0, 1.0)
	var recovery := float(animation["recovery"])
	return lerpf(strike_frame, FRAME_COUNT - 1.0, clampf((time - strike_time) / recovery, 0.0, 1.0))


static func draw(canvas: CanvasItem, feet: Vector2, clock: float, actor: Art,
		gesture: Art.Gesture, progress: float, hurt: float, kind: String = "",
		attack_index: float = 0.0, mirrored: bool = false) -> void:
	var texture := IDLE
	var frame := int(fposmod(clock * 16.0, FRAME_COUNT))
	var vigor := lerpf(1.0, .39, float(actor.armor_lost) / Art.ARMOR_CUTS.size())
	var energy := 0.0
	var opacity := vigor * (1.0 - hurt * .78)

	if gesture != Art.Gesture.IDLE:
		match gesture:
			Art.Gesture.EXTRACT_MISSING: texture = EXTRACT_ONE
			Art.Gesture.EXTRACT_ALL: texture = EXTRACT_ALL
			Art.Gesture.SCATTER: texture = SCATTER
			Art.Gesture.SHIFT: texture = SHIFT
			Art.Gesture.DOWN: texture = DEFEAT
		frame = clampi(int(progress * FRAME_COUNT), 0, FRAME_COUNT - 1)
		energy = sin(clampf(progress, 0.0, 1.0) * PI) * .77
		if gesture == Art.Gesture.DOWN:
			opacity *= 1.0 - smoothstep(.08, .83, progress)
	elif hurt > 0.0:
		texture = HIT
		frame = clampi(int((1.0 - hurt) * FRAME_COUNT), 0, FRAME_COUNT - 1)
	elif not kind.is_empty() and attack_index < FRAME_COUNT - 1:
		texture = ATTACKS[kind]["texture"]
		frame = clampi(floori(attack_index), 0, FRAME_COUNT - 1)
		energy = sin(frame * PI / (FRAME_COUNT - 1)) * .82

	var target := feet + Vector2(sin(hurt * TAU) * hurt * 6.0, hurt * 3.0)
	var region := Rect2(Vector2(frame % COLUMNS, floori(float(frame) / COLUMNS)) * CELL,
		Vector2.ONE * CELL)
	var destination := Rect2(target - FEET * ACTOR_SCALE, Vector2.ONE * CELL * ACTOR_SCALE)
	if texture != IDLE and ATTACKS.has(kind) and texture == ATTACKS[kind]["texture"] and mirrored:
		destination.size.x = -destination.size.x
	var tint := Color.WHITE.lerp(Color("#ffb4c0"), hurt * .56)
	Energy.aura(canvas, target, Art.FRONT_SCALE, clock, energy * vigor, opacity)
	canvas.draw_texture_rect_region(texture, destination, region, tint)
	if gesture != Art.Gesture.DOWN:
		actor._draw_armor(canvas, target + Vector2(0, -87), Art.FRONT_SCALE)
	Energy.aura_foreground(canvas, target, Art.FRONT_SCALE, clock, energy * vigor, opacity)
