extends Node2D
## Main scene (scenes/main.tscn), Role 2.
## Owns the game loop: spawning players, enemy waves (WaveSpawner) and
## asteroid fields, and the keyboard shortcuts for pause/restart/menu. All screens live in the UI
## scene (Role 1), which talks to this script only through signals.

const PlayerScene := preload("res://scenes/game/player.tscn")
const EnemyScene := preload("res://scenes/game/enemy.tscn")
const BulletScene := preload("res://scenes/game/bullet.tscn")
const AsteroidFieldScene := preload("res://scenes/game/asteroid_field.tscn")
## An asteroid field flies through every this many waves.
const ASTEROID_EVERY := 3
const ASTEROID_ROWS := 8
const SNAPSHOT_INTERVAL := 0.08

const P1_COLOR := Color(0.3, 0.9, 1.0)
const P2_COLOR := Color(1.0, 0.75, 0.25)
var _network_started := false
var _snapshot_elapsed := 0.0
var _next_network_id := 3
var _server_peer_id := 0
var _replicas: Dictionary = {}

@onready var world: Node2D = $World
@onready var waves: Node = $WaveSpawner
@onready var ui: CanvasLayer = $UI


func _ready() -> void:
	randomize()
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.07))
	waves.wave_started.connect(_on_wave_started)

	ui.start_requested.connect(_start_local)
	ui.host_requested.connect(_host_online)
	ui.join_requested.connect(_join_online)
	ui.restart_requested.connect(_request_restart)
	ui.resume_requested.connect(_resume)
	ui.menu_requested.connect(_return_to_menu)
	ui.quit_requested.connect(func(): get_tree().quit())
	Network.peer_joined.connect(_on_network_peer_joined)
	Network.peer_left.connect(_on_network_peer_left)
	Network.connection_failed.connect(func(): ui.show_connection_status("Could not connect. Check the host IP and port 2456."))
	Network.server_disconnected.connect(_on_server_disconnected)
	Network.player_input_received.connect(_on_player_input_received)
	Network.snapshot_received.connect(_apply_network_snapshot)
	Network.restart_requested.connect(_on_restart_requested)
	Network.restart_match_received.connect(_on_restart_match_rpc)

	GameState.change_state(GameState.State.MENU)


func _unhandled_input(event: InputEvent) -> void:
	if Network.is_online and not Network.is_host:
		return
	var s: int = GameState.state
	if s == GameState.State.MENU:
		if event.is_action_pressed("ui_accept") and ui.current_screen == "menu":
			ui.show_screen("mode")
	elif s == GameState.State.PLAYING:
		if event.is_action_pressed("pause"):
			GameState.change_state(GameState.State.PAUSED)
	elif s == GameState.State.PAUSED:
		if event.is_action_pressed("pause"):
			if ui.current_screen == "pause":
				_resume()
			else:
				ui.show_screen("pause")
		# Typing M in the chat must not leave the match.
		elif event.is_action_pressed("to_menu") and not ui.is_astra_open():
			_return_to_menu()
	elif s == GameState.State.GAME_OVER:
		if event.is_action_pressed("restart"):
			_request_restart()
		elif event.is_action_pressed("to_menu"):
			_return_to_menu()


func _process(delta: float) -> void:
	if Network.is_online and Network.is_host and _network_started:
		_snapshot_elapsed += delta
		if _snapshot_elapsed >= SNAPSHOT_INTERVAL:
			_snapshot_elapsed = 0.0
			Network.broadcast_snapshot(_make_network_snapshot())


# ---------------- Game loop ----------------
func _start_local(count: int) -> void:
	Network.disconnect_session()
	_network_started = false
	GameState.player_count = count
	start_game()

func _host_online() -> void:
	var err: Error = Network.host_game()
	if err != OK:
		ui.show_host_error("Could not open port 2456 (error %d)." % err)
		return
	var address := "No IPv4 address found"
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127."):
			address = ip
			break
	ui.show_host(address)

func _join_online(address: String) -> void:
	if not address.is_valid_ip_address():
		ui.show_connection_status("Enter a valid host IP address.")
		return
	ui.show_connection_status("Connecting to %s..." % address)
	var err: Error = Network.join_game(address)
	if err != OK:
		Network.disconnect_session()
		ui.show_connection_status("Could not start connection (error %d)." % err)

func _on_network_peer_joined(_peer_id: int) -> void:
	if not Network.is_host or _network_started:
		return
	_network_started = true
	_server_peer_id = _peer_id
	GameState.player_count = 2
	start_game()
	_begin_online_match.rpc()

@rpc("authority", "call_remote", "reliable")
func _begin_online_match() -> void:
	_network_started = true
	GameState.player_count = 2
	start_game()

func _on_network_peer_left(_peer_id: int) -> void:
	if Network.is_host and _network_started:
		Network.disconnect_session()
		_network_started = false
		_clear_world()
		GameState.change_state(GameState.State.MENU)
		ui.show_screen("disconnected")
		_server_peer_id = 0

