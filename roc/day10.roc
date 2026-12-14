app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day10.txt" as input : Str

part1 : List(Str) -> Try(U64, _)
part1 = |lines| {
	# We have a terrain map, split in a few regions.
	# For each region, we must find the shortest solution moving robots (@) into shelters (S), one shelter each.
	regions = lines.split_on("").map(parse_region)
	costs = regions.map_try(min_total_distance)?
	Ok(costs.fold(1, U64.times))
}

part2 : List(Str) -> Try(U64, _)
part2 = |lines| {
	# This time all robots receive the same instructions and move simultaneously.
	# We search over group states: the positions of all robots at once.
	regions = lines.split_on("").map(parse_region)
	costs = regions.map_try(min_total_group_steps)?
	Ok(costs.fold(1, U64.times))
}

min_total_group_steps : Region -> Try(U64, _)
min_total_group_steps = |{ grid, robots, shelters }| {
	# All robots must be in shelters at the same time, and robots already in a shelter
	# keep following the group instructions. The distance map guides the A* search.
	to_shelter = bfs(grid, shelters, 0, Dict.empty())
	group_astar(grid, to_shelter, robots)
}

# A* search over group states, from the robots' start positions to all robots in shelters.
# `to_shelter` maps every walkable cell to its distance to the nearest shelter.
# The largest of these distances over all robots is a lower bound on the instructions left,
# since one instruction moves each robot at most one cell. States are explored in order of
# f = steps + lower bound, so states that can't beat the answer are never expanded.
group_astar : Map, Dict(Pos, U64), List(Pos) -> Try(U64, _)
group_astar = |grid, to_shelter, robots| {
	# Smallest known number of steps to reach each state (the list of robot positions).
	var $best = Dict.empty().insert(robots, 0)
	# One instruction changes the lower bound by at most 1, so f grows by 0, 1 or 2 per step.
	# That means three lists are enough for a priority queue: states with f = $f, $f + 1 and $f + 2.
	var $f = lower_bound(to_shelter, robots)?
	var $queue = { cur: [(0, robots)], next1: [], next2: [] }
	while $queue != { cur: [], next1: [], next2: [] } {
		match $queue.cur.last() {
			Err(_) => {
				# No state left with f = $f: move on to f + 1.
				$queue = { cur: $queue.next1, next1: $queue.next2, next2: [] }
				$f = $f + 1
			}
			Ok((steps, state)) => {
				$queue = { ..$queue, cur: $queue.cur.drop_last(1) }
				# Skip this entry if the state was reached in fewer steps since it was queued.
				if $best.get(state) == Ok(steps) {
					# f = steps + lower bound, so steps == f means the lower bound is 0: all robots are in shelters.
					if steps == $f {
						return Ok(steps)
					}
					for dir in [Up, Right, Down, Left] {
						child = state.map(|pos| move(grid, pos, dir))
						# Can't fail: robots never leave their pocket, and every pocket cell has a distance.
						h = lower_bound(to_shelter, child)?
						child_steps = steps + 1
						if child_steps < ($best.get(child) ?? U64.highest) {
							$best = $best.insert(child, child_steps)
							# The child's f is $f, $f + 1 or $f + 2 (never below $f, since the lower bound is consistent).
							$queue = push($queue, child_steps + h - $f, (child_steps, child))
						}
					}
				}
			}
		}
	}
	Err(NoAssignment)
}

# Queue an item `offset` (0, 1 or 2) above the current f.
push = |queue, offset, item| match offset {
	0 => { ..queue, cur: queue.cur.append(item) }
	1 => { ..queue, next1: queue.next1.append(item) }
	_ => { ..queue, next2: queue.next2.append(item) }
}

# Largest distance from any robot to its nearest shelter, or Err if some robot can't reach any shelter.
lower_bound : Dict(Pos, U64), List(Pos) -> Try(U64, _)
lower_bound = |to_shelter, robots| {
	robots.map_try(|pos| to_shelter.get(pos))?.max()
}

# Where a robot at `pos` ends up after one instruction: it stays in place if blocked.
move : Map, Pos, [Up, Right, Down, Left] -> Pos
move = |grid, (r, c), dir| {
	# At row or column 0, minus_saturated keeps the robot in place instead of underflowing.
	(tr, tc) = match dir {
		Up => (r.minus_saturated(1), c)
		Right => (r, c + 1)
		Down => (r + 1, c)
		Left => (r, c.minus_saturated(1))
	}
	match grid.get(tr, tc) {
		Ok(Crystal) | Err(_) => (r, c)
		Ok(_) => (tr, tc)
	}
}

