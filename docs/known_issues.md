# Known issues

Each issue below was reproduced with a small probe program against Mojo
`1.3.0.dev2026120405`.

## Silently wrong results

### 1. Conversions overflow even when the result fits

`Time.cast` builds its conversion factor as `Self.R / To`, which is never
simplified. `Ratio.__mul__` then computes `x * N // D` in the duration's own
dtype, after converting `N` and `D` to that dtype.

```mojo
Milliseconds[DType.int32](5).cast[To=Ratio.Nano]()  # 705032ns, want 5000000ns
Milliseconds[DType.int16](5).cast[To=Ratio.Micro]() # 19µs, want 5000µs
Hours(100_000_000_000_000_000).cast[To=Minutes.R]() # negative, want 6e18min
```

The milliseconds to nanoseconds factor is `Ratio[1000000000, 1000]` rather
than `Ratio[1000000, 1]`. Multiplying by the unreduced numerator overflows
first.

**Fix:** simplify the factor before multiplying, and add a compile-time check
that `N` and `D` fit in the dtype.

### 2. Implicit conversions and `+`/`-` drop precision

The implicit-conversion guard only checks `R <= OR`, so it accepts a conversion
even when the larger unit isn't a whole multiple of the smaller one. `+` and `-`
convert the coarser operand into the finer unit with the same truncating
`cast`.

```mojo
var d: Days = Months(1)  # 30d (actually ~30.44d)
Weeks(0) + Months(1)     # 4weeks
comptime Halves = Time[Ratio[1, 2, "/2s"]()]
comptime Thirds = Time[Ratio[1, 3, "/3s"]()]
Halves(1) + Thirds(1)    # 2/3s, want 5/6s
```

`std::chrono` allows an implicit integer conversion only when it is exact, that
is, when `OR / R` simplifies to a whole number. For `+` and `-` it uses a common
unit of `Ratio[gcd(N1, N2), lcm(D1, D2)]`, so the result is always exact.

**Fix:** for integral dtypes, require `(OR / R).simplify().D == 1` in the
implicit check. Compute the `+`/`-` result unit with gcd/lcm.

### 3. Ratio arithmetic keeps the wrong suffix

`Ratio.__mul__` and `Ratio.__truediv__` always keep the left operand's suffix,
so the resulting unit prints with the wrong label.

```mojo
Time[Ratio.Milli * Ratio.Milli](5)  # prints "5ms", actually 5µs
Time[Ratio.Kilo / Ratio.Milli](5)   # prints "5ks", actually 5e6 s
```

`test_ratio_mul` asserts this behaviour.

**Fix:** give the result of `*` and `/` an empty suffix, so that it prints as
`(N/D)s`.

### 4. `Years` and `Months` are inconsistent

`Years` is 31557600 s (a 365.25-day Julian year). `Months` is 2629746 s, a
twelfth of a 365.2425-day Gregorian year. As a result, 12 `Months` is 648 s
shorter than one `Years`.

```mojo
Years(1).cast[To=Ratio.Base]()   # 31557600s
Months(12).cast[To=Ratio.Base]() # 31556952s
```

`std::chrono::years` is 31556952 s.

**Fix:** use 31556952 for `Years`.

### 5. Compile-time `UInt` math wraps silently

The comparisons `N * other.D < D * other.N` and the conversion factors use
`UInt` parameters, which wrap on overflow without any error.

```mojo
comptime Atto = Ratio[1, 1000000000000000000, "as"]()
comptime Big = Ratio[70368744177664, 1, "big"]()  # 2**46 s
Atto < Big  # False
Atto > Big  # True
```

These comparisons choose the unit that `+`/`-` return and decide whether an
implicit conversion is allowed, so a wrapped result can silently pick the wrong
unit or accept a lossy conversion. Units such as atto- or femtoseconds combined
with large custom units can trigger this.

**Fix:** compare simplified ratios, or `comptime assert` that the products
don't overflow.

### 6. Negative values round toward negative infinity

Mojo's integer `//` and `%` are floored, and `cast`, `/` and `%` all use them.
C++ truncates toward zero instead.

| Expression | ChronoFlare | `std::chrono` |
|---|---|---|
| `Seconds(-1).cast[To=Minutes.R]()` | `-1min` | `0min` |
| `Seconds(-5) / 2` | `-3s` | `-2s` |
| `Seconds(-5) % 3` | `1s` | `-2s` |

