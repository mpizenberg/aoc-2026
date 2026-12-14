# Roc 0.1.0 guide for AoC

Use this together with `syntax.roc`, which shows every syntax form. This file covers what
`syntax.roc` does not: the CLI, builtins, and the gotchas you are likely to hit.
Every example below was run with `roc 0.1.0` (Homebrew) unless it is marked *(langref)*.

Language reference: https://roc-lang.org/docs/main/langref/

## Running

```sh
roc day01.roc [args]        # same as `roc run day01.roc`, dev backend
roc --opt=speed day01.roc   # LLVM-optimized build, for heavy puzzles
roc check day01.roc         # type-check only
roc test day01.roc          # run top-level `expect`s
roc fmt day01.roc           # format the file (tabs)
roc repl
roc build day01.roc         # build ./day01 without running it, LLVM-optimized by default (--opt=speed)
```

- To time only the run, build first, then `time ./day01` or `hyperfine --warmup 3 ./day01`.
  `--output=<path>` puts the binary elsewhere, and `--opt=dev` compiles faster but runs slower.
  An `import "../inputs/dayXX.txt"` is embedded at compile time, so rebuild after changing the input.
- **Roc still runs a program that has compile errors.** You see the errors, then the program
  runs until it reaches broken code and crashes with `runtime error`. Read the errors first.
- An `expect` inside a function body also runs under `roc day01.roc`: a failure prints `Expect failed`
  and **the program keeps going**. Only `roc test` reports it as a failure.
- `main! = |args| ...` gets `List(Str)` of the CLI args, without the program name, and returns `Try({}, _)`.
  If `main!` returns `Err(e)`, the program prints `Program exited with error: e`.

## Minimal AoC skeleton

```roc
app [main!] { roc: "0.1.0" }

# The path is relative to this .roc file. It is read at compile time and must be UTF-8.
import "../inputs/day01.txt" as input : Str

part1 : Str -> I64
part1 = |text| {
	lines = text.trim().split_on("\n")
	lines.len().to_i64_try() ?? 0
}

main! = |_args| {
	echo!("Part 1: ${part1(input).to_str()}\n")
	Ok({})
}

example = "..."
expect part1(example) == 42
```

- `echo!(str)` is the only output function. It does not add a newline.
- `Str.inspect(anything)` returns a debug string for any value. The skeleton uses a helper
  `p! = |x| echo!("${Str.inspect(x)}\n")`.
- `dbg expr` prints `[dbg] <value>` and is a statement on its own line. `x = dbg y` does not work yet.
- No stdin API is documented, so read input with `import "..." as x : Str`, or as `: List(U8)` for bytes.
- File imports must use a relative path. An absolute path is a compile error (`absolute file import`).

## Core rules and gotchas

- **No shadowing.** Writing `x = ...` again in the same scope is an error. This includes lambda params
  that reuse a name from the outer scope (`|s| ...` when an `s` already exists).
- **Mutation:** `var $x = 0` and then `$x = $x + 1`. You can only reassign a var inside the function that
  declares it, so not from inside a lambda such as `for_each!(|x| $total = ...)`. Use a `for` loop.
  A destructuring pattern can assign to a var: `{ grid: $grid, count } = fold_result` reassigns `$grid`
  and defines `count`. This is how you get state back out of a `fold`.
- **Loops:** `for x in list`, `for (a, b) in pairs` (destructuring works), `for i in 0.U64.until(n)`,
  `while cond`, `break`, `return` (returns from the enclosing function, also from inside a loop).
  **`continue` does not exist** in 0.1.0. Use `if/else` instead.
- An `if` statement with no `else` is allowed inside a block when it only does `$x = ...`.
  When `if` is used as an expression it needs an `else`. Parentheses around the condition are optional.
- **No indexing syntax:** `list[i]` is a parse error. Use `list.get(i)`, which returns `Try(a, [OutOfBounds])`.
- **Number literals default to `Dec`** (fixed-point decimal), so `[1, 2].sum()` prints `3.0`.
  Annotate types (`List(I64)`) or add a suffix (`5.U64`, `0.I64`).
- **Char literals are numbers:** `'a'` is `97` (also `Dec` by default). Compare them with bytes:
  `for c in line.to_utf8() { if c >= '0' and c <= '9' { d = (c - '0').to_u64() } }`.
- **Overflow and underflow crash**, and a literal one crashes at compile time. `0.U64 - 1` crashes.
  Use I64 for coordinates and convert only for indexing. The `_wrap`, `_try`, `_saturated`,
  and `_overflows` variants exist (`plus_wrap`, `minus_try`, `times_saturated`, ...).
- **Integer ops:** `//` truncates (`-7 // 2 == -3`). `%` is the remainder, with the sign of the dividend
  (`-7 % 3 == -1`). `a.mod_by(b)` is the mathematical modulo (`-7.mod_by(3) == 2`). `/` is for Dec/F64 only.
