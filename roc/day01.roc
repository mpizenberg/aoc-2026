app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day01.txt" as input : Str

part1 = |lines| {
	# Each line contains an ID number
	# Find the 3 most common IDs
	# Multiply their IDs
	three_most_common = sorted_ids(lines)?.take_last(3).map(|(id, _)| id)
	Ok(three_most_common.fold(1, I64.times))
}

part2 = |lines| {
	# Part 2 is the same, with the 3 least common IDs
	three_least_common = sorted_ids(lines)?.take_first(3).map(|(id, _)| id)
	Ok(three_least_common.fold(1, I64.times))
}

sorted_ids = |lines| {
	var $tally = Dict.empty()
	for line in lines {
		id = I64.from_str(line)?
		$tally = $tally.update(id, |count| Ok((count ?? 0.U64) + 1))
	}
	Ok($tally.to_list().sort_by(|(_, v)| v))
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines)?.to_str()}\n")
	echo!("Part 2: ${part2(lines)?.to_str()}\n")
	Ok({})
}

example = "57\n57\n55\n57\n76\n78\n57\n45\n43\n78\n43\n76\n43\n78\n57\n45\n57\n76\n43\n43\n76\n"
expect part1(example.trim().split_on("\n")) == Ok(186276)
