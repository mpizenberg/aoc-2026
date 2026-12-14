app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day09.txt" as input : Str
import IterX
import SetX

part1 : List(Str) -> Try(U64, _)
part1 = |lines| {
	# We have a grid of symbols that are either unknown, a blocker, or a wire connecting 2 directions.
	# We must try to fill the grid, replacing the unknowns by one of the 6 types of wires.
	# Once partially filled as much as possible, the final score is the sum of points for the grid,
	# where each symbol at a given location gives those points:
	# points(symbol) * points(i,j)
	# points(i,j) = 1 + i + 1000*j
	#
	# | gives 2 points
	# - gives 3 points
	# F gives 5 points
	# 7 gives 7 points
	# L gives 11 points
	# J gives 13 points
	Ok(score(simplify(parse_board(lines), LocalRules)))
}

part2 : List(Str) -> Try(U64, _)
part2 = |lines| {
	# This time, to completely fill the board, we add the knowledge that it must become
	# a closed circuit with a single wire passing through all the unknown traces.
	# There must not be any crossing.
	grid = simplify(parse_board(lines), SingleCircuit)
	fully_solved = grid.fold_with_index(
		True,
		|ok, trace, _r, _c| match trace {
			Unknown(_) => False
			_ => ok
		},
	)
	if fully_solved Ok(score(grid)) else Err(NotFullySolved)
}

## Sum of the points of every wire: points(symbol) * points(i,j).
## Reading (i, j) as (row, column). Unknowns and obstructions give no points.
score : Grid(Trace) -> U64
score = |grid| {
	grid.fold_with_index(
		0,
		|acc, trace, r, c| match trace {
			Wire(w) => acc + w.points() * (1 + r + 1000 * c)
			_ => acc
		},
	)
}

## Fill in as many unknowns as possible, from the constraints of their neighbors.
## With `SingleCircuit`, also use that the result must be one closed circuit (part 2).
simplify : Grid(Trace), [LocalRules, SingleCircuit] -> Grid(Trace)
simplify = |board, rules| {
	var $grid = board

	# Wire segments, and the number of cells the final circuit must go through.
	total_len = board.fold_with_index(
		0,
		|n, trace, _, _| match trace {
			Obstruction => n
			_ => n + 1
		},
	)
	var $ends = board.fold_with_index(
		Dict.empty(),
		|ends, trace, r, c| match trace {
			Wire(_) => join(ends, board, (r, c)).ends
			_ => ends
		},
	)
	if rules == SingleCircuit {
		for (a, { other, len }) in $ends.to_list() {
			{ grid: $grid, changed: _ } = forbid_closing($grid, a, other, len, total_len)
		}
	}

	# Start with every unknown in the queue. Each time a cell changes, its neighbors are queued again.
	# A popped unknown becomes a Wire if only 2 directions are possible, or if 2 are forced.
	# Otherwise its potential is updated if it narrowed.
	var $queue = board.fold_with_index(
		Set.empty(),
		|q, trace, r, c| match trace {
			Unknown(_) => q.insert((r, c))
			_ => q
		},
	)
	while !$queue.is_empty() {
		((r, c), $queue) = SetX.pop($queue) ?? crash "unreachable: the queue is not empty"
		match $grid.get(r, c) {
			Ok(Unknown(old_p)) => {
				new_p = potential($grid, r, c)
				# Decided if only 2 directions are possible, or if 2 are forced.
				match Wire.from_potential(new_p).on_err(|_| Wire.from_potential(forced($grid, r, c))) {
					Ok(w) => {
						$grid = $grid.set(r, c, Wire(w)) ?? crash "unreachable: (r, c) comes from the grid itself"
						$queue = $queue.union(Set.from_list($grid.neighbors(r, c)))
						if rules == SingleCircuit {
							# The segment grew: its 2 loose ends must not meet before the circuit is complete.
							{ ends: $ends, a, b, len } = join($ends, $grid, (r, c))
							{ grid: $grid, changed } = forbid_closing($grid, a, b, len, total_len)
							$queue = $queue.union(Set.from_list(changed))
						}
					}
					_ => {
						if new_p != old_p {
							$grid = $grid.set(r, c, Unknown(new_p)) ?? crash "unreachable: (r, c) comes from the grid itself"
							$queue = $queue.union(Set.from_list($grid.neighbors(r, c)))
						}
					}
				}
			}
			_ => {}
		}
	}
	$grid
}

## Wire segments: each end cell of a segment maps to the cell at its other end, and to the segment length.
## A wire connected to nothing is a segment of length 1, and its own other end.
Ends : Dict((U64, U64), { other : (U64, U64), len : U64 })

