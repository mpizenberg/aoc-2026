SetX := [].{
	## Take one element out of a set. Going through `iter()` keeps it cheap.
	pop : Set(a) -> Try((a, Set(a)), [Empty]) where [a.is_eq : a, a -> Bool, a.to_hash : a, Hasher -> Hasher]
	pop = |set| match set.iter().take_first(1).fold(Err(Empty), |_, x| Ok(x)) {
		Ok(x) => Ok((x, set.remove(x)))
		Err(_) => Err(Empty)
	}
}

expect SetX.pop(Set.from_list([7.U64])) == Ok((7, Set.empty()))
expect SetX.pop(Set.from_list([1.U64, 2])).map_ok(|(_, rest)| rest.len()) == Ok(1)
expect SetX.pop(Set.from_list([7.U64]).remove(7)).is_err()
