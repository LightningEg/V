extends "res://scripts/tools/reference_bot.gd"
## Audit: a player who keeps Automatic jobs ON and only builds (counts plan) and does the opening deposit.
func act(sim) -> void:
	_track(sim)
	_deposit(sim)
	if sim.clock.ticks % DECIDE_EVERY != 0:
		return
	_build(sim)
	_steer_hero_counts(sim)
