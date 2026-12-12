app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day06.txt" as input : Str

part1 : List(Str) -> Try(I64, _)
part1 = |lines| {
	# The graph is a square grid with 4-connectivity, and we want its middle node.
	# The outer ring is the set of nodes with fewer than 4 edges (corners have 2,
	# borders have 3). Then we peel rings inward until only the center remains.
	# A node in ring k only touches rings k-1, k and k+1, so the next ring is the
	# neighbours of the current ring minus the previous ring.
	graph = build_undirected_graph(lines)?
	outer = graph.keep_if(|(_, edges)| edges.len() < 4).keys() |> Set.from_list
	peel(graph, Set.empty(), outer)
}

peel : Graph, Set(I64), Set(I64) -> Try(I64, [ListWasEmpty])
peel = |graph, previous, ring|
	if ring.len() > 1 {
		peel(graph, ring, walk(graph, ring).difference(previous))
	} else {
		ring.to_list().first()
	}

part2 : List(Str) -> Try((I64, I64), _)
part2 = |lines| {
	# Find the position X,Y of light 2026, knowing that light 1 is at 47,30 and light 2 at 29,59.
	# Three Manhattan circles are not enough: they can share a diagonal edge.
	# Instead we use corners. The whole grid lies in one quadrant of a corner c, so for every node P:
	#   D(c, P) = sx·(Px - cx) + sy·(Py - cy)   with fixed signs sx, sy = ±1.
	# Subtracting light 1 cancels the unknown corner position:
	#   D(c, P) - D(c, 1) = sx·(Px - x1) + sy·(Py - y1)
	# Light 2 (P = 2) tells us the signs of each corner. Then with P = 2026:
	#   a corner with sx = sy gives X+Y, and one with sx = -sy gives X-Y.
	(x1, y1) = (47, 30)
	(x2, y2) = (29, 59)
	corner_equation = |dist| {
		d1 = dist.get(1)?
		d2 = dist.get(2)?
		delta = dist.get(2026)? - d1
		[(1, 1), (1, -1), (-1, 1), (-1, -1)]
			.find_first(|(sx, sy)| d2 - d1 == sx * (x2 - x1) + sy * (y2 - y1))
			.map_ok(|(sx, sy)| { sx, sy, delta })
	}
	graph = build_undirected_graph(lines)?
	corners = graph.keep_if(|(_, edges)| edges.len() == 2).keys()
	equations = corners.map_try(|c| corner_equation(distances(graph, c)))?
	sum = equations.find_first(|e| e.sx == e.sy)?
	diff = equations.find_first(|e| e.sx != e.sy)?
	x_plus_y = x1 + y1 + sum.sx * sum.delta
	x_minus_y = x1 - y1 + diff.sx * diff.delta
	Ok(((x_plus_y + x_minus_y) // 2, (x_plus_y - x_minus_y) // 2))
}

# Distance from start to every node, by expanding BFS rings like peel.
distances : Graph, I64 -> Dict(I64, I64)
distances = |graph, start| bfs(graph, Set.empty(), Set.single(start), 0, Dict.empty())

bfs : Graph, Set(I64), Set(I64), I64, Dict(I64, I64) -> Dict(I64, I64)
bfs = |graph, previous, ring, d, dist|
	if ring.is_empty() {
		dist
	} else {
		bfs(graph, ring, walk(graph, ring).difference(previous), d + 1, ring.fold(dist, |acc, n| acc.insert(n, d)))
	}

Graph : Dict(I64, Set(I64))

build_undirected_graph : List(Str) -> Try(Graph, _)
build_undirected_graph = |lines| {
	var $graph = Dict.empty()
	for line in lines {
		{ before, after } = line.split_first("-")?
		node = I64.from_str(before)?
		new_neighbors = after.split_on(",").keep_oks(I64.from_str) |> Set.from_list
		# We record both directions
		$graph = $graph.update(node, |neighbors| (neighbors ?? Set.empty()).union(new_neighbors) |> Ok)
		for neighbor in new_neighbors {
			$graph = $graph.update(neighbor, |neighbors| (neighbors ?? Set.empty()).insert(node) |> Ok)
		}
	}
	Ok($graph)
}

walk : Graph, Set(I64) -> Set(I64)
walk = |graph, starting_nodes| {
	starting_nodes.fold(
		Set.empty(),
		|acc, node| acc.union(graph.get(node) ?? Set.empty()),
	).difference(starting_nodes)
}

main! = |_args| {
	lines = input.trim().split_on("\n")
	echo!("Part 1: ${part1(lines)?.to_str()}\n")
	(x, y) = part2(lines)?
	echo!("Part 2: ${x.to_str()},${y.to_str()}\n")
	Ok({})
}

example =
	\\7-8
	\\6-9,8
	\\1-4,6
	\\5-7,6,2
	\\9-2,4
	\\3-1
	\\8-3

expect part1(example.trim().split_on("\n")) == Ok(6)
