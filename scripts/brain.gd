class_name Brain
extends RefCounted
## Gomoku position + AI (freestyle: five or more in a row wins, 15×15).
##
## How it plays (a classic modern engine design, all in GDScript):
##  * Pattern table: every empty point sees 4 lines of 8 neighbours (4 each side). A line is
##    3^8 = 6561 configurations; each is classified once at start-up (five, open four, four,
##    open three, three, two...) for "what does this line become if I play here".
##  * Incremental update: a stone changes the keys of only 32 points (8 per direction), so the
##    per-point patterns, threat classes and the sum of all point values stay up to date cheaply.
##  * Threat search: VCF ("victory by continuous fours") finds forced wins of up to ~20 plies;
##    the stronger levels also refuse moves that let the opponent start a VCF.
##  * Alpha-beta (negamax + PVS + transposition table + iterative deepening) over the best
##    candidate points, with forced moves (blocking a four) searched without losing depth.

const N := 15
const W := N + 4                # row stride: 4 shared wall columns between rows
const ROWS := N + 9             # 4 wall rows above, 5 below (diagonal reads wrap one row)
const SIZE := W * ROWS
const ORIGIN := 4 * W + 4       # index of point (0, 0)

const EMPTY := 0
const BLACK := 1
const WHITE := 2
const WALL := 3

# line patterns (ascending strength)
const DEAD := 0
const B1 := 1
const F1 := 2
const B2 := 3
const F2 := 4
const B3 := 5
const F3 := 6
const B4 := 7
const F4 := 8
const F5 := 9

# threat class of an empty point for one colour = what a stone there would create
const C_NONE := 0
const C_TWO := 1
const C_F3 := 2      # an open three
const C_33 := 3      # double open three
const C_B4 := 4      # a four (one way to complete)
const C_43 := 5      # four + open three
const C_FLEX4 := 6   # open four / double four: wins next move
const C_FIVE := 7    # completes five: wins now

const WIN := 1000000
const INF := 2000000000

static var PAT := PackedByteArray()
static var POW3 := PackedInt32Array([1, 3, 9, 27, 81, 243, 729, 2187])
static var DIRS := PackedInt32Array([1, W, W + 1, W - 1])
static var VAL := PackedInt32Array([0, 1, 3, 6, 18, 22, 80, 90, 500, 3000])
static var BONUS := PackedInt32Array([0, 0, 0, 260, 0, 700, 1200, 6000])
static var P10 := PackedInt32Array([1, 10, 100, 1000])
static var OFFK := PackedInt32Array([-4, -3, -2, -1, 1, 2, 3, 4])
static var CL := PackedByteArray()      # threat class of a point by its 4 line patterns (combo = Σ pat·10^d)
static var SC := PackedInt32Array()     # value of a point by its combo
static var BOARD := PackedInt32Array()   # indices of the 225 points
static var ZOB := PackedInt64Array()

var cells := PackedByteArray()
var k1 := PackedInt32Array()    # line keys from black's point of view, [p * 4 + d]
var k2 := PackedInt32Array()    # ... from white's
var cb1 := PackedInt32Array()   # combo of the 4 line patterns of a point, black
var cb2 := PackedInt32Array()
var cnt1 := PackedInt32Array()  # empty points per threat class, black
var cnt2 := PackedInt32Array()
var tot1 := 0                   # sum of point values over empty points, black
var tot2 := 0
var near := PackedByteArray()   # stones within the 5×5 square around a point
var hash := 0
var history := PackedInt32Array()

# search state
var tt := {}
var vcf_fail := {}
var nodes := 0
var deadline := 0
var aborted := false
var node_limit := 0
var stop_flag := false          # set from another thread to cancel


static func _static_init() -> void:
	_build_tables()


static func _build_tables() -> void:
	PAT.resize(6561)
	var memo := PackedInt32Array()
	memo.resize(6561)
	memo.fill(-1)
	for key in 6561:
		PAT[key] = _classify(key, memo)
	CL.resize(10000)
	SC.resize(10000)
	for combo in 10000:
		var n5 := 0
		var nf4 := 0
		var nb4 := 0
		var nf3 := 0
		var two := 0
		var v := 0
		for d in 4:
			var pt := (combo / P10[d]) % 10
			v += VAL[pt]
			if pt == F5:
				n5 += 1
			elif pt == F4:
				nf4 += 1
			elif pt == B4:
				nb4 += 1
			elif pt == F3:
				nf3 += 1
			elif pt >= F2:
				two += 1
		var c := _class(n5, nf4, nb4, nf3, two)
		CL[combo] = c
		SC[combo] = v + BONUS[c]
	BOARD.clear()
	for y in N:
		for x in N:
			BOARD.append(ORIGIN + y * W + x)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	ZOB.resize(SIZE * 3)
	for i in SIZE * 3:
		ZOB[i] = (int(rng.randi()) << 31) ^ int(rng.randi())


