# ChronoFlare

A [`std::chrono::duration`](https://en.cppreference.com/w/cpp/chrono/duration) inspired time interval library.

## Usage

```mojo
from chronoflare import *


def sleep_seconds(wait: Seconds):
    ...


def main():
    var s = Seconds(10)
    sleep_seconds(s)

    # Coarser units convert implicitly to finer ones...
    sleep_seconds(Minutes(2))
    # ...but finer to coarser needs an explicit cast.
    # sleep_seconds(Milliseconds(10000))  # Fails to compile
    sleep_seconds(Milliseconds(10000).cast[To=Seconds.R]())

    # Arithmetic on mixed units returns the finer unit.
    var added = Seconds(10) + Minutes(1)  # Seconds(70)
    var scaled = Seconds(10) * 3  # Seconds(30)

    # Durations default to `DType.int`; pass a dtype to change the storage.
    var precise = Seconds[DType.float64](1.5)

    print(added, scaled, precise)  # 70s 30s 1.5s

    # Custom time interval: a ratio of seconds with an optional suffix.
    comptime HalfDay = Time[Ratio[86400 // 2, 1, "HD"]()]
    print(HalfDay(3))  # 3HD
```

Built-in units: `NanoSeconds`, `MicroSeconds`, `Milliseconds`, `Seconds`,
`Minutes`, `Hours`, `Days`, `Weeks`, `Months` and `Years`.

See [docs/known_issues.md](docs/known_issues.md) for current limitations,
including cases where conversions lose precision.

## Development

Requires [pixi](https://pixi.sh). The project tracks the latest Mojo nightly.

```bash
pixi run test
```
