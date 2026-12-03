# ZChop

*Replace tiny numbers with zero, or round numbers*

[![Build Status](https://github.com/jlapeyre/ZChop.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/jlapeyre/ZChop.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/jlapeyre/ZChop.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/jlapeyre/ZChop.jl)
[![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)

`zchop` replaces numbers that are close to zero by zero. It is meant for cleaning up results that
should be zero, but are not quite because of floating point error. `nchop` rounds numbers.

Both act on numbers and, recursively, on arrays, tuples, `NamedTuple`s, and dictionary values.
They are meant mainly for convenience at the REPL or in a notebook, but `zchop` is also efficient
enough to use in functions.

## Installation

```julia
pkg> add ZChop
```

Requires Julia 1.10 or later.

## Functions

- `zchop(x, eps=nothing; rtol=0)`: replace numbers `y` with `abs(y) <= eps` by zero.
- `zchop!(x, eps=nothing; rtol=0)`: the same, modifying the array or dictionary `x` in place.
- `nchop(x, args...; digits=nothing, sigdigits=nothing, kwargs...)`: round numbers using `round`.
- `nchop!(x, args...; digits=nothing, sigdigits=nothing, kwargs...)`: the same, modifying `x` in place.

### Default threshold

If `eps` is not given, the threshold depends on the type of each number: it is `100 * eps(T)` for
floating point type `T`. This is `2.2e-14` for `Float64` and `1.2e-5` for `Float32`.
For integers and rationals, the value for `Float64` is used. See `ZChop.default_eps`.

Similarly, the default number of digits used by `nchop` is `14` for `Float64` and `5` for `Float32`.
See `ZChop.default_digits`.

### Relative threshold

With `rtol`, the threshold is relative to the largest finite absolute value of all numbers in `x`.
The threshold is `max(eps, rtol * m)`, where `m` is that value. With `rtol`, the default for `eps` is zero.

## Examples

```julia
julia> using ZChop

julia> zchop(1e-15)
0.0

julia> zchop(complex(1.0, 1e-15))
1.0 + 0.0im

julia> zchop(1f-6)
0.0f0

julia> zchop([1.0, 1e-15, 1e-3], 1e-2)
3-element Vector{Float64}:
 1.0
 0.0
 0.0

julia> zchop([1e6, 1e-5, 2.0]; rtol=1e-10)
3-element Vector{Float64}:
 1.0e6
 0.0
 2.0

julia> zchop((a = 1e-15, b = 2.0))
(a = 0.0, b = 2.0)

julia> zchop([[1e-16, 1.0], [2.0, 3e-15]])
2-element Vector{Vector{Float64}}:
 [0.0, 1.0]
 [2.0, 0.0]

julia> zchop(Dict(0 => 1e-15, 1 => 1e-8))
Dict{Int64, Float64} with 2 entries:
  1 => 1.0e-8
  0 => 0.0

julia> zchop(pi), zchop(pi, 4)
(3.141592653589793, 0.0)
```

```julia
julia> using FFTW

julia> res = ifft(fft([2,1,1,0,0,0,0]))
7-element Vector{ComplexF64}:
                    2.0 + 0.0im
                    1.0 + 0.0im
                    1.0 + 0.0im
  1.527827807198305e-17 + 0.0im
  5.727136726909545e-18 + 0.0im
                    0.0 + 0.0im
 -6.344131569286608e-17 + 0.0im

julia> zchop(res)
7-element Vector{ComplexF64}:
 2.0 + 0.0im
 1.0 + 0.0im
 1.0 + 0.0im
 0.0 + 0.0im
 0.0 + 0.0im
 0.0 + 0.0im
 0.0 + 0.0im
```

```julia
julia> res = exp.((1:4) * im * pi)
4-element Vector{ComplexF64}:
 -1.0 + 1.2246467991473532e-16im
  1.0 - 2.4492935982947064e-16im
 -1.0 + 3.6739403974420594e-16im
  1.0 - 4.898587196589413e-16im

julia> zchop(res)
4-element Vector{ComplexF64}:
 -1.0 + 0.0im
  1.0 + 0.0im
 -1.0 + 0.0im
  1.0 + 0.0im
```

For sparse arrays, entries that become zero are no longer stored.

```julia
julia> using SparseArrays

julia> a = sparse([[1.0, 1e-16] [1e-16, 1.0]])
2×2 SparseMatrixCSC{Float64, Int64} with 4 stored entries:
 1.0      1.0e-16
 1.0e-16  1.0

julia> zchop(a)
2×2 SparseMatrixCSC{Float64, Int64} with 2 stored entries:
 1.0   ⋅
  ⋅   1.0
```

`zchop` only replaces numbers that are close to zero. `nchop` rounds all numbers.

```julia
julia> nchop(1.0 + 1e-15)
1.0

julia> nchop([pi, 2.0]; digits=3)
2-element Vector{Float64}:
 3.142
 2.0

julia> nchop(123.456; sigdigits=2)
120.0

julia> x = [7.401486830834377e-17 + 3.700743415417188e-17im
              0.9999999999999997 + 1.0000000000000002im
         -1.0177044392397268e-16 - 6.476300976980079e-17im];

julia> nchop(x)
3-element Vector{ComplexF64}:
  0.0 + 0.0im
  1.0 + 1.0im
 -0.0 - 0.0im
```

## Details

- `zchop` and `nchop` return a new object and do not modify `x`.
- `zchop!` and `nchop!` modify arrays and dictionaries in place, including arrays and dictionaries nested in them.
  Tuples nested in them are replaced by new tuples.
- Only dictionary values are processed, not keys.
- The type of the numbers is preserved. For instance, complex numbers with imaginary part near zero
  are not replaced with real numbers.
  `Irrational` numbers, such as `pi`, are converted to floating point.
- `NaN` and `missing` are returned unchanged.
- `nchop` returns integers unchanged.
- Ranges are returned as `Vector`s.
- Other values, for example strings, sets, or number types other than `Real` and `Complex`, throw a `MethodError`.
- Passing a type as the first argument to `round`, as in `round(Int, x)`, is not supported by `nchop`.

### Other containers

Use the usual Julia idioms for containers that are not supported directly:

```julia
Set(zchop(x) for x in s)           # Set
(zchop(x) for x in g)              # Lazy generator
zchop(p.first) => zchop(p.second)  # Pair
```

### Supporting other number types

To support another number type, define methods for `ZChop.zchop(x::MyType, eps=nothing)` and
`ZChop.nchop(x::MyType, args...; kwargs...)`. The container methods then work for your type as well.

## Changes in version 1.0

Version 1.0 has breaking changes. In earlier versions, `zchop` and `nchop` recursed into almost anything,
and returned values they could not handle unchanged.

- The default threshold depends on the number type (`100 * eps(T)`), rather than being `1e-14` for all types.
  For `Float64` it changes from `1e-14` to `2.2e-14`. `ZChop.ZEPS` and `ZChop.NDIGITS` are removed.
  Use `ZChop.default_eps` and `ZChop.default_digits`.
- `zchop` and `nchop` no longer recurse into `Set`, `Expr`, generators, `Pair`, or other iterable objects.
- Strings, symbols, and other non-numbers throw a `MethodError`, rather than being returned unchanged.
  This includes non-numbers inside arrays. Number types other than `Real` and `Complex` also throw.
- `zchop!` and `nchop!` work only on arrays and dictionaries. Use `zchop` for immutable values.
- `nchop` returns integers unchanged. Previously they were converted to floating point.
- For sparse arrays, entries that become zero are dropped.
- `ZChop.applyf!` is removed. To support a new type, add methods to `zchop` and `nchop`.
- New: the keyword argument `rtol`.

## Testing

```julia
pkg> test ZChop
```

The test suite includes Aqua checks.

## License

MIT