func _on_server_disconnected() -> void:
	_network_started = false
	_clear_world()
	GameState.change_state(GameState.State.MENU)
	ui.show_screen("disconnected")


func start_game() -> void:
	_clear_world()
	GameState.reset_match()
	ui.reset_astra_conversations()
	_next_network_id = 3
	_replicas.clear()
	var size := get_viewport_rect().size
	if GameState.player_count == 1:
		_spawn_player(1, P1_COLOR, Vector2(size.x * 0.5, size.y - 80))
	else:
		_spawn_player(1, P1_COLOR, Vector2(size.x * 0.35, size.y - 80))
		_spawn_player(2, P2_COLOR, Vector2(size.x * 0.65, size.y - 80))
	if not Network.is_online or Network.is_host:
		waves.start(world)
	else:
		waves.stop()
	GameState.change_state(GameState.State.PLAYING)


func _spawn_player(id: int, col: Color, pos: Vector2) -> void:
	var p := PlayerScene.instantiate()
	p.setup(id, col)
	p.name = "Player%d" % id
	p.network_id = id
	if Network.is_online and not Network.is_host:
		p.set_deferred("collision_layer", 0)
		p.set_deferred("collision_mask", 0)
	_replicas[id] = p
	p.position = pos
	p.died.connect(_on_player_died)
	world.add_child(p)


func _on_wave_started(number: int) -> void:
	GameState.set_wave(number)
	if number % ASTEROID_EVERY == 0:
		spawn_asteroid_field()


func spawn_asteroid_field() -> TileMapLayer:
	var field: TileMapLayer = AsteroidFieldScene.instantiate()
	var tile: Vector2i = field.tile_set.tile_size
	var cols := ceili(get_viewport_rect().size.x / tile.x) + 1
	field.position = Vector2(0, -ASTEROID_ROWS * tile.y - 40)
	field.network_id = _next_network_id
	_next_network_id += 1
	world.add_child(field)
	field.build(cols, ASTEROID_ROWS)
	return field


func _on_player_died(_id: int) -> void:
	if GameState.is_match_over():
		end_game()


func end_game() -> void:
	waves.stop()
	var new_record: bool = not Network.is_online or Network.is_host
	if new_record:
		new_record = GameState.commit_high_score()
	ui.set_game_over_result(new_record)
	GameState.change_state(GameState.State.GAME_OVER)


func _resume() -> void:
	if Network.is_online and not Network.is_host:
		return
	GameState.change_state(GameState.State.PLAYING)


func _return_to_menu() -> void:
	if Network.is_online:
		Network.disconnect_session()
		_network_started = false
	_clear_world()
	GameState.change_state(GameState.State.MENU)


func _request_restart() -> void:
	if not Network.is_online:
		start_game()
	elif Network.is_host:
		start_game()
		Network.restart_match.rpc()
	else:
		Network.request_match_restart.rpc_id(1)


func _on_restart_requested(peer_id: int) -> void:
	if peer_id != _server_peer_id or GameState.state != GameState.State.GAME_OVER:
		return
	start_game()
	Network.restart_match.rpc()


func _on_restart_match_rpc() -> void:
	_network_started = true
	GameState.player_count = 2
	start_game()


func _clear_world() -> void:
	waves.stop()
	for c in world.get_children():
		world.remove_child(c)
		c.queue_free()
	_replicas.clear()


func _on_player_input_received(peer_id: int, direction: Vector2, shooting: bool) -> void:
	if not Network.is_host or peer_id != _server_peer_id or GameState.state != GameState.State.PLAYING:
		return
	var remote_player := world.get_node_or_null("Player2")
	if remote_player and remote_player.has_method("set_network_input"):
		remote_player.set_network_input(direction, shooting)


func _make_network_snapshot() -> Dictionary:
	var entities: Array[Dictionary] = []
	for node in world.get_children():
		if node.is_in_group("player"):
			entities.append({"kind": "player", "id": node.get("network_id"), "position": node.position, "rotation": node.rotation, "invuln": node.get("_invuln")})
		elif node.is_in_group("enemy"):
			if node.get("network_id") == 0:
				node.set("network_id", _next_network_id)
				_next_network_id += 1
			entities.append({"kind": "enemy", "id": node.get("network_id"), "position": node.position, "rotation": node.rotation, "speed": node.get("speed"), "wobble": node.get("wobble"), "time": node.get("_t")})
		elif node.is_in_group("bullet"):
			if node.get("network_id") == 0:
				node.set("network_id", _next_network_id)
				_next_network_id += 1
			entities.append({"kind": "bullet", "id": node.get("network_id"), "position": node.position, "shooter": node.get("shooter_id"), "color": node.get("color")})
		elif node is TileMapLayer and node.has_method("damage_for_body"):
			var cells: Array[Dictionary] = []
			for cell in node.get_used_cells():
				cells.append({"cell": cell, "source": node.get_cell_source_id(cell), "atlas": node.get_cell_atlas_coords(cell), "alternative": node.get_cell_alternative_tile(cell)})
			entities.append({"kind": "asteroid", "id": node.get("network_id"), "position": node.position, "speed": node.get("speed"), "cells": cells})
	return {"entities": entities, "scores": [GameState.scores[1], GameState.scores[2]], "lives": [GameState.lives[1], GameState.lives[2]], "wave": GameState.wave, "state": GameState.state}


