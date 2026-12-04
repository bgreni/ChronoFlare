from std.math import gcd

comptime NanoSeconds[dtype: DType = DType.int] = Time[Ratio.Nano, dtype]
comptime MicroSeconds[dtype: DType = DType.int] = Time[Ratio.Micro, dtype]
comptime Milliseconds[dtype: DType = DType.int] = Time[Ratio.Milli, dtype]
comptime Seconds[dtype: DType = DType.int] = Time[Ratio.Base, dtype]
comptime Minutes[dtype: DType = DType.int] = Time[
    Ratio[60, suffix="min"](), dtype
]
comptime Hours[dtype: DType = DType.int] = Time[
    Ratio[3600, suffix="h"](), dtype
]
comptime Days[dtype: DType = DType.int] = Time[
    Ratio[86400, suffix="d"](), dtype
]
comptime Weeks[dtype: DType = DType.int] = Time[
    Ratio[604800, suffix="weeks"](), dtype
]
comptime Months[dtype: DType = DType.int] = Time[
    Ratio[2629746, suffix="months"](), dtype
]
comptime Years[dtype: DType = DType.int] = Time[
    Ratio[31557600, suffix="y"](), dtype
]


def _implicit_conversion_check[L: Ratio, R: Ratio]():
    comptime assert (
        L <= R
    ), "Cannot implicitly convert lower timeframe duration to higher timeframe"


