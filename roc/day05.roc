app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day05.txt" as input : Str

part1 : Str -> Try(I64, _)
part1 = |line| {
	# List result combinations of all at most 3 buttons pressed.
	available_ops = line.split_on(" ").map(to_op)
	var $seen = Set.single(0.I64)
	var $unexplored = Set.single(0.I64)
	for _ in 0..<3 {
		($seen, $unexplored) = step(available_ops, $seen, $unexplored)
	}
	Ok($seen.iter().sum())
}

part2 : Str -> Try(I64, _)
part2 = |line| {
	# This time, the available buttons can be used any number of time.
	# To make it finite, displayed numbers cannot have more than 4 digits.
	available_ops = line.split_on(" ").map(to_op)
	var $seen = Set.single(0.I64)
	var $unexplored = Set.single(0.I64)
	while !$unexplored.is_empty() {
		($seen, $unexplored) = step(available_ops, $seen, $unexplored)
	}
	Ok($seen.iter().sum())
}

# Try every button, starting from all still unexplored displays
step : List(_), Set(I64), Set(I64) -> (Set(I64), Set(I64))
step = |available_ops, already_seen, unexplored| {
	unexplored.fold(
		(already_seen, Set.empty()),
		|(seen, new), current_display| {
			very_new = press_any_button(available_ops, current_display).difference(seen)
			(seen.union(very_new), new.union(very_new))
		},
	)
}

# Try every button, starting from the current display
press_any_button : List(_), I64 -> Set(I64)
press_any_button = |ops, current_display| {
	ops.fold(
		Set.empty(),
		|acc, op| {
			new_display = apply_op(current_display, op)
			if (new_display < 10000) acc.insert(new_display) else acc
		},
	)
}

apply_op : I64, _ -> I64
apply_op = |display, op| {
	match op {
		N(n) => 10 * display + n
		Mul(n) => n * display
		Div(n) => display // n
		Bksp => display // 10
		Oct => display |> oct(0, 1)
		Swap(n, m) => display |> swap(n, m)
	}
}

oct = |remaining, result, pow| {
	if (remaining == 0) return result
	oct(remaining // 8, result + (remaining % 8) * pow, pow * 10)
}

swap = |num, from, to| {
	if (num == 0) return if (from == 0) to else 0
	c = num % 10
	10 * (if (num > 9) swap(num // 10, from, to) else 0) + if (c == from) to else c
}

to_op : Str -> _
to_op = |btn| {
	match btn.to_utf8() {
		[_, 'o', 'c', 't', _] => Oct
		[_, 'b', 'k', 's', 'p', _] => Bksp
		[_, n, _] => N((n - '0').to_i64())
		[_, '*', n, _] => Mul((n - '0').to_i64())
		[_, '/', n, _] => Div((n - '0').to_i64())
		[_, n1, '-', '>', n2, _] => Swap((n1 - '0').to_i64(), (n2 - '0').to_i64())
		_ => crash "unknown button: ${btn}"
	}
}

main! = |_args| {
	line = input.trim()
	echo!("Part 1: ${part1(line)?.to_str()}\n")
	echo!("Part 2: ${part2(line)?.to_str()}\n")
	Ok({})
}

expect part1("[9] [*9] [/2] [1->9] [oct] [bksp]") == Ok(4268)
expect part2("[9] [*9] [/2] [1->9] [oct] [bksp]") == Ok(35332647)
expect [N(9), Oct, Div(2)].fold(0, apply_op) == 5