func _apply_network_snapshot(snapshot: Dictionary) -> void:
	if Network.is_host or not _network_started:
		return
	var active_ids: Dictionary = {}
	for data: Dictionary in snapshot.get("entities", []):
		var entity_id: int = data.get("id", 0)
		active_ids[entity_id] = true
		var node = _replicas.get(entity_id)
		if not is_instance_valid(node):
			node = _create_replica(data)
			if node == null:
				continue
			_replicas[entity_id] = node
			if node.is_in_group("bullet"):
				Audio.play("shoot", 0.08)
		_apply_replica_data(node, data)
	for entity_id in _replicas.keys():
		if not active_ids.has(entity_id):
			var stale = _replicas[entity_id]
			if is_instance_valid(stale):
				_play_removed_fx(stale)
				stale.queue_free()
			_replicas.erase(entity_id)
	var scores: Array = snapshot.get("scores", [0, 0])
	var lives: Array = snapshot.get("lives", [3, 3])
	for id in [1, 2]:
		if GameState.scores[id] != scores[id - 1]:
			GameState.scores[id] = scores[id - 1]
			GameState.score_changed.emit(id, GameState.scores[id])
		if GameState.lives[id] != lives[id - 1]:
			if lives[id - 1] < GameState.lives[id]:
				_play_hit_fx(id)
			GameState.lives[id] = lives[id - 1]
			GameState.lives_changed.emit(id, GameState.lives[id])
	var new_wave: int = snapshot.get("wave", 0)
	if GameState.wave != new_wave:
		GameState.set_wave(new_wave)
	var replicated_state: int = snapshot.get("state", GameState.State.PLAYING)
	if replicated_state != GameState.state:
		if replicated_state == GameState.State.GAME_OVER:
			ui.set_game_over_result(false)
		GameState.change_state(replicated_state)


func _create_replica(data: Dictionary) -> Node:
	var kind: String = data.get("kind", "")
	if kind == "player":
		var id: int = data.get("id", 1)
		var player := PlayerScene.instantiate()
		player.setup(id, P1_COLOR if id == 1 else P2_COLOR)
		player.name = "Player%d" % id
		player.died.connect(_on_player_died)
		player.collision_layer = 0
		player.collision_mask = 0
		world.add_child(player)
		return player
	if kind == "enemy":
		var enemy := EnemyScene.instantiate()
		enemy.set_process(false)
		enemy.monitoring = false
		enemy.monitorable = false
		world.add_child(enemy)
		return enemy
	if kind == "bullet":
		var bullet := BulletScene.instantiate()
		bullet.set_process(false)
		bullet.monitoring = false
		bullet.monitorable = false
		world.add_child(bullet)
		return bullet
	if kind == "asteroid":
		var field := AsteroidFieldScene.instantiate()
		field.set_process(false)
		field.collision_enabled = false
		world.add_child(field)
		return field
	return null


func _apply_replica_data(node: Node, data: Dictionary) -> void:
	node.position = data.get("position", Vector2.ZERO)
	if node.is_in_group("player"):
		node.rotation = data.get("rotation", 0.0)
		node.set("_invuln", data.get("invuln", 0.0))
	elif node.is_in_group("enemy"):
		node.rotation = data.get("rotation", 0.0)
		node.set("speed", data.get("speed", 150.0))
		node.set("wobble", data.get("wobble", 40.0))
		node.set("_t", data.get("time", 0.0))
	elif node.is_in_group("bullet"):
		node.set("shooter_id", data.get("shooter", 1))
		node.set("color", data.get("color", Color.WHITE))
		node.get_node("Body").modulate = node.get("color")
	elif node is TileMapLayer:
		node.set("speed", data.get("speed", 60.0))
		node.clear()
		for tile: Dictionary in data.get("cells", []):
			node.set_cell(tile["cell"], tile["source"], tile["atlas"], tile["alternative"])


## The client only mirrors the host, so it plays the hit and explosion
## effects itself when a snapshot shows something was destroyed.
func _play_removed_fx(node: Node) -> void:
	if node.is_in_group("enemy") and node.position.y < get_viewport_rect().size.y:
		Fx.explode(world, node.position, Color(1.0, 0.45, 0.35))
		Audio.play("explosion", 0.12)
	elif node.is_in_group("player"):
		Fx.explode(world, node.position, node.get("color"), true)
		Audio.play("explosion")


func _play_hit_fx(id: int) -> void:
	Audio.play("player_hit")
	Fx.shake(10.0)
	var player := world.get_node_or_null("Player%d" % id)
	if player:
		Fx.flash(player.get_node("Body"))