static func _line(key: int) -> PackedByteArray:
	var l := PackedByteArray()
	l.resize(9)
	l[4] = 1
	for i in 8:
		l[i if i < 4 else i + 1] = (key / POW3[i]) % 3
	return l


static func _five_through_centre(l: PackedByteArray) -> bool:
	var run := 1
	var i := 3
	while i >= 0 and l[i] == 1:
		run += 1
		i -= 1
	i = 5
	while i <= 8 and l[i] == 1:
		run += 1
		i += 1
	return run >= 5


static func _classify(key: int, memo: PackedInt32Array) -> int:
	if memo[key] >= 0:
		return memo[key]
	var l := _line(key)
	var r := DEAD
	if _five_through_centre(l):
		r = F5
	else:
		var n := 0
		for e in 9:
			if l[e] == 0:
				l[e] = 1
				if _five_through_centre(l):
					n += 1
				l[e] = 0
		if n >= 2:
			r = F4
		elif n == 1:
			r = B4
		else:
			for e in 9:
				if l[e] != 0:
					continue
				var bit := e if e < 4 else e - 1
				var p2 := _classify(key + POW3[bit], memo)
				if p2 >= B2 and p2 <= F4:
					r = maxi(r, p2 - 2)
	memo[key] = r
	return r


func _init() -> void:
	reset()


func reset() -> void:
	cells.resize(SIZE)
	cells.fill(WALL)
	for p in BOARD:
		cells[p] = EMPTY
	k1.resize(SIZE * 4)
	k2.resize(SIZE * 4)
	k1.fill(0)
	k2.fill(0)
	cb1.resize(SIZE)
	cb2.resize(SIZE)
	cb1.fill(0)
	cb2.fill(0)
	cnt1.resize(8)
	cnt2.resize(8)
	cnt1.fill(0)
	cnt2.fill(0)
	near.resize(SIZE)
	near.fill(0)
	tot1 = 0
	tot2 = 0
	hash = 0
	history.clear()
	tt.clear()
	vcf_fail.clear()
	# initial keys: walls count as blocked for both colours
	for p in BOARD:
		var combo := 0
		for d in 4:
			var dd := DIRS[d]
			var key := 0
			for i in 8:
				if cells[p + OFFK[i] * dd] == WALL:
					key += 2 * POW3[i]
			k1[p * 4 + d] = key
			k2[p * 4 + d] = key
			combo += PAT[key] * P10[d]
		cb1[p] = combo
		cb2[p] = combo
		cnt1[CL[combo]] += 1
		cnt2[CL[combo]] += 1
		tot1 += SC[combo]
		tot2 += SC[combo]


func clone() -> Brain:
	var b := Brain.new()
	b.cells = cells.duplicate()
	b.k1 = k1.duplicate()
	b.k2 = k2.duplicate()
	b.cb1 = cb1.duplicate()
	b.cb2 = cb2.duplicate()
	b.cnt1 = cnt1.duplicate()
	b.cnt2 = cnt2.duplicate()
	b.tot1 = tot1
	b.tot2 = tot2
	b.near = near.duplicate()
	b.hash = hash
	b.history = history.duplicate()
	return b


# ------------------------------------------------------------------ coordinates
static func idx(c: Vector2i) -> int:
	return ORIGIN + c.y * W + c.x


static func cell_of(p: int) -> Vector2i:
	var r := p - ORIGIN
	var y := floori(float(r) / W)
	return Vector2i(r - y * W, y)


static func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N


func at(c: Vector2i) -> int:
	return cells[idx(c)]


func move_count() -> int:
	return history.size()


## Colour to move: black starts.
func side_to_move() -> int:
	return BLACK if history.size() % 2 == 0 else WHITE


# ------------------------------------------------------------------ incremental update
static func _class(n5: int, nf4: int, nb4: int, nf3: int, two: int) -> int:
	if n5 > 0:
		return C_FIVE
	if nf4 > 0 or nb4 >= 2:
		return C_FLEX4
	if nb4 > 0:
		return C_43 if nf3 > 0 else C_B4
	if nf3 >= 2:
		return C_33
	if nf3 > 0:
		return C_F3
	if two > 0:
		return C_TWO
	return C_NONE


