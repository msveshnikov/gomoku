class_name Ai
extends RefCounted
## AI opponents: one Brain, four strengths. Runs on a worker thread where the platform allows,
## otherwise synchronously (the web build has no threads).

const LEVELS := [
	# Novice: one-ply judgement, misses threats now and then
	{"easy": 0.38},
	# Amateur: short search, sees immediate tactics only, picks among similar moves
	{"depth": 3, "time_ms": 450, "vcf": 0, "noise": 60},
	# Master: deep search + forced wins by fours
	{"depth": 8, "time_ms": 1300, "vcf": 16},
	# Grandmaster: deeper, longer, and refuses moves that allow the opponent a forced win
	{"depth": 12, "time_ms": 3200, "vcf": 24, "guard": 14},
]


static func choose(brain: Brain, level: int) -> Dictionary:
	var opts: Dictionary = LEVELS[clampi(level, 0, LEVELS.size() - 1)]
	if opts.has("easy"):
		return brain.think_easy(float(opts["easy"]))
	if not threads_ok():
		# no worker thread (web): the search blocks the page, so keep it short
		opts = opts.duplicate()
		opts["time_ms"] = mini(int(opts["time_ms"]), 900 if level < 3 else 1600)
	return brain.think(opts)


## A strong-but-quick suggestion for the hint button.
static func hint(brain: Brain) -> Dictionary:
	return brain.think({"depth": 6, "time_ms": 700, "vcf": 14})


static func threads_ok() -> bool:
	return not OS.has_feature("web") or OS.has_feature("threads")
