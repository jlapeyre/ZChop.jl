"""
    ZChop

Replace small numbers with zero (`zchop`, `zchop!`), or round numbers (`nchop`, `nchop!`).

The functions act on numbers, and recursively on arrays, tuples, `NamedTuple`s, and the values of dictionaries.
"""
module ZChop

export zchop, zchop!
export nchop, nchop!

@static if VERSION >= v"1.11"
    eval(Expr(:public, :default_eps, :default_digits))
end

# Threshold argument. `nothing` means use `default_eps` for each number.
const Eps = Union{Real, Nothing}

#### Defaults

"""
    ZChop.default_eps(x)

Return the default threshold used by `zchop` for the number `x`.

This is `100 * eps(T)` for floating point type `T`. For example, `2.22e-14` for `Float64`
and `1.19f-5` for `Float32`. For `BigFloat`, the precision of `x` is used.
For other `Real` types, for example integers and rationals, the value for `Float64` is used.
For complex numbers, the real and imaginary parts are handled separately.
"""
default_eps(x::AbstractFloat) = 100 * eps(typeof(x))
default_eps(x::BigFloat) = 100 * eps(BigFloat(1; precision=precision(x)))
default_eps(x::Real) = default_eps(1.0)

"""
    ZChop.default_digits(x)

Return the default number of digits used by `nchop` for the number `x`.

This is `-log10(ZChop.default_eps(x))`, rounded to the nearest integer.
For example, `14` for `Float64` and `5` for `Float32`.
"""
default_digits(x::Real) = round(Int, -log10(default_eps(x)))

#### rtol

# Largest finite absolute value of the numbers in `x`. Used as the scale for `rtol`.
_maxabs(x::Number) = (a = float(abs(x)); isfinite(a) ? a : zero(a))
_maxabs(x::Union{AbstractArray, Tuple, NamedTuple}) = mapreduce(_maxabs, max, x; init=0.0)
_maxabs(d::AbstractDict) = mapreduce(_maxabs, max, values(d); init=0.0)
_maxabs(x) = 0.0 # Includes `missing`. Unsupported types are reported by `zchop`.

# Threshold when `rtol` is nonzero.
_rthreshold(x, eps::Eps, rtol::Real) = max(eps === nothing ? 0 : eps, rtol * _maxabs(x))

#### zchop

"""
    zchop(x, eps=nothing; rtol=0)

Replace numbers `y` with `abs(y) <= eps` by zero.

If `eps` is `nothing`, then the threshold for each number `y` is `ZChop.default_eps(y)`.
This is `100 * eps(T)` for floating point type `T`.

`x` may be a number, or an array, tuple, `NamedTuple`, or dictionary whose elements (values for a dictionary)
are numbers or are themselves such containers. The result is a new object; `x` is not modified.
Use `zchop!` to modify arrays and dictionaries in place.

For complex numbers, the real and imaginary parts are processed separately.
`NaN` and `missing` are returned unchanged. `Irrational` numbers, such as `pi`, are converted to floating point.
Other values, such as strings, throw a `MethodError`.

Sparse arrays from `SparseArrays` are supported. Entries that become zero are no longer stored.

# Relative tolerance

If `rtol` is nonzero, the threshold is `max(eps, rtol * m)`, where `m` is the largest finite absolute value of
all numbers in `x`. In this case `eps=nothing` means `eps=0`.

# Examples

```jldoctest
julia> zchop(1e-15)
0.0

julia> zchop([1.0, 1e-15, 1e-15im])
3-element Vector{ComplexF64}:
 1.0 + 0.0im
 0.0 + 0.0im
 0.0 + 0.0im

julia> zchop([1e6, 1e-5]; rtol=1e-10)
2-element Vector{Float64}:
 1.0e6
 0.0
```

See also `zchop!`, `nchop`, `ZChop.default_eps`.

# Extended help

To support another number type, define `ZChop.zchop(x::MyType, eps=nothing)`.
"""
function zchop end

zchop(x::Real, eps::Eps=nothing) = isnan(x) ? x : (abs(x) > _eps(x, eps) ? x : zero(x))
zchop(x::Irrational, eps::Eps=nothing) = zchop(float(x), eps)
zchop(x::Complex, eps::Eps=nothing) = complex(zchop(real(x), eps), zchop(imag(x), eps))
zchop(::Missing, eps::Eps=nothing) = missing

_eps(x, ::Nothing) = default_eps(x)
_eps(x, eps::Real) = eps

const Container = Union{AbstractArray, Tuple, NamedTuple, AbstractDict}

# Containers call `_zchop` and `_zchop!` with the threshold. Branching on `rtol` here, rather than
# computing a threshold of type `Union{Nothing, Float64}`, keeps the calls type stable.
zchop(x::Container, eps::Eps=nothing; rtol::Real=0) =
    iszero(rtol) ? _zchop(x, eps) : _zchop(x, _rthreshold(x, eps, rtol))

