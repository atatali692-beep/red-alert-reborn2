extends Node
## High-level game state controller, speed multiplier, pause state, and
## configurable simulation tick rate (20 / 30 / 60 Hz) for Stage 1 benchmarking.

signal state_changed(new_state: GameState)
signal sim_hz_changed(new_hz: int)
signal speed_changed(new_speed: float)

enum GameState {
	ACTIVE,
	PAUSED,
	VICTORY,
	DEFEAT,
}

const ALLOWED_SIM_HZ: Array[int] = [20, 30, 60]
const ALLOWED_SPEEDS: Array[float] = [1.0, 1.5, 2.0]

var state: GameState = GameState.ACTIVE
var sim_hz: int = 30
var game_speed: float = 1.0
var credits: int = 2500
var player_faction: String = "aegis_alliance"
var enemy_faction: String = "iron_pact"


func set_state(new_state: GameState) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func toggle_pause() -> void:
	if state == GameState.VICTORY or state == GameState.DEFEAT:
		return
	if state == GameState.PAUSED:
		set_state(GameState.ACTIVE)
	else:
		set_state(GameState.PAUSED)


func set_sim_hz(new_hz: int) -> void:
	if not ALLOWED_SIM_HZ.has(new_hz):
		return
	if sim_hz == new_hz:
		return
	sim_hz = new_hz
	sim_hz_changed.emit(sim_hz)


func cycle_sim_hz() -> void:
	var idx: int = ALLOWED_SIM_HZ.find(sim_hz)
	var next_idx: int = (idx + 1) % ALLOWED_SIM_HZ.size()
	set_sim_hz(ALLOWED_SIM_HZ[next_idx])


func cycle_speed() -> void:
	var idx: int = ALLOWED_SPEEDS.find(game_speed)
	var next_idx: int = (idx + 1) % ALLOWED_SPEEDS.size()
	game_speed = ALLOWED_SPEEDS[next_idx]
	speed_changed.emit(game_speed)


func is_running() -> bool:
	return state == GameState.ACTIVE
