
extends Screen

const GameContextProvider = preload("res://scripts/ai/game_context.gd")

const DEFAULT_API_URL = "http://127.0.0.1:8000/chat"
const MAX_HISTORY = 10

const ASTRA_COLOR = Color("#7DD3FC")
const USER_COLOR = Color("#FFFFFF")
const ERROR_COLOR = Color("#F87171")

@onready var chat_history: RichTextLabel = %ChatHistory
@onready var message_input: LineEdit = %MessageInput
@onready var send_button: Button = %Send
@onready var player_selector: OptionButton = %PlayerSelector
@onready var context_label: Label = %ContextLabel
@onready var status_label: Label = %StatusLabel
@onready var http_request: HTTPRequest = $HTTPRequest

var is_waiting: bool = false
var active_player_id: int = 1
var pending_player_id: int = 1
var pending_message: String = ""

var player_histories: Dictionary = {
	1: [],
	2: []
}

var player_transcripts: Dictionary = {
	1: [],
	2: []
}


# =========================
# INITIALIZATION
# =========================

func _ready() -> void:

	process_mode = Node.PROCESS_MODE_ALWAYS

	super._ready()

	chat_history.scroll_following = true
	message_input.max_length = 500
	http_request.timeout = 30.0

	player_selector.clear()
	player_selector.add_item("Player 1", 1)
	player_selector.add_item("Player 2", 2)

	send_button.pressed.connect(_on_send_pressed)
	message_input.text_submitted.connect(_on_text_submitted)
	player_selector.item_selected.connect(_on_player_selected)

	http_request.request_completed.connect(_on_request_completed)

	visibility_changed.connect(_on_chat_visibility_changed)
	GameState.state_changed.connect(_on_game_state_changed)

	reset_conversations()


# =========================
# PLAYER SELECTION
# =========================

func _on_chat_visibility_changed() -> void:

	if not is_visible_in_tree():
		message_input.release_focus()
		return

	configure_player()
	refresh_context()
	render_conversation()

	if not is_waiting:
		message_input.grab_focus()


func configure_player() -> void:

	if Network.is_online:

		active_player_id = Network.local_player_id
		player_selector.hide()

	elif GameState.player_count == 2:

		player_selector.show()
		player_selector.select(active_player_id - 1)

	else:

		active_player_id = 1
		player_selector.hide()


func _on_player_selected(index: int) -> void:

	if is_waiting:
		return

	active_player_id = player_selector.get_item_id(index)

	message_input.clear()

	render_conversation()
	refresh_context()


# =========================
# GAME CONTEXT
# =========================

func refresh_context() -> void:

	var context: Dictionary = GameContextProvider.collect(
		get_tree(),
		active_player_id
	)

	context_label.text = (
		"P%d  |  Score: %d  |  Lives: %d/%d  |  Wave: %d  |  Enemies: %d"
		% [
			context["player_id"],
			context["player_score"],
			context["player_lives"],
			context["max_lives"],
			context["wave"],
			context["enemy_count"]
		]
	)


# =========================
# SEND MESSAGE
# =========================

func _on_send_pressed() -> void:

	if is_waiting or not is_visible_in_tree():
		return

	var message: String = message_input.text.strip_edges()

	if message.is_empty():
		return

	var context: Dictionary = GameContextProvider.collect(
		get_tree(),
		active_player_id
	)

	pending_player_id = int(context["player_id"])
	pending_message = message

	add_message(
		pending_player_id,
		"You",
		message,
		USER_COLOR
	)

	message_input.clear()

	refresh_context()
	set_loading(true)

	var headers: PackedStringArray = [
		"Content-Type: application/json"
	]

	var body: String = JSON.stringify({
		"message": message,
		"history": player_histories[pending_player_id],
		"game_context": context
	})

	var api_url: String = OS.get_environment("ASTRA_API_URL")

	if api_url.is_empty():
		api_url = DEFAULT_API_URL

	var error: int = http_request.request(
		api_url,
		headers,
		HTTPClient.METHOD_POST,
		body
	)

	if error != OK:

		handle_error(
			"Unable to send your message. Please try again."
		)


func _on_text_submitted(_text: String) -> void:

	_on_send_pressed()


# =========================
# SERVER RESPONSE
# =========================

