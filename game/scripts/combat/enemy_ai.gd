class_name EnemyAI
extends Node

var actor: FighterActor
var target_provider: Callable

var _think_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _patrol_dir: float = 0.0


func setup(p_actor: FighterActor, p_target_provider: Callable) -> void:
	actor = p_actor
	target_provider = p_target_provider
	_think_timer = randf_range(0.05, 0.35)
	_attack_cooldown = randf_range(0.4, 1.0)


func tick_ai(dt: float) -> void:
	if actor == null or actor.is_dead() or not target_provider.is_valid():
		return
	if actor.is_staggered() or actor.is_telegraphing():
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - dt)
	_think_timer -= dt

	var target: Variant = target_provider.call()
	if not (target is FighterActor):
		actor.request_move(0.0)
		return
	var player: FighterActor = target
	if not is_instance_valid(player) or player.is_dead():
		actor.request_move(0.0)
		return

	if actor.is_in_action():
		return

	var dx: float = player.position.x - actor.position.x
	var dist: float = absf(dx)
	var desired_dir: float = 1.0 if dx > 0.0 else -1.0
	actor.set_facing(int(desired_dir))

	var melee_range: float = 95.0 * actor.actor_scale
	var skill_range: float = 240.0 * actor.actor_scale
	var has_ranged: bool = actor.attacks_map.has("Q1") and float((actor.attacks_map["Q1"] as Dictionary).get("distance", 0.0)) >= 220.0

	if has_ranged and dist <= 420.0 and dist >= 130.0 and _attack_cooldown <= 0.0:
		if actor.request_attack():
			_attack_cooldown = randf_range(1.1, 1.8)
			return

	if dist <= melee_range:
		actor.request_move(0.0)
		if _attack_cooldown <= 0.0:
			var did_skill: bool = false
			if actor.is_boss or randf() < 0.35:
				if actor.is_boss:
					# Ask the actor which slots it can actually telegraph; many boss
					# role JSONs only ship Q1 (or none), so a fixed Q/W/E loop
					# silently degrades into plain attacks.
					for slot: String in actor.get_telegraph_slots():
						if actor.start_telegraph_skill(slot):
							did_skill = true
							break
				else:
					for slot in ["Q", "W", "E"]:
						if actor.request_skill(slot):
							did_skill = true
							break
			if not did_skill:
				actor.request_attack()
			_attack_cooldown = randf_range(0.75, 1.45) if not actor.is_boss else randf_range(0.65, 1.2)
	elif dist <= skill_range and actor.is_boss and _attack_cooldown <= 0.0 and randf() < 0.28:
		for slot: String in actor.get_telegraph_slots():
			if actor.start_telegraph_skill(slot):
				_attack_cooldown = 1.35
				return
		actor.request_move(desired_dir)
	else:
		if _think_timer <= 0.0:
			_think_timer = randf_range(0.18, 0.45)
			_patrol_dir = desired_dir if dist > melee_range * 0.75 else 0.0
		actor.request_move(_patrol_dir)
