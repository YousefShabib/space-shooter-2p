
extends RefCounted

## ASTRA - Game Context Provider
## Collects the current game state without modifying gameplay.

static func collect(tree: SceneTree, requested_player_id: int = 1) -> Dictionary:

	var player_id: int = requested_player_id
	var mode: String = "single_player"

	if Network.is_online:
		mode = "online_multiplayer"
		player_id = Network.local_player_id
	elif GameState.player_count == 2:
		mode = "local_multiplayer"
	else:
		player_id = 1

	player_id = clampi(player_id, 1, 2)

	var opponent_id: int = 2 if player_id == 1 else 1

	var enemy_count: int = 0

	for enemy in tree.get_nodes_in_group("enemy"):
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy_count += 1

	var asteroid_field_active: bool = false

	var main_scene: Node = tree.current_scene

	if main_scene != null:
		var world: Node = main_scene.get_node_or_null("World")

		if world != null:
			for node in world.get_children():
				if node is TileMapLayer and node.has_method("damage_for_body"):
					if not node.is_queued_for_deletion():
						asteroid_field_active = true
						break

	var state_name: String = "unknown"

	match GameState.state:
		GameState.State.MENU:
			state_name = "menu"

		GameState.State.PLAYING:
			state_name = "playing"

		GameState.State.PAUSED:
			state_name = "paused"

		GameState.State.GAME_OVER:
			state_name = "game_over"

	var context: Dictionary = {
		"mode": mode,
		"game_state": state_name,
		"player_id": player_id,
		"player_count": GameState.player_count,
		"player_score": int(GameState.scores.get(player_id, 0)),
		"player_lives": int(GameState.lives.get(player_id, 0)),
		"max_lives": GameState.START_LIVES,
		"wave": GameState.wave,
		"high_score": GameState.high_score,
		"enemy_count": enemy_count,
		"asteroid_field_active": asteroid_field_active
	}

	if GameState.player_count == 2:
		context["opponent_score"] = int(
			GameState.scores.get(opponent_id, 0)
		)

		context["opponent_lives"] = int(
			GameState.lives.get(opponent_id, 0)
		)

	return context
