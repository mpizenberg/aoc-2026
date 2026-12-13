app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day08.txt" as input : Str

part1 : Str -> _
part1 = |trimmed_input| {
	{ seed, start, len } = parse(trimmed_input)?
	var $text = seed.to_utf8()
	var $i = 0
	while $text.len() < start + len {
		$text = $text.concat($text.sublist({ start: $i, len: $i + 1 }).rev())
		$i = $i + 1
	}
	password = $text.sublist({ start: start - 1, len }) |> Str.from_utf8_lossy
	Ok(password)
}

part2 : Str -> _
part2 = |trimmed_input| {
	# This time we need to add 100000000000000 to the start.
	# So we definitely cannot bruteforce it by producing the integer.
	{ seed, start, len } = parse(trimmed_input)?
	password_at(seed.to_utf8(), start + 100000000000000, len)
}

## Step i appends rev(text[i ..= 2i]), so it never reads past index 2i.
## We don’t need to store the whole text, just the beginning.
## After that we only track the theoretical length, and we retrieve the password
## from each append that overlaps the password (may be one or many).
password_at : List(U8), U64, U64 -> Try(Str, _)
password_at = |seed, start, len| {
	pw_start = start - 1
	pw_end = pw_start + len

	# 1. Count the steps needed for the text to cover the whole password.
	var $steps = 0
	var $final_len = seed.len()
	while $final_len < pw_end {
		$final_len = $final_len + $steps + 1
		$steps = $steps + 1
	}
	cap = 2 * $steps

	# 2. Replay the steps, keeping only the reference prefix and the password.
	var $prefix = seed
	var $password = seed.sublist({ start: pw_start, len })
	var $text_len = seed.len()
	for i in (0.U64).until($steps) {
		chunk_len = i + 1
		# Positions of this append that are part of the password.
		# Byte j of the append is text[2i - j].
		lo = pw_start.max($text_len)
		hi = pw_end.min($text_len + chunk_len)
		for pos in lo.until(hi) {
			$password = $password.append($prefix.get(2 * i - (pos - $text_len))?)
		}
		if $prefix.len() < cap {
			$prefix = $prefix.concat($prefix.sublist({ start: i, len: chunk_len }).rev())
		}
		$text_len = $text_len + chunk_len
	}
	Ok(Str.from_utf8_lossy($password))
}

main! = |_args| {
	line = input.trim()
	echo!("Part 1: ${part1(line)?}\n")
	echo!("Part 2: ${part2(line)?}\n")
	Ok({})
}

parse = |trimmed_input| match trimmed_input {
	"Seed: ${seed}\nPassword start: ${start}\nPassword length: ${len}" => Ok({ seed, start: U64.from_str(start)?, len: U64.from_str(len)? })
	_ => Err(InvalidParser)
}

example =
	\\Seed: abcde
	\\Password start: 60
	\\Password length: 8

expect part1(example) == Ok("dceacbed")
expect part2(example) == Ok("edebcaac")
