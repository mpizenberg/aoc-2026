app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day11.txt" as input : Str

part1 : List(Str), Str -> Try(I64, _)
part1 = |lines, init| {
	# Parse a program containing additions, substractions, and if conditions.
	lines.fold_try(
		I64.from_str(init)?,
		|acc, line| match line {
			"acc = ${expr} if ${cond}" => {
				e = parse_expr(expr)?
				c = parse_condition(cond)?
				Ok(if (c.holds(acc)) e.apply(acc) else acc)
			}
			"acc = ${expr}" => Ok(parse_expr(expr)?.apply(acc))
			_ => Err(UnrecognizedInstruction(line))
		},
	)
}

# An assignment's right-hand side: acc + c, or c - acc.
# acc - c is stored as Add(-c).
Expr := [Add(I64), SubFrom(I64)].{
	apply : Expr, I64 -> I64
	apply = |expr, acc| match expr {
		Add(c) => acc + c
		SubFrom(c) => c - acc
	}

	# All the values that `apply` sends into the range.
	undo_range : Expr, Interval -> Interval
	undo_range = |expr, range| match expr {
		Add(c) => range.shift(-c)
		SubFrom(c) => range.reflect(c)
	}
}

parse_expr : Str -> Try(Expr, _)
parse_expr = |expr| match expr {
	"acc + ${x}" | "${x} + acc" => I64.from_str(x).map_ok(|c| Add(c))
	"acc - ${x}" => I64.from_str(x).map_ok(|c| Add(-c))
	"${x} - acc" => I64.from_str(x).map_ok(|c| SubFrom(c))
	_ => Err(UnrecognizedExpression(expr))
}

# A condition: acc < t, or acc > t.
Cond := [Below(I64), Above(I64)].{
	holds : Cond, I64 -> Bool
	holds = |cond, acc| match cond {
		Below(t) => acc < t
		Above(t) => acc > t
	}

	# Split a range into the values where the condition holds, and those where it fails.
	split : Cond, Interval -> { holds : Interval, fails : Interval }
	split = |cond, range| match cond {
		Below(t) => {
			(below, rest) = range.split_at(t)
			{ holds: below, fails: rest }
		}
		Above(t) => {
			(rest, above) = range.split_at(t + 1)
			{ holds: above, fails: rest }
		}
	}
}

parse_condition : Str -> Try(Cond, _)
parse_condition = |cond| match cond {
	"acc < ${thresh}" => I64.from_str(thresh).map_ok(|t| Below(t))
	"acc > ${thresh}" => I64.from_str(thresh).map_ok(|t| Above(t))
	_ => Err(UnrecognizedCondition(cond))
}

Interval :: (I64, I64).{
	# Create a range. Empty if low >= high
	# The high bound is exlusive: [low, high)
	from : I64, I64 -> Interval
	# All empty ranges are stored as (0, 0), so is_eq can just compare bounds.
	from = |low, high| if (low < high) Interval.(low, high) else Interval.(0, 0)

	# Every value x becomes x + c.
	shift : Interval, I64 -> Interval
	shift = |Interval.(low, high), c| Interval.from(low + c, high + c)

	# Every value x becomes c - x. The last value (high - 1) becomes the new low bound.
	reflect : Interval, I64 -> Interval
	reflect = |Interval.(low, high), c| Interval.from(c - (high - 1), c - low + 1)

	# Drop empty ranges, sort by low bound, and fuse ranges that overlap or touch.
	merge : List(Interval) -> List(Interval)
	merge = |ranges| {
		ranges
			.keep_if(|r| r.size() > 0)
			.sort_by(|Interval.(low, _)| low)
			.fold(
				[],
				|merged, Interval.(low, high)| match merged.last() {
					Ok(Interval.(prev_low, prev_high)) if low <= prev_high =>
						merged.drop_last(1).append(Interval.(prev_low, prev_high.max(high)))
					_ => merged.append(Interval.(low, high))
				},
			)
	}

	# Cut a range at t: the values < t, and the values >= t. Either part may be empty.
	split_at : Interval, I64 -> (Interval, Interval)
	split_at = |Interval.(low, high), t| (Interval.from(low, high.min(t)), Interval.from(low.max(t), high))

	size : Interval -> U64
	size = |Interval.(low, high)| (high - low).to_u64_wrap()

	# Opaque types don't get `==` for free.
	is_eq : Interval, Interval -> Bool
	is_eq = |Interval.(a, b), Interval.(c, d)| a == c and b == d
}

part2 : List(Str), Str -> Try(U64, _)
part2 = |lines, final| {
	# This time we need to find all potential initialisation values that could give the provided final value.
	# Basically rewind the program from the end, on ranges of values instead of single values.
	# For an "if" line, the values before it are the ones that went through the assignment
	# (and passed the condition), plus the ones that skipped it (and failed the condition).
	target = I64.from_str(final)?
	inverse : Try(List(Interval), _)
	inverse = lines.rev().fold_try(
		[Interval.from(target, target + 1)],
		|ranges, line| match line {
			"acc = ${expr} if ${cond}" => {
				e = parse_expr(expr)?
				c = parse_condition(cond)?
				ranges
					.join_map(|r| [c.split(e.undo_range(r)).holds, c.split(r).fails])
					|> Interval.merge
					|> Ok
			}
			"acc = ${expr}" => {
				e = parse_expr(expr)?
				Ok(ranges.map(|r| e.undo_range(r)))
			}
			_ => Err(UnrecognizedInstruction(line))
		},
	)
	Ok(inverse?.fold(0, |total, r| total + r.size()))
}

main! = |args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines, args.get(0)?)?.to_str()}\n")
	echo!("Part 2: ${part2(lines, args.get(0)?)?.to_str()}\n")
	Ok({})
}

example =
	\\acc = acc + 48 if acc < 460
	\\acc = 1538 - acc
	\\acc = 2109 - acc if acc > 1055
	\\acc = acc + 513
	\\acc = acc + -8 if acc > 1554
	\\acc = 3937 - acc
	\\acc = 4773 - acc if acc > 2385
	\\acc = acc + 1 if acc > 2380
	\\acc = 4765 - acc if acc < 2382
	\\acc = acc + -1 if acc < 2384
	\\acc = 4769 - acc if acc < 2385
	\\acc = acc + -359

# Part 1
expect part1(example.trim().split_on("\n"), "2026") == Ok(3545)

# Part 2
expect part1(example.trim().split_on("\n"), "412") == Ok(2026)
expect part2(example.trim().split_on("\n"), "2026") == Ok(40)