## Positions the wire at (r, c) points to.
wire_targets : (U64, U64), Wire -> List((U64, U64))
wire_targets = |(r, c), w| {
	d = w.directions()
	var $ts = []
	if d.up and r > 0 {
		$ts = $ts.append((r - 1, c))
	}
	if d.right {
		$ts = $ts.append((r, c + 1))
	}
	if d.down {
		$ts = $ts.append((r + 1, c))
	}
	if d.left and c > 0 {
		$ts = $ts.append((r, c - 1))
	}
	$ts
}

## Is there a wire at `from` that points at `to`?
points_at : Grid(Trace), (U64, U64), (U64, U64) -> Bool
points_at = |grid, (r, c), to| match grid.get(r, c) {
	Ok(Wire(w)) => wire_targets((r, c), w).contains(to)
	_ => False
}

## Add the wire at `x` (already in the grid) to the segments, joining the ones it connects to.
## Returns the 2 ends `a` and `b` of its segment and the segment length.
## If it closes a loop, the loop has no ends left and `a` and `b` are both `x`.
join : Ends, Grid(Trace), (U64, U64) -> { ends : Ends, a : (U64, U64), b : (U64, U64), len : U64 }
join = |ends, grid, x| {
	(r, c) = x
	w = match grid.get(r, c) {
		Ok(Wire(found)) => found
		_ => crash "join: no wire at this position"
	}
	# Neighbor segment ends this wire connects to. Wires not yet in `ends` are joined when added later.
	connected = wire_targets(x, w).keep_if(|n| ends.contains(n) and points_at(grid, n, x))
	match connected {
		[] => { ends: ends.insert(x, { other: x, len: 1 }), a: x, b: x, len: 1 }
		[n] => {
			e = ends.get(n) ?? crash "unreachable: n is in ends"
			len = e.len + 1
			{
				ends: ends.remove(n).insert(e.other, { other: x, len }).insert(x, { other: e.other, len }),
				a: e.other,
				b: x,
				len,
			}
		}
		[n1, n2] => {
			e1 = ends.get(n1) ?? crash "unreachable: n1 is in ends"
			e2 = ends.get(n2) ?? crash "unreachable: n2 is in ends"
			len = e1.len + e2.len + 1
			if e1.other == n2 {
				{ ends: ends.remove(n1).remove(n2), a: x, b: x, len }
			} else {
				{
					ends: ends.remove(n1).remove(n2).insert(e1.other, { other: e2.other, len }).insert(e2.other, { other: e1.other, len }),
					a: e1.other,
					b: e2.other,
					len,
				}
			}
		}
		_ => crash "unreachable: a wire has 2 directions"
	}
}

## The cell that the segment end `e` points to, and is not connected to yet.
loose_target : Grid(Trace), (U64, U64) -> Try((U64, U64), [NotFound])
loose_target = |grid, (r, c)| match grid.get(r, c) {
	Ok(Wire(w)) => wire_targets((r, c), w).find_first(|t| !points_at(grid, t, (r, c)))
	_ => Err(NotFound)
}

## Remove from `p` the direction going from `from` to its neighbor `to`.
cut : Potential, (U64, U64), (U64, U64) -> Potential
cut = |p, (fr, fc), (tr, tc)| {
	if tr + 1 == fr and tc == fc {
		{ ..p, up: False }
	} else if tr == fr and tc == fc + 1 {
		{ ..p, right: False }
	} else if tr == fr + 1 and tc == fc {
		{ ..p, down: False }
	} else if tr == fr and tc + 1 == fc {
		{ ..p, left: False }
	} else {
		p
	}
}

## The segment with ends `a` and `b` would become a closed loop if the 2 unknown cells
## its ends point to were linked. That is only allowed if the loop goes through all `total` cells.
## Returns the cells whose potential changed.
forbid_closing : Grid(Trace), (U64, U64), (U64, U64), U64, U64 -> { grid : Grid(Trace), changed : List((U64, U64)) }
forbid_closing = |grid, a, b, len, total| {
	unchanged = { grid, changed: [] }
	if a == b or len + 2 >= total {
		unchanged
	} else {
		match (loose_target(grid, a), loose_target(grid, b)) {
			(Ok(ta), Ok(tb)) => {
				(ra, ca) = ta
				(rb, cb) = tb
				match (grid.get(ra, ca), grid.get(rb, cb)) {
					(Ok(Unknown(pa)), Ok(Unknown(pb))) => {
						new_pa = cut(pa, ta, tb)
						new_pb = cut(pb, tb, ta)
						if new_pa == pa and new_pb == pb {
							unchanged
						} else {
							g1 = grid.set(ra, ca, Unknown(new_pa)) ?? crash "unreachable: ta is in the grid"
							g2 = g1.set(rb, cb, Unknown(new_pb)) ?? crash "unreachable: tb is in the grid"
							{ grid: g2, changed: [ta, tb] }
						}
					}
					_ => unchanged
				}
			}
			_ => unchanged
		}
	}
}

