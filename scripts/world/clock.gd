class_name Clock
extends RefCounted
## Time of day and seasons (host owns it, clients follow). One day lasts data.day_seconds of real
## time: day first, then dusk, night and dawn. Seasons follow each other every season_days days:
## dry, then wet (it rains part of the time in the wet season). Tuning in data/clock.json.
## Displayed hours: daylight runs 06:00 to 20:00, the night 20:00 to 06:00, whatever the real lengths.

static var _data := {}

var t := 0.0            # seconds since the expedition began
var raining := false


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/clock.json"))
	return _data


func _init() -> void:
	t = float(data()["start_fraction"]) * float(data()["day_seconds"])


## 0..1 through the current day (0 = sunrise).
func day_fraction() -> float:
	return fposmod(t, float(data()["day_seconds"])) / float(data()["day_seconds"])


func day_index() -> int:
	return int(t / float(data()["day_seconds"])) + 1


func season_index() -> int:
	return (day_index() - 1) / int(data()["season_days"]) % data()["seasons"].size()


func season() -> Dictionary:
	return data()["seasons"][season_index()]


func night_start() -> float:
	return 1.0 - float(data()["night_fraction"])


## "aube", "jour", "crepuscule" or "nuit".
func phase() -> String:
	var f := day_fraction()
	var tw := float(data()["twilight_fraction"])
	if f < tw:
		return "aube"
	if f < night_start() - tw:
		return "jour"
	if f < night_start():
		return "crepuscule"
	return "nuit"


func is_night() -> bool:
	return phase() == "nuit"


## 0 in full daylight, 1 in the middle of the night, smooth through dusk and dawn.
func darkness() -> float:
	var f := day_fraction()
	var tw := float(data()["twilight_fraction"])
	var ns := night_start()
	if f < tw:
		return 1.0 - f / tw            # dawn: getting lighter
	if f < ns - tw:
		return 0.0
	if f < ns:
		return (f - (ns - tw)) / tw    # dusk: getting darker
	return 1.0


## Displayed time, "HH:MM".
func hour_text() -> String:
	var f := day_fraction()
	var ns := night_start()
	var h := 6.0 + (f / ns) * 14.0 if f < ns else 20.0 + (f - ns) / (1.0 - ns) * 10.0
	h = fposmod(h, 24.0)
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]


func phase_name() -> String:
	return Lang.t({"aube": "aube", "jour": "jour", "crepuscule": "crépuscule", "nuit": "nuit"}[phase()])


func to_dict() -> Dictionary:
	return {"t": t, "raining": raining}


func load_dict(d: Dictionary) -> void:
	if d.has("t"):
		t = float(d["t"])
	raining = bool(d.get("raining", false))
