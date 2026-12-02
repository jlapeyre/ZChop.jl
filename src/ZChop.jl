"""
The `ZChop` module provides the functions `zchop`, `zchop!`, `nchop`, and `nchop!`.
"""
module ZChop

export zchop, zchop!
export nchop, nchop!

"""
    ZEPS::Float64

The default lower threshold for a number to be replaced by zero by `zchop`.
Not exported; refer to it as `ZChop.ZEPS`.
"""
const ZEPS = 1e-14

"""
    NDIGITS::Int

The default number of digits passed to `round` by `nchop`.
Not exported; refer to it as `ZChop.NDIGITS`.
"""
const NDIGITS = 14

# Values that are never descended into.
const PassAtom = Union{AbstractString, AbstractChar, Symbol, Number}

#### _copy

# Copy made by the non-mutating functions before calling the mutating ones.
_copy(x) = deepcopy(x)
_copy(x::PassAtom) = x
_copy(x::Array{<:Number}) = copy(x)
_copy(x::AbstractRange) = x # Immutable. `applyf!` returns a new array.

#### applyf!

"""
    applyf!(func, x, args...; kwargs...)

Apply `func(y, args...; kwargs...)` to each number `y` in `x`, recursing into containers.

Mutable containers (arrays, dicts, sets) are modified in place and returned.
For immutable values a transformed value is returned, so callers must use the return value.

`zchop!` and `nchop!` are implemented by `applyf!`. To support a new container type
for `zchop`, `zchop!`, `nchop`, and `nchop!`, add a method for `ZChop.applyf!`.
"""
function applyf! end

applyf!(func::F, x::Union{Real, Complex}, args...; kwargs...) where {F} = func(x, args...; kwargs...)
applyf!(func::F, x::Irrational, args...; kwargs...) where {F} = applyf!(func, float(x), args...; kwargs...)
applyf!(func::F, x::PassAtom, args...; kwargs...) where {F} = x

function applyf!(func::F, a::AbstractArray, args...; kwargs...) where {F}
    @inbounds for i in eachindex(a)
        a[i] = applyf!(func, a[i], args...; kwargs...)
    end
    return a
end

# Ranges can't be mutated. Return a new array instead.
applyf!(func::F, r::AbstractRange, args...; kwargs...) where {F} = map(y -> applyf!(func, y, args...; kwargs...), r)

function applyf!(func::F, dict::AbstractDict, args...; kwargs...) where {F}
    # Collect keys first, so that we never iterate over a dict while writing to it.
    for k in collect(keys(dict))
        dict[k] = applyf!(func, dict[k], args...; kwargs...)
    end
    return dict
end

function applyf!(func::F, dict::Dict, args...; kwargs...) where {F}
    map!(v -> applyf!(func, v, args...; kwargs...), values(dict))
    return dict
end

# Elements may change, and so must be rehashed.
function applyf!(func::F, s::AbstractSet, args...; kwargs...) where {F}
    new = empty(s)
    for v in s
        push!(new, applyf!(func, v, args...; kwargs...))
    end
    empty!(s)
    union!(s, new)
    return s
end

applyf!(func::F, x::Tuple, args...; kwargs...) where {F} = map(y -> applyf!(func, y, args...; kwargs...), x)

# Required, because the fallback below would return a `Tuple`.
function applyf!(func::F, nt::NamedTuple, args...; kwargs...) where {F}
    names = keys(nt)
    vals = map(v -> applyf!(func, v, args...; kwargs...), values(nt))
    return NamedTuple{names}(vals)
end

applyf!(func::F, x::Expr, args...; kwargs...) where {F} = Expr(x.head, applyf!(func, x.args, args...; kwargs...)...)
applyf!(func::F, x::Base.Generator, args...; kwargs...) where {F} = (applyf!(func, y, args...; kwargs...) for y in x)

# Fallback. Note that this returns a new collection, typically an `Array`, for an iterable `x`.
applyf!(func::F, x, args...; kwargs...) where {F} = Base.isiterable(typeof(x)) ? map(y -> applyf!(func, y, args...; kwargs...) , x) : x

#### _applyf