Wire := [UpRight, UpDown, UpLeft, LeftRight, LeftDown, DownRight].{
	# The wire going exactly in the 2 open directions of the potential.
	from_potential : Potential -> Try(Wire, [NotTwoDirections])
	from_potential = |p| match (p.up, p.right, p.down, p.left) {
		(True, True, False, False) => Ok(UpRight)
		(True, False, True, False) => Ok(UpDown)
		(True, False, False, True) => Ok(UpLeft)
		(False, True, False, True) => Ok(LeftRight)
		(False, False, True, True) => Ok(LeftDown)
		(False, True, True, False) => Ok(DownRight)
		_ => Err(NotTwoDirections)
	}

	points : Wire -> U64
	points = |wire| match wire {
		UpDown => 2
		LeftRight => 3
		DownRight => 5
		LeftDown => 7
		UpRight => 11
		UpLeft => 13
	}

	# The 2 directions the wire goes to. Inverse of `from_potential`.
	directions : Wire -> Potential
	directions = |wire| match wire {
		UpRight => { up: True, right: True, down: False, left: False }
		UpDown => { up: True, right: False, down: True, left: False }
		UpLeft => { up: True, right: False, down: False, left: True }
		LeftRight => { up: False, right: True, down: False, left: True }
		LeftDown => { up: False, right: False, down: True, left: True }
		DownRight => { up: False, right: True, down: True, left: False }
	}
}

Trace := [Unknown(Potential), Obstruction, Wire(Wire)].{
	from_char : U8 -> Trace
	from_char = |c| match c {
		'#' => Obstruction
		'L' => Wire(UpRight)
		'|' => Wire(UpDown)
		'J' => Wire(UpLeft)
		'-' => Wire(LeftRight)
		'7' => Wire(LeftDown)
		'F' => Wire(DownRight)
		_ => Unknown({ up: True, right: True, down: True, left: True })
	}

	# Inverse of `from_char`, so a parsed board prints back the same.
	to_str : Trace -> Str
	to_str = |trace| match trace {
		Unknown(_) => "."
		Obstruction => "#"
		Wire(UpRight) => "L"
		Wire(UpDown) => "|"
		Wire(UpLeft) => "J"
		Wire(LeftRight) => "-"
		Wire(LeftDown) => "7"
		Wire(DownRight) => "F"
	}
}

## Potential connections for an unknown trace, depending of its neighbors
Potential : { up : Bool, right : Bool, down : Bool, left : Bool }

potential : Grid(Trace), U64, U64 -> Potential
potential = |grid, r, c| {
	# Could the neighbor connect back to us? `Err` means outside the grid, so a wall.
	# `back` picks the neighbor's direction that points at us.
	open = |neighbor, back| match neighbor {
		Ok(Unknown(p)) => back(p)
		Ok(Wire(w)) => back(w.directions())
		_ => False
	}
	{
		up: r > 0 and open(grid.get(r - 1, c), |p| p.down),
		right: open(grid.get(r, c + 1), |p| p.left),
		down: open(grid.get(r + 1, c), |p| p.up),
		left: c > 0 and open(grid.get(r, c - 1), |p| p.right),
	}
}

## Directions where a neighbor wire points at us, so we must connect there.
forced : Grid(Trace), U64, U64 -> Potential
forced = |grid, r, c| {
	points_at_us = |neighbor, back| match neighbor {
		Ok(Wire(w)) => back(w.directions())
		_ => False
	}
	{
		up: r > 0 and points_at_us(grid.get(r - 1, c), |p| p.down),
		right: points_at_us(grid.get(r, c + 1), |p| p.left),
		down: points_at_us(grid.get(r + 1, c), |p| p.up),
		left: c > 0 and points_at_us(grid.get(r, c - 1), |p| p.right),
	}
}

parse_board : List(Str) -> Grid(Trace)
parse_board = |lines| {
	lines.fold([], |grid, line| grid.append(line.to_utf8().map(Trace.from_char)))
		|> Grid.from_rows
}

