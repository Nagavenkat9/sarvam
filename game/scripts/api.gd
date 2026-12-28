extends Node
# The only file that talks to the server. Everything else calls these functions.
# Contract: PRD.md, section 9.

const TIMEOUT := 15.0

# Set from Settings (Game.apply_server). Default is the local dev server.
var base_url := "http://localhost:5600"

func _ready() -> void:
	# Keep answering while the game is paused behind a screen.
	process_mode = Node.PROCESS_MODE_ALWAYS

func health() -> Dictionary:
	return await _send("/health", HTTPClient.METHOD_GET, "")

func start_level(level: int, lang: String) -> Dictionary:
	return await _post("/start", {"level": level, "lang": lang})

func send_clue(run_id: String, clue_id: String) -> Dictionary:
	return await _post("/clue", {"run_id": run_id, "clue_id": clue_id})

func puzzle(run_id: String, puzzle_id: String) -> Dictionary:
	return await _post("/puzzle", {"run_id": run_id, "puzzle_id": puzzle_id})

func talk(run_id: String, npc_id: String, text: String) -> Dictionary:
	return await _post("/talk", {"run_id": run_id, "npc_id": npc_id, "wav_b64": "", "text": text})

func talk_voice(run_id: String, npc_id: String, wav_b64: String) -> Dictionary:
	return await _post("/talk", {"run_id": run_id, "npc_id": npc_id, "wav_b64": wav_b64, "text": ""})

func voice(voice_id: String) -> Dictionary:
	# Returns {"ok": true, "bytes": PackedByteArray} or {"ok": false, "bytes": ...}.
	# Any failure (404, offline, timeout) is silent: the game carries on with text only.
	var req := HTTPRequest.new()
	req.timeout = TIMEOUT
	add_child(req)
	var err := req.request(base_url + "/voice/" + voice_id.uri_encode())
	if err != OK:
		req.queue_free()
		return {"ok": false, "bytes": PackedByteArray()}
	var out: Array = await req.request_completed
	req.queue_free()
	var result: int = out[0]
	var code: int = out[1]
	var raw: PackedByteArray = out[3]
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300 or raw.is_empty():
		return {"ok": false, "bytes": PackedByteArray()}
	return {"ok": true, "bytes": raw}

func retry(run_id: String, npc_id: String) -> Dictionary:
	return await _post("/retry", {"run_id": run_id, "npc_id": npc_id})

func finish(run_id: String) -> Dictionary:
	return await _post("/finish", {"run_id": run_id})

func _post(path: String, body: Dictionary) -> Dictionary:
	var res := await _send(path, HTTPClient.METHOD_POST, JSON.stringify(body))
	if not res.ok and res.error == "busy":
		# The server asked us to wait 2 seconds and try once more.
		await get_tree().create_timer(2.0).timeout
		res = await _send(path, HTTPClient.METHOD_POST, JSON.stringify(body))
	return res

func _send(path: String, method: int, body: String) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = TIMEOUT
	add_child(req)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := req.request(base_url + path, headers, method, body)
	if err != OK:
		req.queue_free()
		return _fail("offline", "Can't reach the server. Is it running?")
	var out: Array = await req.request_completed
	req.queue_free()
	var result: int = out[0]
	var code: int = out[1]
	var raw: PackedByteArray = out[3]
	if result != HTTPRequest.RESULT_SUCCESS:
		if result == HTTPRequest.RESULT_TIMEOUT:
			return _fail("timeout", "The messenger is slow today. Try again?")
		return _fail("offline", "Can't reach the server. Is it running?")
	var parsed = JSON.parse_string(raw.get_string_from_utf8())
	if code >= 200 and code < 300:
		if parsed is Dictionary:
			return {"ok": true, "data": parsed, "error": "", "say": ""}
		return _fail("bad_reply", "The server sent something odd. Try again?")
	if parsed is Dictionary and parsed.has("error"):
		var say := str(parsed.get("say", ""))
		if say == "":
			say = "Something went wrong. Try again?"
		return _fail(str(parsed.error), say)
	return _fail("http_" + str(code), "The server answered with an error (" + str(code) + ").")

func _fail(error: String, say: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": error, "say": say}
