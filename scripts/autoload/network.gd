extends Node
## ENet session manager for two-player online matches.

signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal connection_failed
signal server_disconnected
signal player_input_received(peer_id: int, direction: Vector2, shooting: bool)
signal snapshot_received(snapshot: Dictionary)
signal restart_requested(peer_id: int)
signal restart_match_received

const PORT := 2456
const MAX_CLIENTS := 1
const SNAPSHOT_CHUNK_SIZE := 900

var is_online := false
var is_host := false
var local_player_id := 1
var _outgoing_snapshot_sequence := 0
var _incoming_snapshot_sequence := -1
var _incoming_snapshot_parts: Array[PackedByteArray] = []
var _incoming_snapshot_received: Array[bool] = []

func _ready() -> void:
	multiplayer.peer_connected.connect(func(id: int): peer_joined.emit(id))
	multiplayer.peer_disconnected.connect(func(id: int): peer_left.emit(id))
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): connection_failed.emit(); disconnect_session())
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game() -> Error:
	_reset_snapshot_state()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORT, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = true
	local_player_id = 1
	return OK

func join_game(address: String) -> Error:
	_reset_snapshot_state()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, PORT)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = false
	local_player_id = 2
	return OK

func disconnect_session() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	is_online = false
	is_host = false
	local_player_id = 1
	_reset_snapshot_state()

func _reset_snapshot_state() -> void:
	_outgoing_snapshot_sequence = 0
	_incoming_snapshot_sequence = -1
	_incoming_snapshot_parts.clear()
	_incoming_snapshot_received.clear()

func _on_connected() -> void:
	is_online = true
	local_player_id = 2

func _on_server_disconnected() -> void:
	disconnect_session()
	server_disconnected.emit()

func broadcast_snapshot(snapshot: Dictionary) -> void:
	if not is_host or not is_online:
		return
	var raw_data := var_to_bytes(snapshot)
	var compressed_data := raw_data.compress(FileAccess.COMPRESSION_DEFLATE)
	var chunk_count := ceili(float(compressed_data.size()) / SNAPSHOT_CHUNK_SIZE)
	_outgoing_snapshot_sequence += 1
	for chunk_index in chunk_count:
		var start := chunk_index * SNAPSHOT_CHUNK_SIZE
		var end := mini(start + SNAPSHOT_CHUNK_SIZE, compressed_data.size())
		receive_snapshot_chunk.rpc(
			_outgoing_snapshot_sequence,
			chunk_index,
			chunk_count,
			raw_data.size(),
			compressed_data.slice(start, end))

@rpc("any_peer", "call_remote", "unreliable_ordered")
func submit_player_input(direction: Vector2, shooting: bool) -> void:
	if not is_host:
		return
	var sender := multiplayer.get_remote_sender_id()
	player_input_received.emit(sender, direction.limit_length(1.0), shooting)

@rpc("authority", "call_remote", "unreliable_ordered")
func receive_snapshot_chunk(sequence: int, chunk_index: int, chunk_count: int, raw_size: int, chunk: PackedByteArray) -> void:
	if chunk_count <= 0 or chunk_index < 0 or chunk_index >= chunk_count:
		return
	if sequence < _incoming_snapshot_sequence:
		return
	if sequence > _incoming_snapshot_sequence:
		_incoming_snapshot_sequence = sequence
		_incoming_snapshot_parts.clear()
		_incoming_snapshot_parts.resize(chunk_count)
		_incoming_snapshot_received.clear()
		_incoming_snapshot_received.resize(chunk_count)
		_incoming_snapshot_received.fill(false)
	if _incoming_snapshot_parts.size() != chunk_count:
		return
	_incoming_snapshot_parts[chunk_index] = chunk
	_incoming_snapshot_received[chunk_index] = true
	for received in _incoming_snapshot_received:
		if not received:
			return
	var compressed_data := PackedByteArray()
	for part in _incoming_snapshot_parts:
		compressed_data.append_array(part)
	var raw_data := compressed_data.decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	if raw_data.is_empty():
		return
	var snapshot: Variant = bytes_to_var(raw_data)
	if snapshot is Dictionary:
		snapshot_received.emit(snapshot)

@rpc("any_peer", "call_remote", "reliable")
func request_match_restart() -> void:
	if is_host:
		restart_requested.emit(multiplayer.get_remote_sender_id())

@rpc("authority", "call_remote", "reliable")
func restart_match() -> void:
	restart_match_received.emit()
