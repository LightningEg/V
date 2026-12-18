extends RefCounted
## Stage 2 (one combat): the hero no longer aims, winds up, dashes or takes hits. In a clearing
## (sim_clearing) the hero's swings are cosmetic: a short attack pose on the sim tick so the view
## plays the swing animation; the result was decided by preparation.
## Seconds a cosmetic swing pose lasts.
const SWING_POSE := 0.35

## Start a cosmetic swing pose (no hit detection).
static func swing(sim) -> void:
	var hero = sim.hero
	hero.attack_phase = "recovery"
	hero.attack_timer = SWING_POSE
	hero.attack_cooldown = SWING_POSE

static func tick(sim, delta: float) -> void:
	var hero = sim.hero
	hero.attack_cooldown = maxf(0.0, hero.attack_cooldown - delta)
	if hero.attack_phase != "idle":
		hero.attack_timer -= delta
		if hero.attack_timer <= 0.0:
			hero.attack_phase = "idle"
			hero.attack_timer = 0.0