Grid(a) := { rows : List(List(a)), height : U64, width : U64 }.{

	from_rows : List(List(a)) -> Grid(a)
	from_rows = |rows| {
		rows,
		height: rows.len(),
		width: {
			all_columns_lengths = rows.map(List.len)
			match rows.get(0) {
				Err(_) => 0
				Ok(row1) => {
					col_count = row1.len()
					expect all_columns_lengths.all(|l| l == col_count)
					col_count
				}
			}
		},
	}

	get : Grid(a), U64, U64 -> Try(a, _)
	get = |{ rows, .. }, r, c| rows.get(r)?.get(c)

	set : Grid(a), U64, U64, a -> Try(Grid(a), [OutOfBounds])
	set = |{ rows, height, width }, r, c, x| {
		row = rows.get(r)?
		Ok({ rows: rows.set(r, row.set(c, x)?)?, height, width })
	}

	# Positions of the up, right, down and left neighbors that are inside the grid.
	neighbors : Grid(a), U64, U64 -> List((U64, U64))
	neighbors = |{ height, width, .. }, r, c| {
		var $ns = []
		if r > 0 {
			$ns = $ns.append((r - 1, c))
		}
		if c + 1 < width {
			$ns = $ns.append((r, c + 1))
		}
		if r + 1 < height {
			$ns = $ns.append((r + 1, c))
		}
		if c > 0 {
			$ns = $ns.append((r, c - 1))
		}
		$ns
	}

	iter : Grid(a) -> Iter(((U64, U64), a))
	iter = |grid| IterX.enumerate_2d(grid.rows)

	map : Grid(a), (a -> b) -> Grid(b)
	map = |{ rows, height, width }, f| { rows: rows.map(|row| row.map(f)), height, width }

	# One line per row, each cell drawn by `f`. No trailing newline.
	to_str_with : Grid(a), (a -> Str) -> Str
	to_str_with = |{ rows, .. }, f| Str.join_with(rows.map(|row| Str.join_with(row.map(f), "")), "\n")

	map_with_index : Grid(a), (a, U64, U64 -> b) -> Grid(b)
	map_with_index = |{ rows, height, width }, f| {
		rows: rows.map_with_index(|row, r| row.map_with_index(|x, c| f(x, r, c))),
		height,
		width,
	}

	fold_with_index : Grid(a), state, (state, a, U64, U64 -> state) -> state
	fold_with_index = |{ rows, .. }, init, f| {
		rows.fold_with_index(init, |acc, row, r| row.fold_with_index(acc, |acc2, x, c| f(acc2, x, r, c)))
	}
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines)?.to_str()}\n")
	echo!("Part 2: ${part2(lines)?.to_str()}\n")
	Ok({})
}

# Examples
board1_start =
	\\...#..
	\\......
	\\F...F.
	\\L..7..
	\\......
	\\...#..

board1_partial =
	\\F-7#F7
	\\L.....
	\\F..JF.
	\\L..7..
	\\F.....
	\\L-J#LJ

board1_full =
	\\F-7#F7
	\\L7|FJ|
	\\FJLJFJ
	\\L7F7L7
	\\FJ|L7|
	\\L-J#LJ

# Already solved, no unknown
board2 =
	\\F-7
	\\|#|
	\\L-J

board3_start =
	\\..........
	\\.|.F..|...
	\\..|....-..
	\\...L.F-..J
	\\L...#...-.
	\\.....-...|
	\\..7#L..|..
	\\|.........
	\\..||..-.-.
	\\..........

board3_partial =
	\\F7F-.....7
	\\|||F..|L..
	\\..||FJL-..
	\\...LJF-..J
	\\L..7#L..-7
	\\F..JF-.F7|
	\\|F7#L..|||
	\\|||F...JLJ
	\\||||..---7
	\\LJLJL----J

board3_full =
	\\F7F-7F7F-7
	\\|||FJ||L7|
	\\||||FJL-J|
	\\|LJLJF---J
	\\L--7#L---7
	\\F--JF-7F7|
	\\|F7#L7||||
	\\|||F7|LJLJ
	\\|||||L---7
	\\LJLJL----J

# Part 1
expect simplify(parse_board(board1_start.trim().split_on("\n")), LocalRules).to_str_with(Trace.to_str) == board1_partial.trim()
expect part1(board1_start.trim().split_on("\n")) == Ok(290521)
expect part1(board2.trim().split_on("\n")) == Ok(50104)
expect simplify(parse_board(board3_start.trim().split_on("\n")), LocalRules).to_str_with(Trace.to_str) == board3_partial.trim()
expect part1(board3_start.trim().split_on("\n")) == Ok(1853455)

# Part 2
expect simplify(parse_board(board1_start.trim().split_on("\n")), SingleCircuit).to_str_with(Trace.to_str) == board1_full.trim()
expect simplify(parse_board(board3_start.trim().split_on("\n")), SingleCircuit).to_str_with(Trace.to_str) == board3_full.trim()
expect part2(board1_start.trim().split_on("\n")) == Ok(662985)
expect part2(board3_start.trim().split_on("\n")) == Ok(2663193)