# Smallest total distance to move every robot into its own shelter.
# Each robot can only reach one shelter (one robot and one shelter per pocket),
# so the assignment is forced: sum each robot's distance to its nearest shelter.
min_total_distance : Region -> Try(U64, _)
min_total_distance = |{ grid, robots, shelters }| {
	to_shelter = bfs(grid, shelters, 0, Dict.empty())
	total = robots.map_try(|pos| to_shelter.get(pos))?.fold(0, U64.plus)
	Ok(total)
}

# Breadth-first search from `frontier`, whose cells are at distance `d`.
# The frontier cells must be distinct and not in `acc` yet.
# Returns the distance of every reachable non-crystal cell, merged into `acc`.
bfs : Map, List(Pos), U64, Dict(Pos, U64) -> Dict(Pos, U64)
bfs = |grid, frontier, d, acc| {
	if frontier.is_empty() {
		acc
	} else {
		dists = frontier.fold(acc, |ds, pos| ds.insert(pos, d))
		# Keep only unseen cells, without duplicates, so the next frontier can be inserted as-is.
		next = frontier.join_map(|pos| neighbors(grid, pos)).keep_if(|n| !dists.contains(n))
		bfs(grid, Set.from_list(next).to_list(), d + 1, dists)
	}
}

# Cells a robot at `pos` can step to. A blocked move leaves it at `pos`, so those are dropped.
neighbors : Map, Pos -> List(Pos)
neighbors = |grid, pos| [Up, Right, Down, Left].map(|dir| move(grid, pos, dir)).keep_if(|n| n != pos)

# Robots and shelters are taken out of the grid, so its cells only say whether they're walkable.
Map : Grid([Path, Crystal])

Region : { grid : Map, robots : List(Pos), shelters : List(Pos) }

Pos : (U64, U64)

parse_region : List(Str) -> Region
parse_region = |lines| {
	chars = Grid.from_rows(lines.map(Str.to_utf8))
	{ robots, shelters } = chars.fold_with_index(
		{ robots: [], shelters: [] },
		|acc, char, r, c| match char {
			'@' => { ..acc, robots: acc.robots.append((r, c)) }
			'S' => { ..acc, shelters: acc.shelters.append((r, c)) }
			_ => acc
		},
	)
	grid = chars.map(|char| if (char == '#') Crystal else Path)
	{ grid, robots, shelters }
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

	map : Grid(a), (a -> b) -> Grid(b)
	map = |{ rows, height, width }, f| { rows: rows.map(|row| row.map(f)), height, width }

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
region1 =
	\\###################
	\\#@#...#@....#@....#
	\\#.#.#.#.###.#.#####
	\\#...#.#.#.#.#.#...#
	\\#.#####.#.#.#.#.#.#
	\\#....S#...#S#...#S#
	\\###################

region2 =
	\\#########################
	\\#@..#.#@....#@..#.#@....#
	\\#.###.#.#####.#.#.#####.#
	\\#.....#.#...#.#.#.#.#...#
	\\#####.#.#.###.###.#.#.###
	\\#....S#....S#....S#....S#
	\\#########################

region3 =
	\\#########################
	\\#@..#...#@....#.#@......#
	\\#.#.#.#.#.#####.#.#.#####
	\\#.#...#.#.#.....#.#.....#
	\\#.#######.#.###.#.#####.#
	\\#...#...#.#...#.#.#...#.#
	\\#.#.#.###.###.#.#.###.#.#
	\\#.#....S#.....#S#...#..S#
	\\#########################

# Part 1
expect part1(region1.trim().split_on("\n")) == Ok(28)
expect part1(region2.trim().split_on("\n")) == Ok(36)
expect part1(region3.trim().split_on("\n")) == Ok(48)
expect part1("${region1}\n\n${region2}\n\n${region3}".split_on("\n")) == Ok(48384)

# Part 2
expect part2(region1.trim().split_on("\n")) == Ok(21)
expect part2(region2.trim().split_on("\n")) == Ok(16)
expect part2(region3.trim().split_on("\n")) == Ok(34)
