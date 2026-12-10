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
	product : Iter(a), Iter(b) -> Iter((a, b))
	product = |xs, ys| xs.fold([].iter(), |acc, x| acc.concat(ys.map(|y| (x, y))))
}