**Fix:** choose one rounding behaviour and document it. If the goal is to
match `std::chrono`, truncate toward zero.

### 7. Ratios are not validated

Nothing rejects a zero denominator or a zero numerator.

```mojo
Seconds(5).cast[To=Ratio[1, 0, "x"]()]()  # 0x, no error
Ratio.Null.simplify()                      # 0/0
```

**Fix:** `comptime assert` that `D > 0` (and probably `N > 0`) in `Ratio`.
Consider removing `Ratio.Null`.

## API rough edges

### 8. Comparisons only work in one direction

The comparison operators take `other: Self`, so they only work when the
right-hand side can be implicitly converted to the left-hand side's unit.

```mojo
Seconds(60) == Minutes(1)  # True
Minutes(1) == Seconds(60)  # compile error
Seconds(90) > Minutes(1)   # True
Minutes(1) < Seconds(90)   # compile error
```

**Fix:** make the comparison operators generic over `OR` and compare in the
common unit.

### 9. `Time` doesn't conform to `Comparable` or `Hashable`

`Time` defines every comparison operator but only declares `Equatable`, so
generic code that requires `Comparable`, such as sorting, rejects it. It also
can't be used as a dictionary key or in a set.

**Fix:** add `Comparable` and `Hashable` to `Time`'s trait list.

### 10. Error messages bury the cause

- An invalid implicit conversion reports `function instantiation failed`
  followed by a parameter dump such as `("R.N`": 60, "R.D`1": 1, ...)`.
  The actual message, `Cannot implicitly convert lower timeframe duration to
  higher timeframe`, appears several notes later.
- Multiplying an integer duration by a float (`Seconds(10) * 1.5`) fails
  inside `std/simd.mojo` with `the SIMD type must be floating point`.
- `Time[..., DType.bool]` is accepted, and only fails when it is used, with
  `the SIMD type must be numeric`.

**Fix:** add `comptime assert Self.DT.is_numeric()` to `Time`. Check
constraints as early as possible, in the function the user calls.

### 11. ~~Implementation helpers are public~~ (resolved)

`+` and `-` used to compute their result unit with a public `B` struct and a
public `Ratio.__or__` (a bitwise OR of numerators and denominators). Both have
been removed. The result unit now comes from the private `_finer_ratio`
helper.

### 12. Equivalent ratios are different types

`Ratio.__eq__` compares the raw `N` and `D` rather than their values, and the
suffix is part of the type.

```mojo
Ratio[1, 2]() == Ratio[2, 4]()  # False
```

As a result, `Time[Ratio[1, 1]()]` and `Seconds` are distinct types, and so are
`Time[Ratio[1, 2]()]` and `Time[Ratio[2, 4]()]`. Implicit conversion hides most
of this, but it shows up in type checks and in overload resolution.

**Fix:** compare `N * other.D == D * other.N` in `__eq__`, and consider
simplifying ratios when a `Time` type is formed.

### 13. The dtype depends on the literal

The duration aliases default to `DType.int`, but the constructor infers the
dtype from its argument.

```mojo
Seconds(2)    # Seconds[DType.int]
Seconds(1.5)  # Seconds[DType.float64]
```

A parameter declared as `Seconds` is `Seconds[DType.int]`, so passing it
`Seconds(1.5)` fails to compile.

**Fix:** document this, or make the float case explicit.

## Compile times

Compile time does not limit use of this library. These figures are the median
of 5 `mojo build` runs on an Apple M5 Pro:

| Statements | Plain `Int` | Same `Time` type | All built-in unit pairs | New ratio every line |
|---|---|---|---|---|
| 0 | 0.36s | 0.36s (with import) | — | — |
| 800 | 0.49s | 0.99s | 0.99s | 1.35s |
| 3200 | 0.89s | 2.55s | 2.39s | 3.60s |

- Importing the library adds no measurable time.
- Each duration operation costs about 0.5–0.75 ms, compared with about 0.15 ms
  for plain `Int` arithmetic.
- Each newly instantiated ratio adds about 0.4 ms.
- The 800-statement row was measured before `_finer_ratio` replaced the `B`
  trick. That change made the 3200-statement builds 10–20% faster.
- Building with `-O0` is not faster, which suggests that the time is spent in
  Mojo's front end rather than in LLVM.