func play(p: int, color: int) -> void:
	# the point leaves the "empty" totals
	var b1 := cb1[p]
	var b2 := cb2[p]
	tot1 -= SC[b1]
	tot2 -= SC[b2]
	cnt1[CL[b1]] -= 1
	cnt2[CL[b2]] -= 1
	cells[p] = color
	hash ^= ZOB[p * 3 + color]
	history.append(p)
	_update(p, 1 if color == BLACK else 2, 1)
	for dy in range(-2 * W, 3 * W, W):
		var row := p + dy
		near[row - 2] += 1
		near[row - 1] += 1
		near[row] += 1
		near[row + 1] += 1
		near[row + 2] += 1


func undo() -> int:
	var p := history[history.size() - 1]
	history.resize(history.size() - 1)
	var color := cells[p]
	cells[p] = EMPTY
	hash ^= ZOB[p * 3 + color]
	_update(p, 1 if color == BLACK else 2, -1)
	for dy in range(-2 * W, 3 * W, W):
		var row := p + dy
		near[row - 2] -= 1
		near[row - 1] -= 1
		near[row] -= 1
		near[row + 1] -= 1
		near[row + 2] -= 1
	var b1 := cb1[p]
	var b2 := cb2[p]
	tot1 += SC[b1]
	tot2 += SC[b2]
	cnt1[CL[b1]] += 1
	cnt2[CL[b2]] += 1
	return p


## A stone (v1 = 1 own for black / 2 blocked) appears (sgn 1) or disappears (sgn -1) at p:
## update the 32 line keys around it and, where a line pattern changed, the point combos/totals.
func _update(p: int, v1: int, sgn: int) -> void:
	var v2 := 3 - v1
	var pat := PAT
	var sc := SC
	var cl := CL
	var offk := OFFK
	var pow3 := POW3
	for d in 4:
		var dd: int = DIRS[d]
		var pd: int = P10[d]
		for j in 8:
			var q: int = p + offk[j] * dd
			var cq: int = cells[q]
			if cq == WALL:
				continue
			var i := q * 4 + d
			var pw: int = pow3[7 - j] * sgn
			var a1: int = k1[i]
			var a2: int = k2[i]
			var n1k := a1 + v1 * pw
			var n2k := a2 + v2 * pw
			k1[i] = n1k
			k2[i] = n2k
			var o1: int = pat[a1]
			var n1: int = pat[n1k]
			if o1 != n1:
				var ob: int = cb1[q]
				var nb := ob + (n1 - o1) * pd
				cb1[q] = nb
				if cq == EMPTY:
					tot1 += sc[nb] - sc[ob]
					cnt1[cl[ob]] -= 1
					cnt1[cl[nb]] += 1
			var o2: int = pat[a2]
			var n2: int = pat[n2k]
			if o2 != n2:
				var ob: int = cb2[q]
				var nb := ob + (n2 - o2) * pd
				cb2[q] = nb
				if cq == EMPTY:
					tot2 += sc[nb] - sc[ob]
					cnt2[cl[ob]] -= 1
					cnt2[cl[nb]] += 1


# ------------------------------------------------------------------ rules
## The winning line through point c (5+ cells) or [] if none.
func five_line(c: Vector2i) -> Array[Vector2i]:
	var p := idx(c)
	var color := cells[p]
	var out: Array[Vector2i] = []
	if color != BLACK and color != WHITE:
		return out
	for d in 4:
		var dd := DIRS[d]
		var a := p
		while cells[a - dd] == color:
			a -= dd
		var b := p
		while cells[b + dd] == color:
			b += dd
		if (b - a) / dd + 1 >= 5:
			var q := a
			while q <= b:
				out.append(cell_of(q))
				q += dd
			return out
	return out


func is_full() -> bool:
	return history.size() >= N * N


## Threat class of point c for colour (for hints / coach overlays).
func threat(c: Vector2i, color: int) -> int:
	var p := idx(c)
	if cells[p] != EMPTY:
		return C_NONE
	return CL[cb1[p]] if color == BLACK else CL[cb2[p]]


# ------------------------------------------------------------------ move generation
func _cnt(color: int, c: int) -> int:
	return cnt1[c] if color == BLACK else cnt2[c]