_zchop(x::Union{AbstractArray, Tuple, NamedTuple}, th) = map(y -> zchop(y, th), x)

function _zchop(d::AbstractDict, th)
    result = copy(d)
    for (k, v) in d
        result[k] = zchop(v, th)
    end
    return result
end

#### zchop!

"""
    zchop!(x, eps=nothing; rtol=0)

Like `zchop`, but modify the array or dictionary `x` in place, and return `x`.

Arrays and dictionaries nested in `x` are also modified in place.
Tuples in `x` are replaced by new tuples.
"""
function zchop! end

zchop!(x::Union{AbstractArray, AbstractDict}, eps::Eps=nothing; rtol::Real=0) =
    iszero(rtol) ? _zchop!(x, eps) : _zchop!(x, _rthreshold(x, eps, rtol))

function _zchop!(x::AbstractArray, th)
    @inbounds for i in eachindex(x)
        x[i] = _zchop!(x[i], th)
    end
    return x
end

function _zchop!(d::AbstractDict, th)
    for k in collect(keys(d))
        d[k] = _zchop!(d[k], th)
    end
    return d
end

function _zchop!(d::Dict, th)
    map!(v -> _zchop!(v, th), values(d))
    return d
end

# Elements that are not mutable containers are replaced by new values.
_zchop!(x, th) = zchop(x, th)

#### nchop

"""
    nchop(x, args...; digits=nothing, sigdigits=nothing, kwargs...)

Round numbers in `x` using `round`.

`x` may be a number or a container, as for `zchop`. `x` is not modified.
Use `nchop!` to modify arrays and dictionaries in place.

`args` and `kwargs` are passed to `round`, for example `nchop(x, RoundUp; digits=3)`.
If `sigdigits` is given, it is used instead of `digits`. If neither is given, then
`digits=ZChop.default_digits(y)` for each number `y`. This is `14` for `Float64` and `5` for `Float32`.

Integers are returned unchanged. For complex numbers, the real and imaginary parts are rounded separately.
`missing` is returned unchanged. `Irrational` numbers, such as `pi`, are converted to floating point.
Other values, such as strings, throw a `MethodError`.

Passing a type as the first argument to `round`, for example `round(Int, x)`, is not supported.

# Examples

```jldoctest
julia> nchop(1.0 + 1e-15)
1.0

julia> nchop([pi, 2.0]; digits=3)
2-element Vector{Float64}:
 3.142
 2.0
```

See also `nchop!`, `zchop`, `ZChop.default_digits`.

# Extended help

To support another number type, define `ZChop.nchop(x::MyType, args...; kwargs...)`.
"""
function nchop end

function nchop(x::Real, args...; digits=nothing, sigdigits=nothing, kwargs...)
    sigdigits === nothing || return round(x, args...; sigdigits=sigdigits, kwargs...)
    d = digits === nothing ? default_digits(x) : digits
    return round(x, args...; digits=d, kwargs...)
end
nchop(x::Integer, args...; kwargs...) = x
nchop(x::Irrational, args...; kwargs...) = nchop(float(x), args...; kwargs...)
nchop(x::Complex, args...; kwargs...) = complex(nchop(real(x), args...; kwargs...), nchop(imag(x), args...; kwargs...))
nchop(::Missing, args...; kwargs...) = missing

nchop(x::Union{AbstractArray, Tuple, NamedTuple}, args...; kwargs...) = map(y -> nchop(y, args...; kwargs...), x)

function nchop(d::AbstractDict, args...; kwargs...)
    result = copy(d)
    for (k, v) in d
        result[k] = nchop(v, args...; kwargs...)
    end
    return result
end

#### nchop!

"""
    nchop!(x, args...; digits=nothing, sigdigits=nothing, kwargs...)

Like `nchop`, but modify the array or dictionary `x` in place, and return `x`.

Arrays and dictionaries nested in `x` are also modified in place.
Tuples in `x` are replaced by new tuples.
"""
function nchop! end

function nchop!(x::AbstractArray, args...; kwargs...)
    @inbounds for i in eachindex(x)
        x[i] = _nchop!(x[i], args...; kwargs...)
    end
    return x
end

function nchop!(d::AbstractDict, args...; kwargs...)
    for k in collect(keys(d))
        d[k] = _nchop!(d[k], args...; kwargs...)
    end
    return d
end

function nchop!(d::Dict, args...; kwargs...)
    map!(v -> _nchop!(v, args...; kwargs...), values(d))
    return d
end

_nchop!(x::Union{AbstractArray, AbstractDict}, args...; kwargs...) = nchop!(x, args...; kwargs...)
_nchop!(x, args...; kwargs...) = nchop(x, args...; kwargs...)

end # module ZChop
