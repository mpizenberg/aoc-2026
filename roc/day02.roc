app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day02.txt" as input : Str

part1 : Str -> Try(I64, _)
part1 = |line| {
	# One line containing combinations of these 6 letters: "roygbv"
	# A succession of two letters represents the distance between them:
	#  - "ro" is 1
	#  - "yv" is 3
	#  - "bb" is 6
	# Compute the total distance for the whole string line
	(_, total_distance) = line.to_utf8().map(pos).fold(
		(pos('r'), 0),
		# Compute modulo(n-1)+1 trick to map to 6,1,2,3,4,5 instead of 0,1,2,3,4,5
		|(prev, distance), waypoint| (waypoint, distance + (waypoint - prev - 1).mod_by(6) + 1),
	)
	Ok(total_distance)
}

pos = |letter| {
	match letter {
		'o' => 1
		'y' => 2
		'g' => 3
		'b' => 4
		'v' => 5
		'r' => 6 # 6 instead of 0 for part 2
		_ => 0.I64
	}
}

part2 : Str -> Try(I64, _)
part2 = |line| {
	# Re-arrange the letters to maximize the distance.
	# Basically each type of letter will be grouped together, like "rrrvbbgggyyo".
	# To maximize distance, knowing the first is 'r', the groups will be in order r, v, b, g, y, o.
	# So we just need to identify the different letters to compute the max distance permutation.
	colors_set = Set.from_list(line.to_utf8())
	colors_sorted = colors_set.to_list().sort_by_reversed(pos)
	jump_distance = part1(Str.from_utf8(colors_sorted) ?? "")?
	same_color_distance = 6 * (line.to_utf8().len() - colors_set.len())
	Ok(jump_distance + same_color_distance.to_i64_try()?)
}

main! = |_args| {
	line = input.trim()
	echo!("Part 1: ${part1(line)?.to_str()}\n")
	echo!("Part 2: ${part2(line)?.to_str()}\n")
	Ok({})
}

expect part1("roygbv") == Ok(11)
expect part1("vbgyor") == Ok(30)
expect part1("vvvvvv") == Ok(35)

expect part2("rybryb") == Ok(32)
expect part2("vrvbvg") == Ok(33)
expect part2("groovyyoyo") == Ok(55)
expect part2("roygbvroygbvroygbv") == Ok(103)