func _find(color: int, c: int) -> int:
	var cb := cb1 if color == BLACK else cb2
	for p in BOARD:
		if cells[p] == EMPTY and CL[cb[p]] == c:
			return p
	return -1


## Candidate moves for `side`, best first. Forced situations return only the relevant points.
func gen_moves(side: int, limit: int) -> PackedInt32Array:
	var opp := 3 - side
	var out := PackedInt32Array()
	var mine := cb1 if side == BLACK else cb2
	var theirs := cb2 if side == BLACK else cb1
	var cl := CL
	var sc := SC
	if _cnt(side, C_FIVE) > 0:
		out.append(_find(side, C_FIVE))
		return out
	if _cnt(opp, C_FIVE) > 0:
		for p in BOARD:
			if cells[p] == EMPTY and cl[theirs[p]] == C_FIVE:
				out.append(p)
		return out
	if _cnt(side, C_FLEX4) > 0:
		out.append(_find(side, C_FLEX4))
		return out
	var keys := PackedInt32Array()
	if _cnt(opp, C_FLEX4) > 0:
		# the opponent has an open three (or better): block it or counter with a four
		for p in BOARD:
			if cells[p] != EMPTY:
				continue
			var m := mine[p]
			var t := theirs[p]
			if cl[t] >= C_B4 or cl[m] >= C_B4:
				keys.append(((sc[m] + sc[t]) << 10) | p)
	else:
		for p in BOARD:
			if near[p] > 0 and cells[p] == EMPTY:
				var a := sc[mine[p]]
				keys.append(((a + sc[theirs[p]] + (a >> 2)) << 10) | p)
	if keys.is_empty():
		if history.is_empty():
			out.append(idx(Vector2i(N / 2, N / 2)))
		else:
			for p in BOARD:
				if cells[p] == EMPTY:
					out.append(p)
					break
		return out
	keys.sort()
	var i := keys.size() - 1
	while i >= 0 and out.size() < limit:
		out.append(keys[i] & 1023)
		i -= 1
	return out


# ------------------------------------------------------------------ evaluation
func evaluate(side: int) -> int:
	if side == BLACK:
		return tot1 - (tot2 * 9) / 10
	return tot2 - (tot1 * 9) / 10


# ------------------------------------------------------------------ VCF
## A move that starts a forced win by continuous fours for `side` (side to move), or -1.
func vcf(side: int, depth: int) -> int:
	var opp := 3 - side
	if _cnt(side, C_FIVE) > 0:
		return _find(side, C_FIVE)
	if aborted or depth <= 0:
		return -1
	nodes += 1
	if (nodes & 255) == 0 and _out_of_time():
		return -1
	var key := hash ^ (depth << 1) ^ side
	if vcf_fail.has(key):
		return -1
	var mine := cb1 if side == BLACK else cb2
	var cand := PackedInt32Array()
	var their5 := _cnt(opp, C_FIVE)
	if their5 >= 2:
		return -1
	if their5 == 1:
		var f := _find(opp, C_FIVE)
		if CL[mine[f]] < C_B4:
			vcf_fail[key] = true
			return -1
		cand.append(f)
	else:
		if _cnt(side, C_FLEX4) > 0:
			return _find(side, C_FLEX4)
		var keys := PackedInt32Array()
		for p in BOARD:
			if cells[p] == EMPTY and CL[mine[p]] >= C_B4:
				keys.append((SC[mine[p]] << 10) | p)
		keys.sort()
		for i in range(keys.size() - 1, -1, -1):
			cand.append(keys[i] & 1023)
	for m in cand:
		play(m, side)
		var ok := false
		if _cnt(opp, C_FIVE) == 0:
			var n5 := _cnt(side, C_FIVE)
			if n5 >= 2:
				ok = true
			elif n5 == 1:
				var b := _find(side, C_FIVE)
				play(b, opp)
				ok = vcf(side, depth - 1) >= 0
				undo()
		undo()
		if ok:
			return m
		if aborted:
			return -1
	vcf_fail[key] = true
	return -1


# ------------------------------------------------------------------ alpha-beta
func _out_of_time() -> bool:
	if stop_flag or (node_limit > 0 and nodes > node_limit) or (deadline > 0 and Time.get_ticks_msec() > deadline):
		aborted = true
	return aborted


