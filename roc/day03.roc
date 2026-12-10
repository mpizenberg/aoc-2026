app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day03.txt" as input : Str
import IterX

part1 = |lines| {
	# Find the number of square positions in a grid, with '#' symbols in the 4 square corners.
	# Remark that a grid of size N has (0, 1, 5, 14, ...) = (N-1)² + ... + 1² square positions.
	# That is (N-1)*(N)*(2N-1)/6 positions, which is an order of N³, so a brute force is not advisable.
	# And only some of these have a '#' in the map at its 4 corners.
	#
	# I haven’t found yet of a way to reduce the problem size,
	# except maybe the obvious on to try and count the invalid squares instead of the valid ones,
	# if the map is full of trees.
	# But it is more code complexity (2 paths), and it seems my data is quite sparse in trees.
	#
	# So the brute force solution XD:
	# We can count tree squares based on their top-left corner position + size: (row, column, size)
	grid = bool_grid(lines)
	var $count = 0
	for ((r, c), has_tree) in grid {
		if has_tree {
			# Check the other 3 corners of all available square sizes
			max_width = grid.width - c
			max_height = grid.height - r
			max_size = max_width.min(max_height)
			for size in 2..=max_size {
				top_right = grid.get(r, c + size - 1)?
				bot_right = grid.get(r + size - 1, c + size - 1)?
				bot_left = grid.get(r + size - 1, c)?
				if top_right and bot_right and bot_left {
					$count = $count + 1
				}
			}
		}
	}
	Ok($count)
}

part2 = |lines| {
	# This time, the squares can be rotated in the grid.
	# There is no "top-left" reference corner anymore.
	# However we can still say that there is always one left-most corner A.
	# The second corner can be in ranges (0..=rA, cA..<width)
	# For a given delta (d1, d2), the other 3 corners are in positions:
	#  - B: (rA - d1     , cA + d2)
	#  - C: (rA - d1 + d2, cA + d2 + d1)
	#  - D: (rA + d2     , cA + d1)
	grid = bool_grid(lines)
	var $count = 0.U64
	for ((rA, cA), has_tree) in grid {
		if has_tree {
			# Check the other 3 corners of all available rotated squares
			for (rB, cB) in IterX.product((0..=rA).iter(), ((cA + 1)..<grid.width).iter()) {
				if grid.get(rB, cB) ?? False {
					d1 = rA - rB
					d2 = cB - cA
					(rC, cC) = (rB + d2, cB + d1)
					(rD, cD) = (rA + d2, cA + d1)
					$count = if ((grid.get(rC, cC) ?? False) and (grid.get(rD, cD) ?? False)) $count + 1 else $count
				}
			}
		}
	}
	Ok($count)
}

bool_grid : List(Str) -> Grid(Bool)
bool_grid = |lines| {
	lines.fold([], |grid, line| grid.append(line.to_utf8().map(|c| c == '#')))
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

	iter : Grid(a) -> Iter(((U64, U64), a))
	iter = |{ height, width, rows }| {
		values_iter = rows.fold([].iter(), |acc, row| acc.concat(row.iter()))
		coord_iter = IterX.product((0..<height).iter(), (0..<width).iter())
		IterX.zip(coord_iter, values_iter)
	}
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines)?.to_str()}\n")
	echo!("Part 2: ${part2(lines)?.to_str()}\n")
	Ok({})
}

# Contains 1 square of '#'
square1 =
	\\#.###
	\\.##.#
	\\##.##
	\\.#.#.
	\\.##.#

# Contains 2 squares of '#'
square2 =
	\\#..#
	\\.##.
	\\.##.
	\\#..#

# Contains 5 squares of '#'
square5 =
	\\#.#.#
	\\.....
	\\#.#.#
	\\.....
	\\#.#.#

# Contains 30 squares of '#'
square30 =
	\\#####
	\\#####
	\\#####
	\\#####
	\\#####

expect part1(square1.trim().split_on("\n")) == Ok(1)
expect part1(square2.trim().split_on("\n")) == Ok(2)
expect part1(square5.trim().split_on("\n")) == Ok(5)
expect part1(square30.trim().split_on("\n")) == Ok(30)

# Contains 1 rotated square
rotated1 =
	\\.#...
	\\....#
	\\.....
	\\#....
	\\...#.

# Contains 6 rotated squares
rotated6 =
	\\..#....
	\\....#..
	\\.#....#
	\\...#...
	\\#....#.
	\\..#....
	\\....#..

# Contains 5 rotated squares
rotated5 =
	\\#.###
	\\.##.#
	\\##.##
	\\.#.#.
	\\.##.#

# Contains 196 rotated squares
rotated196 =
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######
	\\#######

expect part2(rotated1.trim().split_on("\n")) == Ok(1)
expect part2(rotated6.trim().split_on("\n")) == Ok(6)
expect part2(rotated5.trim().split_on("\n")) == Ok(5)
expect part2(rotated196.trim().split_on("\n")) == Ok(196)
