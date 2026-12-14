ListX := [].{
	## Split a list into the elements that satisfy the predicate (`yes`)
	## and those that don't (`no`), keeping their original order.
	partition : List(a), (a -> Bool) -> { yes : List(a), no : List(a) }
	partition = |list, pred| {
		list.fold({ yes: [], no: [] }, |acc, x| {
			if pred(x) {
				{ ..acc, yes: acc.yes.append(x) }
			} else {
				{ ..acc, no: acc.no.append(x) }
			}
		})
	}
}

expect ListX.partition([1, 2, 3, 4], |x| x > 2) == { yes: [3, 4], no: [1, 2] }
expect ListX.partition([], |x| x > 2) == { yes: [], no: [] }
