SetX := [].{
	## Take one element out of a set. Going through `iter()` keeps it cheap.
	pop : Set(a) -> Try((a, Set(a)), [Empty]) where [a.is_eq : a, a -> Bool, a.to_hash : a, Hasher -> Hasher]
	pop = |set| match set.iter().take_first(1).fold(Err(Empty), |_, x| Ok(x)) {
		Ok(x) => Ok((x, set.remove(x)))
		Err(_) => Err(Empty)
	}

	## Map every element with a fallible function, stopping at the first `Err`.
	## Neither `Set` nor `Iter` has `fold_try`, so this goes through `List.map_try`.
	map_try : Set(a), (a -> Try(b, err)) -> Try(Set(b), err) where [b.is_eq : b, b -> Bool, b.to_hash : b, Hasher -> Hasher]
	map_try = |set, f| Ok(Set.from_list(set.to_list().map_try(f)?))
}

expect SetX.pop(Set.from_list([7.U64])) == Ok((7, Set.empty()))
expect SetX.pop(Set.from_list([1.U64, 2])).map_ok(|(_, rest)| rest.len()) == Ok(1)
expect SetX.pop(Set.from_list([7.U64]).remove(7)).is_err()
expect SetX.map_try(Set.from_list([1.I64, 2, 3]), |x| Ok(x % 2)) == Ok(Set.from_list([0, 1]))
expect SetX.map_try(Set.from_list([1.I64, -2]), |x| if x < 0 { Err(Neg) } else { Ok(x) }) == Err(Neg)
