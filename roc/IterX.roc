IterX := [].{
	# Next real item, stepping past any `Skip`s.
	next_item : Iter(a) -> Try((a, Iter(a)), [NoMore])
	next_item = |it| match it.next() {
		One({ item, rest }) => Ok((item, rest))
		Skip({ rest }) => next_item(rest)
		Done => Err(NoMore)
	}

	# Zip two iterators together. Stops at the end of the shorter one.
	zip : Iter(a), Iter(b) -> Iter((a, b))
	zip = |xs, ys| {
		len = match (xs.len_if_known(), ys.len_if_known()) {
			(Ok(n), Ok(m)) => Ok(n.min(m))
			_ => Err(Unknown)
		}
		Iter.custom(
			(xs, ys),
			len,
			|(a, b)| {
				(x, a_rest) = next_item(a)?
				(y, b_rest) = next_item(b)?
				Ok(((x, y), (a_rest, b_rest)))
			},
		)
	}

	# Product of two iterators.
	# Beware that this is not lazyly iterating over the xs, they must be finite.
	# The function is very slow due to usage of fold+concat:
	# - https://github.com/roc-lang/roc/issues/13839
	# - https://github.com/roc-lang/roc/issues/13840
	# - https://github.com/roc-lang/roc/issues/13841
	product_slow : Iter(a), Iter(b) -> Iter((a, b))
	product_slow = |xs, ys| xs.fold([].iter(), |acc, x| acc.concat(ys.map(|y| (x, y))))

	# All pairs (x, y), x-major: (x0, y0), (x0, y1), ..., (x1, y0), ...
	# `xs` is read lazily. `ys` must be finite: it is collected into a List once, up front.
	# Indexing that List is ~6x faster per item than keeping `ys` as an Iter in the state
	# and restarting it for each x (4-5 ns vs 27 ns per item with --opt=speed).
	product : Iter(a), Iter(b) -> Iter((a, b))
	product = |xs, ys_iter| {
		ys = List.from_iter(ys_iter)
		len = match xs.len_if_known() {
			Ok(n) => Ok(n * ys.len())
			Err(Unknown) => if (ys.is_empty()) Ok(0) else Err(Unknown)
		}
		# State: (rest of xs, current x or Err(NoMore) when xs is done, index of the next y).
		start = match next_item(xs) {
			Ok((x, xs_rest)) => (xs_rest, Ok(x), 0)
			Err(NoMore) => (xs, Err(NoMore), 0)
		}
		Iter.custom(
			start,
			len,
			|(xs_rest, current, j)| {
				x = current?
				match ys.get(j) {
					Ok(y) => Ok(((x, y), (xs_rest, Ok(x), j + 1)))
					Err(_) => {
						# This row is done: move to the next x and restart ys.
						# If ys is empty, the whole product is empty.
						(x_next, xs_next) = next_item(xs_rest)?
						y = ys.get(0) ? |_| NoMore
						Ok(((x_next, y), (xs_next, Ok(x_next), 1)))
					}
				}
			},
		)
	}

	# All (r, c) with r in [r_start, r_end) and c in [c_start, c_end), row by row.
	# The same as product over two U64 ranges, but the state is only two numbers,
	# so it compiles to a loop as tight as two nested `for`s.
	rect : U64, U64, U64, U64 -> Iter((U64, U64))
	rect = |r_start, r_end, c_start, c_end| {
		is_empty = r_start >= r_end or c_start >= c_end
		Iter.custom(
			(r_start, c_start),
			Ok(if (is_empty) 0 else (r_end - r_start) * (c_end - c_start)),
			|(r, c)|
				if is_empty or r >= r_end {
					Err(NoMore)
				} else {
					next = if (c + 1 < c_end) (r, c + 1) else (r + 1, c_start)
					Ok(((r, c), next))
				},
		)
	}

	# The items of each row in turn, with their (row, column) position.
	# Rows may have different lengths, and empty rows are skipped.
	enumerate_2d : List(List(a)) -> Iter(((U64, U64), a))
	enumerate_2d = |rows| {
		len = rows.fold(0, |acc, row| acc + row.len())
		Iter.custom((0, 0), Ok(len), |(r, c)| enumerate_2d_step(rows, r, c))
	}

	enumerate_2d_step : List(List(a)), U64, U64 -> Try((((U64, U64), a), (U64, U64)), [NoMore])
	enumerate_2d_step = |rows, r, c| match rows.get(r) {
		Err(_) => Err(NoMore)
		Ok(row) => match row.get(c) {
			Ok(value) => Ok((((r, c), value), (r, c + 1)))
			Err(_) => enumerate_2d_step(rows, r + 1, 0)
		}
	}

}