# Non-mutating version of `applyf!`. `f` is a function of one argument; the caller binds any
# further arguments in a closure.
# `f::F ... where {F}` (here and in `applyf!`) forces specialization on `f`. Julia does not specialize on a
# function argument that is only passed to another function. Without it, nested containers are much slower.
# The fallback copies `x` and calls `applyf!`.
# Methods for common containers build the result directly, which is faster than copying and then mutating.
_applyf(f::F, x) where {F} = applyf!(f, _copy(x))

function _applyf(f::F, a::Array) where {F}
    b = similar(a)
    @inbounds for i in eachindex(a, b)
        b[i] = _applyf(f, a[i])
    end
    return b
end

# A separate method, so that the common case of nested numeric arrays is not a
# recursive call to the same method, which Julia compiles less efficiently.
_applyf(f::F, a::Array{<:Number}) where {F} = applyf!(f, copy(a))

_applyf(f::F, x::Tuple) where {F} = map(y -> _applyf(f, y), x)
_applyf(f::F, nt::NamedTuple) where {F} = NamedTuple{keys(nt)}(map(v -> _applyf(f, v), values(nt)))

#### zchop, zchop!

_zchop(x::Real, eps::Real=ZEPS) = isnan(x) ? x : (abs(x) > eps ? x : zero(x))
_zchop(x::Complex, eps::Real=ZEPS) = complex(_zchop(real(x), eps), _zchop(imag(x), eps))

"""
    zchop(x, eps::Real=ZChop.ZEPS)

Replace numbers with `abs(x) <= eps` by zero. Return a new object; `x` is not modified.

Acts recursively on arrays (including ranges and sparse arrays), tuples, `NamedTuple`s, dicts (values only, not keys),
sets, generators, and `Expr`. For `Complex` numbers, the real and imaginary parts are processed independently.
`NaN` is left unchanged. `Irrational` numbers, such as `pi`, are converted to floating point.
Non-numeric atoms (strings, symbols, chars, types) are left unchanged.

See also `zchop!`, `nchop`, `nchop!`.
"""
zchop(x::Any, eps::Real=ZEPS) = _applyf(y -> _zchop(y, eps), x)

"""
    zchop!(x, eps::Real=ZChop.ZEPS)

In-place version of `zchop`.

Mutable containers (arrays, dicts, sets) are modified in place, including those nested in other containers.
For immutable values (numbers, tuples, ranges, generators, etc.) a new value is returned,
so use the return value: `x = zchop!(x)`.
"""
zchop!(x, eps::Real=ZEPS) = applyf!(_zchop, x, eps)

#### nchop, nchop!

"""
    nchop!(x, args...; digits=ZChop.NDIGITS, sigdigits=nothing, kwargs...)

Mutating version of `nchop`.

Mutable containers are modified in place. For immutable values a new value is returned,
so use the return value: `x = nchop!(x)`.

See also `zchop` and `zchop!`.
"""
function nchop!(x, args...; digits=NDIGITS, sigdigits=nothing, kwargs...)
    sigdigits === nothing || (digits = nothing)
    return applyf!(round, x, args...; digits=digits, sigdigits=sigdigits, kwargs...)
end

"""
    nchop(x, args...; digits=ZChop.NDIGITS, sigdigits=nothing, kwargs...)

Round `x` if it is a number, or elements in `x` if it is a, possibly nested, container.
`x` is not modified. Containers are handled as in `zchop`.

`args` and `kwargs` are passed to `round`. For example, `nchop(x, RoundUp; digits=3)`.
If `sigdigits` is given, then `digits` is ignored.

Passing a type, for example `Int`, as the first argument to `round` is not supported.
Note that integers are returned as floating point numbers.

See also `zchop`, `zchop!`, and `nchop!`.
"""
function nchop(x, args...; digits=NDIGITS, sigdigits=nothing, kwargs...)
    # Don't reassign `digits`. A captured variable that is reassigned is boxed, which is slow.
    _digits = sigdigits === nothing ? digits : nothing
    return _applyf(y -> round(y, args...; digits=_digits, sigdigits=sigdigits, kwargs...), x)
end

end # module ZChop
