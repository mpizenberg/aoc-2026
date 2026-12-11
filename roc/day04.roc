app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day04.txt" as input : Str
import IterX

part1 = |lines| {
	# Find the smallest repeatable pattern that matches a string.
	# The '?' in the string can be turned into any char.
	# For example, the smallest pattern for "?rv" is "vr", which will give "vrv".
	lines.map(|l| (l.to_utf8() |> smallest_pattern_size)).sum() |> Ok
}

part2 = |lines| part1([Str.join_with(lines, "")])

smallest_pattern_size : List(U8) -> U64
smallest_pattern_size = |line| {
	# The idea is to look for the smallest modulo size,
	# at which no 2 different letters land at the same modulo position.
	letter_positions = extract_letter_positions(line)
	for size in letter_positions.len().max(1)..<line.len() {
		match valid_modulo(letter_positions, size) {
			Ok(_) => return size
			Err(_) => {}
		}
	}
	line.len()
}

extract_letter_positions : List(U8) -> Dict(U8, List(U64))
extract_letter_positions = |chars| {
	chars.fold_with_index(
		Dict.empty(),
		|dict, char, pos| {
			if (char == '?') dict
			else dict.update(char, |positions| Ok((positions ?? []).append(pos)))
		},
	)
}

valid_modulo : Dict(U8, List(U64)), U64 -> Try(List(U8), _)
valid_modulo = |raw, size| {
	# Check if there is no collisions between letters, at the given modulo size.
	# Initialize collision search with an array of 0, the size of the modulo.
	var $pattern = List.repeat(0, size)
	for (char, positions) in raw.iter() {
		for raw_pos in positions {
			pos = raw_pos.mod_by(size)
			current = $pattern.get(pos) ?? 0
			if current != 0 and current != char {
				return Err(Conflict)
			}
			$pattern = $pattern.set(pos, char)?
		}
	}
	Ok($pattern)
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines)?.to_str()}\n")
	echo!("Part 2: ${part2(lines)?.to_str()}\n")
	Ok({})
}

expect part1(["rgbrgbrgbr"]) == Ok(3)
expect ("rgbrgbrgbr".to_utf8() |> extract_letter_positions |> valid_modulo(3)) == Ok(['r', 'g', 'b'])
expect part1(["?rv"]) == Ok(2)
expect ("?rv".to_utf8() |> extract_letter_positions |> valid_modulo(2)) == Ok(['v', 'r'])
expect part1(["o??v???y"]) == Ok(5)
expect part1(["??bg?v??"]) == Ok(4)
expect part1(["??b?????"]) == Ok(1)
expect part1(["???"]) == Ok(1)