- **Integer literals work as `match` patterns**, with `|` and guards (commas separate branches on one line):
  `match n { 0 => "zero", 1 | 2 => "small", x if x > 100 => "big", _ => "other" }`.
  A catch-all branch is required, or you get `non exhaustive match`.
- **`??` binds looser than `+`:** `m ?? 0 + 1` means `m ?? (0 + 1)`. Write `(m ?? 0) + 1`.
- **`t ?? crash "msg"`** unwraps a `Try` that can't fail, like `list.get(i)` with an index you know is valid.
  The right side only runs on `Err`.
- **No implicit number conversion.** Widening is `x.to_i64()` / `to_u64()` / `to_f64()` / `to_dec()` when
  it cannot fail (`U8 -> U64`, `I64 -> F64`). Narrowing or a sign change is `x.to_u64_try()` (a `Try`) or `x.to_u64_wrap()`.
  For example, `U64 -> I64` is `to_i64_try`, because `to_i64` does not exist on U64.
- `List.len()` returns `U64`.
- Tail recursion is fine: 10M deep calls work.
- Naming: `snake_case` values, `PascalCase` types/tags, `!` suffix for effectful functions.
- Some builtins changed from older Roc: `Result` is now `Try`, `walk` is now `fold`, and `reverse` is now `rev`. There is no currying and there is no `List.range` (see Ranges).

## Static dispatch

`x.f(a)` calls `f` from the module of `x`'s type with `x` as the first argument, so
`list.map(f)` is the same as `List.map(list, f)`. Use `List.repeat(0, 3)`, `Str.join_with(lst, ", ")` and `Dict.empty()`
when there is no receiver value, or when the receiver's type is a different one (`join_with` takes a list but lives in `Str`).
A function in scope can be piped: `x |> f(a)` means `f(x, a)`.

Custom types carry methods:

```roc
Dir := [N, E, S, W].{
	turn_right : Dir -> Dir
	turn_right = |d| match d { N => E
		E => S
		S => W
		W => N }
}
# d.turn_right()   — values of a nominal type need an annotation: `d : Dir`
```

Aliases vs nominal types:
- `Name : Grid(U8)` is an alias, just another name for the type. It can't have a `.{ ... }` method block,
  and trying gives the error "only nominal types can have associated items".
- `Name := Grid(U8)` is a separate type from `Grid(U8)`, so returning a `Grid(U8)` where the annotation says `Name` is a
  type mismatch. A record literal of `Grid`'s fields doesn't work either. To wrap another nominal type, put it in a record:
  `Name := { grid : Grid(U8) }`, then build it with `{ grid: g }`.

## Builtins cheat sheet

Most functions are called as methods. The list holds what exists in 0.1.0, taken from the compiler.

### Str
`split_on(sep) -> List(Str)` (keeps empty pieces), `split_first(sep)` / `split_last(sep) -> Try({ before, after }, _)`,
`trim`, `trim_start`, `trim_end`, `starts_with`, `ends_with`, `contains`, `drop_prefix(p)` / `drop_suffix(s)` (they return Str unchanged if absent),
`replace_each(a, b)`, `replace_first`, `replace_last`, `concat`, `Str.repeat(s, n)`, `Str.join_with(list, sep)`,
`to_utf8 -> List(U8)`, `Str.from_utf8(bytes) -> Try(Str, _)`, `from_utf8_lossy`, `count_utf8_bytes`, `is_empty`,
`with_ascii_lowercased`, `with_ascii_uppercased`, `caseless_ascii_equals`, `Str.inspect`.
- Strings have no `lines` or `chars` function. Use `split_on("\n")`, or `to_utf8()` to work on bytes (AoC input is ASCII).
- A string pattern can capture a part: `match line { "move ${n}" => ... }` binds `n : Str`.

### Parsing numbers
`I64.from_str(s) -> Try(I64, [BadNumStr])`. It does not accept surrounding spaces, so `trim` first.
There is no `Str.to_u64` / `to_i64` method. `U64.from_str("-1")` is an `Err`. Parse all numbers with `?`: `nums = s.split_on(",").map_try(I64.from_str)?`

### List
- **Build:** `List.repeat(v, n)`, `append`, `prepend`, `concat`, `join` (flatten), `join_map(f)` (flat-map), `List.from_iter(iter)`
- **Read:** `get(i) -> Try`, `first`, `last` (both `Try`), `len`, `is_empty`, `contains`, `find_first(pred)`,
  `find_first_index`, `find_last`, `find_last_index`, `any`, `all`, `count_if`
- **Transform:** `map`, `map_with_index(|x, i| ...)`, `map2(a, b, f)` (zip), `map3`, `keep_if`, `drop_if`, `keep_oks(|x| x)`,
  `keep_errs`, `map_try(f) -> Try(List, _)`, `rev`, `take_first(n)`, `take_last(n)`, `drop_first(n)`, `drop_last(n)`,
  `sublist({ start, len })`, `split_at(i) -> { before, others }`, `chunks_of(n)`, `intersperse`, `split_on(x)`