func _search(side: int, depth: int, alpha: int, beta: int, ply: int) -> int:
	nodes += 1
	if (nodes & 511) == 0 and _out_of_time():
		return 0
	var opp := 3 - side
	var my5 := cnt1[C_FIVE] if side == BLACK else cnt2[C_FIVE]
	if my5 > 0:
		return WIN - ply
	var their5 := cnt2[C_FIVE] if side == BLACK else cnt1[C_FIVE]
	if their5 >= 2:
		return -(WIN - ply - 1)
	if their5 == 0 and (cnt1[C_FLEX4] if side == BLACK else cnt2[C_FLEX4]) > 0:
		return WIN - ply - 2
	if history.size() >= N * N:
		return 0
	if (depth <= 0 and their5 == 0) or ply > 40:
		return evaluate(side)
	var tkey := hash
	var tmove := -1
	if tt.has(tkey):
		var e: PackedInt32Array = tt[tkey]
		tmove = e[3]
		if e[0] >= depth:
			var v := e[2]
			if e[1] == 0:
				return v
			if e[1] == 1 and v >= beta:
				return v
			if e[1] == 2 and v <= alpha:
				return v
	var width := 14 if depth >= 6 else (11 if depth >= 4 else 8)
	var moves := gen_moves(side, width)
	if tmove >= 0 and cells[tmove] == EMPTY:
		var at_i := moves.find(tmove)
		if at_i > 0:
			moves.remove_at(at_i)
			moves.insert(0, tmove)
		elif at_i < 0 and their5 == 0:
			moves.insert(0, tmove)
	var forced := their5 == 1
	var next_depth := depth if forced else depth - 1
	var a0 := alpha
	var best := -INF
	var best_move := -1
	var first := true
	for m in moves:
		play(m, side)
		var v: int
		if first:
			v = -_search(opp, next_depth, -beta, -alpha, ply + 1)
		else:
			v = -_search(opp, next_depth, -alpha - 1, -alpha, ply + 1)
			if v > alpha and v < beta and not aborted:
				v = -_search(opp, next_depth, -beta, -alpha, ply + 1)
		undo()
		if aborted:
			return 0
		first = false
		if v > best:
			best = v
			best_move = m
		if v > alpha:
			alpha = v
		if alpha >= beta:
			break
	if best_move >= 0:
		var flag := 0
		if best <= a0:
			flag = 2
		elif best >= beta:
			flag = 1
		tt[tkey] = PackedInt32Array([depth, flag, best, best_move])
	return best