struct Time[R: Ratio, DT: DType = DType.int](
    Absable, Equatable, Roundable, TrivialRegisterPassable, Writable
):
    comptime Repr = Scalar[Self.DT]
    var _value: Self.Repr

    @always_inline("builtin")
    def __init__(out self, v: Self.Repr):
        self._value = v

    @staticmethod
    def max() -> Self:
        return Self(Self.Repr.max_finite)

    @staticmethod
    def min() -> Self:
        return Self(Self.Repr.min_finite)

    @staticmethod
    def zero() -> Self:
        return Self(0)

    @implicit
    def __init__[OR: Ratio, //](out self, other: Time[OR, Self.DT]):
        _implicit_conversion_check[Self.R, OR]()
        self = other.cast[To=Self.R]()

    @always_inline("builtin")
    def __eq__(self, other: Self) -> Bool:
        return self._value == other._value

    @always_inline("builtin")
    def __ne__(self, other: Self) -> Bool:
        return self._value != other._value

    @always_inline("builtin")
    def __gt__(self, other: Self) -> Bool:
        return self._value > other._value

    @always_inline("builtin")
    def __lt__(self, other: Self) -> Bool:
        return self._value < other._value

    @always_inline("builtin")
    def __ge__(self, other: Self) -> Bool:
        return self._value >= other._value

    @always_inline("builtin")
    def __le__(self, other: Self) -> Bool:
        return self._value <= other._value

    @inline(.always)
    def __sub__[
        OR: Ratio, //
    ](
        self,
        other: Time[OR, Self.DT],
        out res: Time[
            (
                (B[Self.R < OR]() * Self.R) | (B[~(Self.R < OR)]() * OR)
            ).with_suffix[Self.R.suffix if Self.R < OR else OR.suffix](),
            Self.DT,
        ],
    ):
        comptime if Self.R < OR:
            return type_of(res)(self._value - other.cast[To=Self.R]()._value)
        else:
            return type_of(res)(self.cast[To=OR]()._value - other._value)

    @inline(.always)
    def __isub__[OR: Ratio](mut self, other: Time[OR, Self.DT]):
        _implicit_conversion_check[Self.R, OR]()
        self._value -= other.cast[To=Self.R]()._value

    @inline(.always)
    def __add__[
        OR: Ratio, //
    ](
        self,
        other: Time[OR, Self.DT],
        out res: Time[
            (
                (B[Self.R < OR]() * Self.R) | (B[~(Self.R < OR)]() * OR)
            ).with_suffix[Self.R.suffix if Self.R < OR else OR.suffix](),
            Self.DT,
        ],
    ):
        comptime if Self.R < OR:
            return type_of(res)(self._value + other.cast[To=Self.R]()._value)
        else:
            return type_of(res)(self.cast[To=OR]()._value + other._value)

    @inline(.always)
    def __iadd__[OR: Ratio](mut self, other: Time[OR, Self.DT]):
        _implicit_conversion_check[Self.R, OR]()
        self._value += other.cast[To=Self.R]()._value

    @always_inline("builtin")
    def __mul__(self, other: Self.Repr) -> Self:
        return Self(self._value * other)

    @always_inline("builtin")
    def __rmul__(self, other: Self.Repr) -> Self:
        return self * other

    @inline(.always)
    def __imul__(mut self, other: Self.Repr):
        self._value *= other

    @inline(.always)
    def __truediv__(self, other: Self.Repr) -> Self:
        comptime if Self.DT.is_integral():
            return Self(self._value // other)
        else:
            return Self(self._value / other)

    @inline(.always)
    def __itruediv__(mut self, other: Self.Repr):
        comptime if Self.DT.is_integral():
            self._value //= other
        else:
            self._value /= other

    @inline(.always)
    def __mod__(self, other: Self.Repr) -> Self:
        return Self(self._value % other)

    @inline(.always)
    def __imod__(mut self, other: Self.Repr):
        self._value %= other

    @inline(.always)
    def __abs__(self) -> Self:
        return Self(abs(self._value))

    @inline(.always)
    def __round__(self) -> Self:
        return Self(round(self._value))

    @inline(.always)
    def __round__(self, ndigits: Int) -> Self:
        return Self(round(self._value, ndigits))

    @always_inline("builtin")
    def count(self) -> Self.Repr:
        return self._value

    @inline(.always)
    def cast[To: Ratio](self) -> Time[To, Self.DT]:
        comptime if To == Self.R:
            return Time[To, Self.DT](self.count())
        else:
            return Time[To, Self.DT]((Self.R / To) * self.count())

    def write_to(self, mut writer: Some[Writer]):
        writer.write(self.count())

        comptime if Self.R.suffix:
            writer.write(Self.R.suffix)
        else:
            writer.write(t"({Self.R})s")

    def write_repr_to(self, mut writer: Some[Writer]):
        self.write_to(writer)


struct B[b: Bool](TrivialRegisterPassable):
    comptime M = UInt(Self.b)

    @always_inline("builtin")
    def __init__(out self):
        pass

    def __mul__[
        N: UInt, D: UInt, S: StaticString
    ](self, other: Ratio[N, D, S], out res: Ratio[N * Self.M, D * Self.M, S]):
        return type_of(res)()


struct Ratio[N: UInt, D: UInt = 1, suffix: StaticString = ""](
    TrivialRegisterPassable, Writable
):
    comptime Nano = Ratio[1, 1000000000, "ns"]()
    comptime Micro = Ratio[1, 1000000, "µs"]()
    comptime Milli = Ratio[1, 1000, "ms"]()
    comptime Centi = Ratio[1, 100, "cs"]()
    comptime Deci = Ratio[1, 10, "ds"]()
    comptime Null = Ratio[0, 0]()
    comptime Base = Ratio[1, 1, "s"]()
    comptime Deca = Ratio[10, 1, "das"]()
    comptime Hecto = Ratio[100, 1, "hs"]()
    comptime Kilo = Ratio[1000, 1, "ks"]()
    comptime Mega = Ratio[1000000, 1, "Ms"]()
    comptime Giga = Ratio[1000000000, 1, "Gs"]()

    comptime _GCD = UInt(gcd(Int(Self.N), Int(Self.D)))

    @always_inline("builtin")
    def __init__(out self):
        pass

    @always_inline("builtin")
    def __eq__(self, other: Ratio) -> Bool:
        return Self.N == other.N and Self.D == other.D

    @always_inline("builtin")
    def __ne__(self, other: Ratio) -> Bool:
        return not self == other

    @always_inline("builtin")
    def __gt__(self, other: Ratio) -> Bool:
        return Self.N * other.D > Self.D * other.N

    @always_inline("builtin")
    def __lt__(self, other: Ratio) -> Bool:
        return Self.N * other.D < Self.D * other.N

    @always_inline("builtin")
    def __ge__(self, other: Ratio) -> Bool:
        return Self.N * other.D >= Self.D * other.N

    @always_inline("builtin")
    def __le__(self, other: Ratio) -> Bool:
        return Self.N * other.D <= Self.D * other.N

    @always_inline("builtin")
    def __mul__(
        self,
        other: Ratio,
        out res: Ratio[Self.N * other.N, Self.D * other.D, Self.suffix],
    ):
        return type_of(res)()

    @always_inline("builtin")
    def __or__(
        self,
        other: Ratio,
        out res: Ratio[Self.N | other.N, Self.D | other.D, Self.suffix],
    ):
        return type_of(res)()

    @always_inline("builtin")
    def __truediv__(
        self,
        other: Ratio,
        out res: Ratio[Self.N * other.D, Self.D * other.N, Self.suffix],
    ):
        return type_of(res)()

    @inline(.always)
    def __mul__[DT: DType](self, other: Scalar[DT]) -> Scalar[DT]:
        comptime if DT.is_integral():
            return (other * Scalar[DT](Self.N)) // Scalar[DT](Self.D)
        else:
            return (other * Scalar[DT](Self.N)) / Scalar[DT](Self.D)

    def write_to(self, mut writer: Some[Writer]):
        writer.write(Self.N, "/", Self.D)

    def write_repr_to(self, mut writer: Some[Writer]):
        writer.write("(", Self.N, "/", Self.D, ")", Self.suffix)

    @always_inline("builtin")
    def with_suffix[s: StaticString](self, out res: Ratio[Self.N, Self.D, s]):
        return type_of(res)()

    @always_inline("builtin")
    def simplify(
        self,
        out res: Ratio[Self.N // Self._GCD, Self.D // Self._GCD, Self.suffix],
    ):
        return type_of(res)()
