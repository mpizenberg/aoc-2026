app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day07.txt" as input : Str

part1 : List(Str) -> Try((I64, I64), _)
part1 = |lines| {
	# Instructions define equations for a set of points like:
	# - X is at 123,456       -> X   = (123, 456)
	# - Y is -2,+8 from X     -> Y-X = (-2, 8)
	# - Z is between X and Y  -> Z   = (X+Y)/2
	#
	# The goal is to find the location of the "SHOVEL".
	# Many lines in the input can be totally unrelated to the problem.
	# Every instruction is a linear equation `Σ coef·var = const`,
	# solved by Gaussian elimination (see `solve_for`).
	equations = lines.map_try(parse_line)?.map(to_lin)
	solve_for(equations, "SHOVEL")
}

part2 : List(Str) -> Try((I64, I64), _)
part2 = |lines| {
	# This time we are looking for the "X"
	equations = lines.map_try(parse_line)?.map(to_lin)
	solve_for(equations, "X")
}

## Gaussian elimination with integer coefficients.
##
## The system has more unknowns than equations, so we cannot solve everything.
## Instead we check whether `target` has a single value.
solve_for : List(Lin), Str -> Try((I64, I64), _)
solve_for = |equations, target| {
	# 1. Forward elimination. Each equation is reduced against the pivots found
	#    so far. If any variable is left, the first one becomes a new pivot, with
	#    this reduced equation as its row. So a pivot row never contains a
	#    variable that was pivoted before it.
	var $pivots = Dict.empty()
	for eq in equations {
		row = reduce(eq, $pivots)
		match row.terms.keys() {
			[v, ..] => {
				$pivots = $pivots.insert(v, row)
			}
			[] => {
				if row.const != (0, 0) {
					return Err(Inconsistent)
				}
			}
		}
	}

	# 2. Back substitution: remove every other pivot from the target's row.
	#    Pivots created after `target` never contain it, so it cannot come back.
	#    What is left is `target` and possibly free variables.
	target_row = $pivots.get(target) ? |_| Undetermined(target)
	row = reduce(target_row, $pivots.remove(target))

	# 3. If only the target is left, `k·target = const`.
	match row.terms.to_list() {
		[(_, k)] => {
			(cx, cy) = row.const
			if cx % k == 0 and cy % k == 0 {
				Ok((cx // k, cy // k))
			} else {
				Err(NotInteger(target))
			}
		}
		_ => Err(Undetermined(target))
	}
}

## Eliminate every pivot variable from `row`.
reduce : Lin, Dict(Str, Lin) -> Lin
reduce = |row, pivots| {
	match row.terms.keys().keep_if(|v| pivots.contains(v)) {
		[v, ..] => {
			match pivots.get(v) {
				Ok(pivot) => reduce(eliminate(row, pivot, v), pivots)
				Err(_) => row # unreachable: `v` is a key of `pivots`
			}
		}
		[] => row
	}
}

## Combine `row` and `pivot` so that `v` cancels out: `p·row − k·pivot`,
## where `p` and `k` are the coefficients of `v` in `pivot` and in `row`.
eliminate : Lin, Lin, Str -> Lin
eliminate = |row, pivot, v| {
	k = row.terms.get(v) ?? 0
	p = pivot.terms.get(v) ?? 0
	scaled = row.terms.map(|_, a| p * a)
	terms = pivot.terms
		.fold(scaled, |acc, w, a| acc.insert(w, (acc.get(w) ?? 0) - k * a))
		.keep_if(|(_, a)| a != 0)
	(rx, ry) = row.const
	(px, py) = pivot.const
	normalize({ terms, const: (p * rx - k * px, p * ry - k * py) })
}

## Divide a whole equation by the gcd of all its numbers, so they stay small.
normalize : Lin -> Lin
normalize = |eq| {
	(cx, cy) = eq.const
	g = eq.terms.fold(gcd(cx, cy), |acc, _, a| gcd(acc, a))
	if g <= 1 {
		eq
	} else {
		{ terms: eq.terms.map(|_, a| a // g), const: (cx // g, cy // g) }
	}
}

gcd : I64, I64 -> I64
gcd = |a, b| {
	if b == 0 {
		a.abs()
	} else {
		gcd(b, a % b)
	}
}

## `Σ coef·var = const`, applied to x and y independently.
Lin : { terms : Dict(Str, I64), const : (I64, I64) }

## Build a `Lin`, summing coefficients of repeated variables and dropping zeros.
lin : List((Str, I64)), (I64, I64) -> Lin
lin = |pairs, const| {
	terms = pairs
		.fold(Dict.empty(), |acc, (v, k)| acc.update(v, |old| Ok((old ?? 0) + k)))
		.keep_if(|(_, k)| k != 0)
	{ terms, const }
}

to_lin = |eq| match eq {
	# a = (x, y)
	Pos(a, x, y) => lin([(a, 1)], (x, y))
	# a - b = (x, y)
	Diff(a, b, x, y) => lin([(a, 1), (b, -1)], (x, y))
	# 2a - b - c = 0
	Middle(a, (b, c)) => lin([(a, 2), (b, -1), (c, -1)], (0, 0))
}

parse_line : Str -> Try(_, _)
parse_line = |line| match line {
	"${a} is at ${x},${y}" => Ok(Pos(a, I64.from_str(x)?, I64.from_str(y)?))
	"${a} is ${x},${y} from ${b}" => Ok(Diff(a, b, I64.from_str(x)?, I64.from_str(y)?))
	"${a} is between ${b} and ${c}" => Ok(Middle(a, (b, c)))
	_ => Err(ErrorParsing(line))
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	(x1, y1) = part1(lines)?
	echo!("Part 1: ${x1.to_str()},${y1.to_str()}\n")
	(x2, y2) = part2(lines)?
	echo!("Part 2: ${x2.to_str()},${y2.to_str()}\n")
	Ok({})
}

example =
	\\A is at 10606,13707
	\\B is +17,-161 from A
	\\C is -91,+60 from D
	\\E is at 10379,13888
	\\G is +0,-0 from H
	\\SHOVEL is between F and C
	\\F is at 9960,13817
	\\D is between E and B

expect part1(example.trim().split_on("\n")) == Ok((10185, 13797))