func _on_request_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray
) -> void:

	if not is_waiting:
		return

	if result == HTTPRequest.RESULT_TIMEOUT:

		handle_error(
			"Connection timed out, Commander."
		)

		return

	if result == HTTPRequest.RESULT_CANT_CONNECT:

		handle_error(
			"ASTRA is offline. Please check the backend server."
		)

		return

	if result != HTTPRequest.RESULT_SUCCESS:

		handle_error(
			"Connection failed. Please check your network."
		)

		return

	var data: Variant = JSON.parse_string(
		body.get_string_from_utf8()
	)

	if response_code != 200:

		handle_http_error(response_code, data)

		return

	if not (data is Dictionary):

		handle_error("Invalid response from ASTRA.")

		return

	if not (data.get("reply") is String):

		handle_error("ASTRA returned an invalid message.")

		return

	var reply: String = str(data["reply"]).strip_edges()

	if reply.is_empty():

		handle_error("ASTRA returned an empty response.")

		return

	add_message(
		pending_player_id,
		"ASTRA",
		reply,
		ASTRA_COLOR
	)

	save_conversation(
		pending_player_id,
		pending_message,
		reply
	)

	print(
		"ASTRA | Player: ",
		pending_player_id,
		" | Cached: ",
		data.get("cached", false)
	)

	pending_message = ""

	set_loading(false)


# =========================
# INDEPENDENT PLAYER MEMORY
# =========================

func save_conversation(
	player_id: int,
	user_message: String,
	assistant_reply: String
) -> void:

	var history: Array = player_histories[player_id]

	history.append({
		"role": "user",
		"content": user_message
	})

	history.append({
		"role": "assistant",
		"content": assistant_reply.left(4000)
	})

	while history.size() > MAX_HISTORY:

		history.pop_front()


func reset_conversations() -> void:

	http_request.cancel_request()

	pending_message = ""
	active_player_id = 1
	pending_player_id = 1

	player_histories = {
		1: [],
		2: []
	}

	player_transcripts = {
		1: [],
		2: []
	}

	for player_id in [1, 2]:

		player_transcripts[player_id].append({
			"sender": "ASTRA",
			"message": "Welcome, Commander %d! How can I assist you?" % player_id,
			"color": ASTRA_COLOR
		})

	message_input.clear()

	set_loading(false)
	render_conversation()


func _on_game_state_changed(new_state: int) -> void:

	if new_state == GameState.State.MENU:
		reset_conversations()


# =========================
# ERROR HANDLING
# =========================

func handle_http_error(
	response_code: int,
	data: Variant
) -> void:

	var detail: String = ""

	if data is Dictionary:

		if data.get("detail") is String:

			detail = str(data["detail"])

	match response_code:

		400, 422:

			handle_error(
				"Your message could not be processed."
			)

		429:

			handle_error(
				detail if not detail.is_empty()
				else "Too many messages. Please wait."
			)

		502:

			handle_error(
				"Unable to reach the AI service."
			)

		503:

			handle_error(
				"ASTRA is temporarily unavailable."
			)

		504:

			handle_error(
				"ASTRA is taking too long to respond."
			)

		_:

			handle_error(
				"Something went wrong. Error %d." % response_code
			)


func handle_error(error_message: String) -> void:

	add_message(
		pending_player_id,
		"ASTRA",
		error_message,
		ERROR_COLOR
	)

	if active_player_id == pending_player_id:

		message_input.text = pending_message
		message_input.caret_column = message_input.text.length()

	pending_message = ""

	set_loading(false)

	status_label.text = "Request failed - Try again"
	status_label.modulate = ERROR_COLOR


# =========================
# LOADING STATE
# =========================

func set_loading(loading: bool) -> void:

	is_waiting = loading

	send_button.disabled = loading
	message_input.editable = not loading
	player_selector.disabled = loading

	if loading:

		send_button.text = "Thinking..."
		status_label.text = "ASTRA is analyzing your mission..."
		status_label.modulate = ASTRA_COLOR

	else:

		send_button.text = "Send"
		status_label.text = "Ready"
		status_label.modulate = ASTRA_COLOR

		if is_visible_in_tree():
			message_input.grab_focus()


# =========================
# DISPLAY MESSAGES
# =========================

func add_message(
	player_id: int,
	sender: String,
	message: String,
	color: Color
) -> void:

	player_transcripts[player_id].append({
		"sender": sender,
		"message": message,
		"color": color
	})

	if player_transcripts[player_id].size() > 100:

		player_transcripts[player_id].pop_front()

	if player_id == active_player_id:

		render_conversation()


func render_conversation() -> void:

	chat_history.clear()

	for entry in player_transcripts[active_player_id]:

		chat_history.push_color(entry["color"])
		chat_history.push_bold()

		chat_history.add_text(entry["sender"] + ": ")

		chat_history.pop()
		chat_history.pop()

		if entry["color"] == ERROR_COLOR:

			chat_history.push_color(ERROR_COLOR)
			chat_history.add_text(entry["message"] + "\n\n")
			chat_history.pop()

		else:

			chat_history.add_text(entry["message"] + "\n\n")

func _process(_delta: float) -> void:

	if not is_visible_in_tree():
		return

	if Network.is_online:
		refresh_context()

	var back_button := find_child("Back", true, false) as Button

	if back_button != null:

		if Network.is_online and GameState.state == GameState.State.PLAYING:

			back_button.text = "Back to Game"

		else:

			back_button.text = "Back to Pause"