- **Change one item:** `set(i, v)`, `update(i, f)`, `swap(i, j)` all return **`Try(List, _)`**. `replace(i, v)` returns `Try({ list, prev }, _)`,
  and `drop_at(i)` returns a List.
- **Fold:** `fold(init, |acc, x| ...)`, `fold_with_index`, `fold_rev`, `fold_until`, `fold_try`, `sum`, `min`/`max` (`Try`)
- **Sort:** `sort()` (ascending), `sort_reversed()`, `sort_by(|x| key)`, `sort_with(|a, b| a.order_relative_to(b))`,
  where `order_relative_to` returns `Before | Same | After`. A custom comparator must return those tags
  too (`LT`/`EQ`/`GT` is a type error). Careful: `x.order_relative_to(y) == LT` compiles but is always `False`.

### Ranges / Iter
`a.until(b)` is exclusive and `a.to(b)` is inclusive. They return an `Iter`, which `for` accepts directly.
To get a list: `List.from_iter(0.I64.until(n))`, or `.collect()` when the result type is annotated.
Operators: `a..<b` (exclusive) and `a..=b` (inclusive) build a `Range`, not an `Iter`. `for i in 0..<n` works,
but call `.iter()` first to use Iter methods: `(1.I64..=4).iter().sum()`. `1..4` is a parse error.
`Iter` has `map`, `keep_if`, `fold`, `sum`, `take_first`, `with_index`, `step_by`, ...

Make your own with `Iter.custom(seed, known_len, advance)`, where `known_len` is `Ok(n)` or `Err(Unknown)`
and `advance : state -> Try((item, next_state), [NoMore])`:

```roc
powers_below : U64 -> Iter(U64)
powers_below = |limit| Iter.custom(1, Err(Unknown), |p| if p < limit Ok((p, p * 2)) else Err(NoMore))
```

`for x in value` calls `value.iter()`, so a custom type with an `iter : T -> Iter(item)` method works in `for`.

### Dict / Set
Keys can be any structural type: numbers, Str, tuples, records, tags. A grid is usually `Dict((I64, I64), U8)`.
- `Dict.empty()`, `Dict.from_list([(k, v)])`, `insert(k, v)`, `remove(k)`, `get(k) -> Try(v, [KeyNotFound])`, `contains`,
  `len`, `keys`, `values`, `to_list`, `fold(init, |acc, k, v| ...)`, `keep_if`, `drop_if`, `map`, `insert_all`
- `update(k, |maybe| ...)`, where `maybe` is a `Try(v, [Missing])` and the function returns `Try` (`Err` removes the key).
  This counts occurrences: `$counts = $counts.update(w, |m| Ok((m ?? 0) + 1))`
- Set: `Set.empty()`, `Set.from_list`, `insert`, `remove`, `contains`, `len`, `union`, `intersection`, `difference`, `to_list`, `fold(init, |acc, x| ...)`.
  For a graph, `Dict(k, Set(k))` adjacency drops duplicate edges for free: `update(a, |s| (s ?? Set.empty()).insert(b) |> Ok)`.
- To iterate: `for (k, v) in dict.to_list()`.

### Numbers
`abs`, `abs_diff` (returns unsigned), `min(other)`, `max(other)`, `pow`, `is_even`, `is_odd`, `is_zero`,
`is_multiple_of`, `div_floor_by`, `div_ceil_by`, `mod_by`, `rem_by`, `to_str`, bitwise ops
`bitwise_and`, `bitwise_or`, `bitwise_xor`, `shl_wrap`, `shr_wrap`, `count_one_bits`. Bounds are `I64.highest` and `I64.lowest`.
Literals can be written in hex `0x1F` or octal `0o17`, but `to_str` has no radix variant: write the digits yourself
with `% base` and `// base`.
Types are `U8 … U128`, `I8 … I128`, `F32`, `F64` and `Dec`. Use `I64` or `U64` for AoC, and `I128`/`U128` when the numbers get huge.

### Try
`Try(ok, err)` is `[Ok(ok), Err(err)]`. `t ?? default`, `t?`, `t ? WrapTag`, `t.ok_or(default)` (same as `??`),
`map_ok`, `map_err`, `is_ok`, `is_err`, `on_err`, `catch`.
`?` only works inside a function that returns a `Try`.

## Equality, hashing, ordering *(langref + tests)*
Records, tuples, tag unions, lists and strings get `==` and hashing automatically, so they can be Dict keys.
A nominal type (`:=`) can define `is_eq` (see `Animal` in `syntax.roc`) and `to_hash`.
For ordering, numbers have `is_lt` and `order_relative_to`. Sort custom data with `sort_by` on a numeric
key, or with `sort_with` and a comparator.

## Performance notes
- The dev backend is fast. A loop of 1M `Dict.insert`s plus 10M tail-recursive calls ran in about 0.5s. Use `--opt=speed` when needed.
- Values are immutable but updated in place when uniquely referenced. `$d = $d.insert(...)` in a loop is fine;
  keeping an old copy of the value around forces a clone.
