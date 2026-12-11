extends SceneTree
## Micro-benchmark of the Brain primitives: godot --headless --path . -s scripts/tools/bench.gd

func _init() -> void:
	var b := Brain.new()
	var seq := [Vector2i(7,7), Vector2i(8,8), Vector2i(7,8), Vector2i(6,9), Vector2i(8,6), Vector2i(9,7), Vector2i(6,6), Vector2i(5,5), Vector2i(9,9), Vector2i(10,10)]
	for i in seq.size():
		b.play(Brain.idx(seq[i]), 1 + i % 2)
	var p := Brain.idx(Vector2i(8, 7))
	var t := Time.get_ticks_usec()
	for i in 10000:
		b.play(p, 1)
		b.undo()
	print("play+undo: %.1f us" % ((Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	for i in 10000:
		b.gen_moves(1, 10)
	print("gen_moves: %.1f us" % ((Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	for i in 10000:
		b.evaluate(1)
	print("evaluate: %.1f us" % ((Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	for i in 10000:
		b.threat(Vector2i(8, 7), 1)
	print("threat: %.1f us" % ((Time.get_ticks_usec() - t) / 10000.0))
	t = Time.get_ticks_usec()
	var r := b.think({"depth": 20, "time_ms": 3000, "vcf": 0})
	print("think 3s: nodes=%d depth=%d -> %.0f nodes/s" % [r["nodes"], r["depth"], r["nodes"] / ((Time.get_ticks_usec() - t) / 1e6)])
	quit()