## Best move for the side to move. Settings: {depth, time_ms, vcf, guard, noise}
## Returns {move: Vector2i, score: int, depth: int, nodes: int, reason: String}
func think(opts: Dictionary) -> Dictionary:
	var side := side_to_move()
	var opp := 3 - side
	var t0 := Time.get_ticks_msec()
	var time_ms := int(opts.get("time_ms", 1000))
	deadline = t0 + time_ms
	node_limit = int(opts.get("nodes", 0))
	aborted = false
	stop_flag = false
	nodes = 0
	if tt.size() > 300000:
		tt.clear()
	vcf_fail.clear()
	var res := {"score": 0, "depth": 0, "nodes": 0, "reason": ""}
	if history.is_empty():
		var c := N / 2
		res["move"] = Vector2i(c, c)
		res["reason"] = "opening"
		return res
	if history.size() == 1:
		# answer the first stone next to it, on the side facing the centre (direct/indirect opening)
		var f := cell_of(history[0])
		var opts2: Array[Vector2i] = []
		for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var c2: Vector2i = f + d
			if inside(c2) and (c2 - Vector2i(N / 2, N / 2)).length_squared() <= (f - Vector2i(N / 2, N / 2)).length_squared() + 2:
				opts2.append(c2)
		if not opts2.is_empty():
			res["move"] = opts2.pick_random()
			res["reason"] = "opening"
			return res
	# 1. immediate win / forced block / open four
	var forced := gen_moves(side, 2)
	if _cnt(side, C_FIVE) > 0 or _cnt(opp, C_FIVE) > 0 or _cnt(side, C_FLEX4) > 0:
		res["move"] = cell_of(forced[0])
		res["reason"] = "forced"
		res["score"] = WIN if _cnt(side, C_FIVE) + _cnt(side, C_FLEX4) > 0 and _cnt(opp, C_FIVE) == 0 else 0
		return res
	# 2. our own forced win by fours
	var vcf_depth := int(opts.get("vcf", 0))
	if vcf_depth > 0:
		deadline = t0 + time_ms / 3
		var w := vcf(side, vcf_depth)
		aborted = false
		deadline = t0 + time_ms
		if w >= 0:
			res["move"] = cell_of(w)
			res["reason"] = "vcf"
			res["score"] = WIN
			res["nodes"] = nodes
			return res
	# 3. iterative deepening alpha-beta
	var max_depth := int(opts.get("depth", 4))
	var root := gen_moves(side, 16)
	var guard := int(opts.get("guard", 0))
	if guard > 0 and root.size() > 1:
		root = _guard(root, side, guard, t0 + time_ms / 2)
		aborted = false
	var best := root[0]
	var best_score := -INF
	var scores := {}
	for depth in range(1, max_depth + 1):
		var alpha := -INF
		var iter_best := -1
		var iter_score := -INF
		for m in root:
			play(m, side)
			var v: int
			if iter_best < 0:
				v = -_search(opp, depth - 1, -INF, -alpha, 1)
			else:
				v = -_search(opp, depth - 1, -alpha - 1, -alpha, 1)
				if v > alpha and not aborted:
					v = -_search(opp, depth - 1, -INF, -alpha, 1)
			undo()
			if aborted:
				break
			scores[m] = v
			if v > iter_score:
				iter_score = v
				iter_best = m
			if v > alpha:
				alpha = v
		if aborted and iter_best < 0:
			break
		if iter_best >= 0 and (not aborted or iter_score > best_score):
			best = iter_best
			best_score = iter_score
			res["depth"] = depth
		if aborted or best_score >= WIN - 100 or best_score <= -WIN + 100:
			break
		# order root moves by this iteration's scores
		var arr := Array(root)
		arr.sort_custom(func(a, b): return scores.get(a, -INF) > scores.get(b, -INF))
		root = PackedInt32Array(arr)
	# 4. a little noise for the weaker levels: pick among near-equal moves
	var noise := int(opts.get("noise", 0))
	if history.size() < 5:
		noise = maxi(noise, 25)   # vary the opening a little
	if noise > 0 and best_score > -WIN + 100 and best_score < WIN - 100:
		var pool: Array[int] = []
		for m in scores:
			if scores[m] >= best_score - noise:
				pool.append(m)
		if pool.size() > 1:
			best = pool.pick_random()
	res["move"] = cell_of(best)
	res["score"] = best_score
	res["nodes"] = nodes
	res["reason"] = "search"
	return res


## Drop root moves after which the opponent has a forced win by fours (if any move survives).
func _guard(root: PackedInt32Array, side: int, vcf_depth: int, until: int) -> PackedInt32Array:
	var opp := 3 - side
	var safe := PackedInt32Array()
	var saved_deadline := deadline
	deadline = until
	for m in root:
		play(m, side)
		vcf_fail.clear()
		var threat_move := vcf(opp, vcf_depth)
		undo()
		if aborted:
			# no time to check the rest: keep them
			for r in root:
				if not safe.has(r) and r != m:
					safe.append(r)
			if safe.is_empty():
				safe.append(m)
			break
		if threat_move < 0:
			safe.append(m)
	deadline = saved_deadline
	vcf_fail.clear()
	if safe.is_empty():
		return root
	return safe


## Easy opponent: one-ply judgement with mistakes.
func think_easy(blunder: float) -> Dictionary:
	var side := side_to_move()
	var opp := 3 - side
	var res := {"score": 0, "depth": 1, "nodes": 0, "reason": "easy"}
	if history.is_empty():
		res["move"] = Vector2i(N / 2 + randi_range(-1, 1), N / 2 + randi_range(-1, 1))
		return res
	if _cnt(side, C_FIVE) > 0:
		res["move"] = cell_of(_find(side, C_FIVE))
		return res
	if _cnt(opp, C_FIVE) > 0 and randf() > blunder * 0.5:
		res["move"] = cell_of(_find(opp, C_FIVE))
		return res
	var moves := gen_moves(side, 6)
	if _cnt(opp, C_FIVE) > 0 or _cnt(opp, C_FLEX4) > 0:
		# gen_moves returned the forced set; sometimes ignore it
		if randf() < blunder:
			var p := PackedInt32Array()
			for q in BOARD:
				if cells[q] == EMPTY and near[q] > 0:
					p.append(q)
			moves = p
	var pick := moves[0]
	if moves.size() > 1 and randf() < blunder:
		pick = moves[randi() % mini(moves.size(), 4)]
	res["move"] = cell_of(pick)
	return res
