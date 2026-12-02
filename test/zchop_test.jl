@testset "Set support for zchop and nchop" begin
    @test zchop(Set([1.0, 0.0, 1e-16])) == Set([1.0, 0.0])
    s = Set([1e-16, 2.0])
    r = zchop!(s)
    @test r === s
    @test s == Set([0.0, 2.0])

    @test zchop(Set([1e-16 + 1e-16im, 1 + 0im])) == Set([0 + 0im, 1 + 0im])
    @test zchop(Set([1e-16, "a"])) == Set([0.0, "a"])

    @test nchop(Set([1.2344, 1.2346, 2.0]); digits=3) == Set([1.234, 1.235, 2.0])
    @test nchop(Set([12345.6, "a"]); sigdigits=3) == Set([12300.0, "a"])
end

@testset "NaN preserved" begin
    @test isnan(zchop(NaN))
    @test isnan(real(zchop(complex(NaN, 1.0))))
    @test isnan(imag(zchop(complex(1.0, NaN))))
end

@testset "NamedTuple preserved" begin
    nt = (a=1e-15, b=2.0)
    r = zchop(nt)
    @test r == (a=0.0, b=2.0)
    @test isa(r, NamedTuple)
end

@testset "AbstractDict (IdDict) non-mutating" begin
    d = IdDict(0=>1e-15, 1=>1e-8)
    r = zchop(d)
    @test isa(r, IdDict)
    @test r[0] == 0.0 && r[1] == 1e-8
end

@testset "AbstractDict (IdDict) mutating" begin
    d = IdDict(0=>1e-15, 1=>1e-8)
    zchop!(d)
    @test d[0] == 0.0 && d[1] == 1e-8
end

@testset "basic" begin
    @test zchop(1.0) == 1.0
    @test zchop(1e-15) == 0.0
    @test zchop(1) == 1
    @test zchop(1, 3) == 0
end

@testset "complex" begin
    z1 = complex(1, 1e-15)
    zz1 = complex(1, 0.0)
    @test zchop(z1) == zz1

    z2 = complex(1e-15, 1)
    zz2 = complex(0.0, 1)
    @test zchop(z2) == zz2

    za = [z1, z2]
    zza = [zz1, zz2]
    @test zchop(za) == zza
    t = (za, za)
    @test zchop(t) == (zza, zza)
    @test zchop([za za]) == [zza zza]
end

@testset "big" begin
    @test zchop(BigFloat[1e-15, 1]) == BigFloat[0, 1]
    if Int != Int32 @test zchop(1//10^15) == 0//1 end
    @test zchop(BigInt(1)) == BigInt(1)
    @test zchop(BigInt(1), 3) == BigInt(0)
end

@testset "misc types" begin
    r = r"cat"
    @test zchop(r) == r
    @test zchop(Int) == Int
    @test zchop([true, false]) == [true, false]
    @test zchop('x') == 'x'
    # deepcopy(stdout) != stdout, so we can't test zchop this way here
    @test zchop!(stdout) == stdout
    @test zchop(Base.pi) == float(Base.pi)
    @test zchop(Base.pi, 4) == 0.0
    @test zchop(:a) == :a
    @test zchop(:(1+1)) == :(1+1)
    @test zchop(:(1+1e-16)) == :(1+0.0)
end

@testset "collections" begin
    @test zchop([1e-16, "cat"]) == [0.0, "cat"]
    m = [[1.0, 2.0, 1e-16] [3.0, 4.0, 5.0]]
    @test zchop(m) == [[1.0, 2.0, 0.0] [3.0, 4.0, 5.0]]
    @test zchop(:("cat" + [1e-16, 2.0])) == :("cat" + [0.0, 2.0])
    b = collect(1:5) * 1e-15
    c = zchop(b)
    zchop!(b)
    @test c == b
    d = (m[:, 1]...,)
    @test zchop(d) == (1.0, 2.0, 0.0)
    @test isa(zchop(d), Tuple)
    @test isa(zchop((x for x in d)), Base.Generator)
    @test (zchop((x for x in d))...,) == zchop(d)
end

struct NumberSubtype <: Number
end

@testset "Number" begin
    x = NumberSubtype()
    @test x === zchop!(x)
    @test x == zchop(x)
end

@testset "error" begin
    @test zchop((1e-15, 1, 1)) == (0.0, 1, 1)
    @test_throws MethodError zchop()
end

@testset "nested arrays" begin
    x = [1e-15, 2.0]
    y = [2e-16, 3.0]
    m = [x, y]

    x1 = [0.0, 2.0]
    y1 = [0.0, 3.0]
    m1 = [x1, y1]

    zchop!(m)
    @test x == x1
    @test y == y1
    @test m == m1

    x = [1e-15, 2.0]
    y = [2e-16, 3.0]
    m = [x, y]
    zchop(m)
    @test x != x1
    @test y != y1
    @test m != m1
end

@testset "array in tuple" begin
    x = [1e-15, 2.0]
    y = [2e-16, 3.0]
    m = (x, y)
    x1 = [0.0, 2.0]
    y1 = [0.0, 3.0]
    m1 = (x1, y1)
    zchop!(m)
    @test x == x1
    @test y == y1
    @test m == m1
end

@testset "nchop basic" begin
    @test nchop(1.0) == 1.0
    @test nchop(1.0 + 1e-16) == 1.0
    @test nchop(1e-16) == 0.0
    @test nchop((1., 2., 3. + 1e-16)) == (1., 2., 3.)

    v = [1., 2., 123. + 1e-5];
    @test nchop(v; sigdigits=5)[3] == 123.0
    @test nchop(v; digits=5)[3] == 123.00001
    @test nchop(v; digits=4)[3] == 123.0
end

@testset "nchop nested mutation" begin
    x = [1.0 + 1e-15, 2.0 - 1e-16]
    y = [1e4 + 1e-15, 3e4 - 1e-16]
    m = [x, y]

    x1 = [1.0, 2.0]
    y1 = [1e4, 3e4]
    m1 = [x1, y1]

    @test nchop(m) == m1
    @test m != m1

    @test nchop!(m) == m1
    @test m == m1
end

@testset "nchop exotic" begin
    @test nchop(:(1 + 2.000000000000001)) == :(1.0 + 2.0)
    gen = nchop(i + 1e-15 for i in 1:3)
    @test isa(gen, Base.Generator)
    @test collect(gen) == [1., 2., 3.]
end

@testset "nchop Number" begin
    x = NumberSubtype()
    @test x == nchop(x)
    @test x === nchop!(x)
end

@testset "nchop fractional" begin
    x = 0.34950394582398472374294723
    @test nchop(x; digits=3) == 0.35
    @test nchop(x; digits=4) == 0.3495
end

@testset "Dict" begin
    d = Dict(0 => 1e-15, 1 => 1e-8)
    @test zchop(d) == Dict(0 => 0.0, 1 => 1e-8)
end

@testset "Dict mutating" begin
    d = Dict(0 => 1e-15, 1 => 1e-8)
    r = zchop!(d)
    @test r === d
    @test d == Dict(0 => 0.0, 1 => 1e-8)
    # keys are not chopped
    @test zchop(Dict(1e-16 => 1e-16)) == Dict(1e-16 => 0.0)
    # nested
    d = Dict(:a => [1e-16, 1.0], :b => (2e-16, 2.0))
    v = d[:a]
    zchop!(d)
    @test v == [0.0, 1.0]
    @test d[:b] == (0.0, 2.0)
    d = Dict(:a => [1e-16, 1.0])
    @test zchop(d) == Dict(:a => [0.0, 1.0])
    @test d[:a] == [1e-16, 1.0]
end

@testset "Set does not alias or mutate input" begin
    s = Set([1.0, 2.0])
    r = zchop(s)
    @test r == s
    @test r !== s
    v = [1e-16, 1.0]
    s = Set([v])
    r = zchop(s)
    @test v == [1e-16, 1.0]
    @test collect(r)[1] == [0.0, 1.0]
    @test collect(r)[1] in r
    zchop!(s)
    @test v == [0.0, 1.0]
    @test v in s
end

@testset "ranges" begin
    r = 1e-16:1.0:3
    @test zchop(r) == [0.0, 1.0, 2.0, 3.0]
    @test r[1] == 1e-16
    @test zchop!(r) == [0.0, 1.0, 2.0, 3.0]
    @test zchop(1:3, 2) == [0, 0, 3]
    @test nchop(1.0+1e-16:1.0:3) == [1.0, 2.0, 3.0]
end

@testset "tuple inference" begin
    @test @inferred(zchop((1e-16, 2))) === (0.0, 2)
    @test @inferred(zchop((1e-16, 2.0f0, 1e-16 + 1im))) === (0.0, 2.0f0, 0.0 + 1.0im)
    @test @inferred(nchop((1.0 + 1e-16, 2.0))) === (1.0, 2.0)
end

@testset "nchop sigdigits overrides digits" begin
    @test nchop(123.456; sigdigits=2) == 120.0
    @test nchop(123.456; digits=1, sigdigits=2) == 120.0
    @test nchop(1.25, RoundUp; digits=1) == 1.3
end

# `zchop` and `nchop` build results directly for some containers.
# Check that this agrees with copying and then mutating.
@testset "non-mutating agrees with copy then mutate" begin
    inputs = Any[
        [1e-16, 1.0], Any[1e-16, 1.0], [1e-16 1; 2 3], [[1e-16, 1.0], [2e-16]], Any[1e-16, "a", [2e-16], (3e-16,)],
        (1e-16, [2e-16, 1.0], (a=1e-16, b=[3e-16])), (a=1e-16, b=(2e-16, "c")), [true, false], Int[1, 2, 3],
        [1e-16 + 1e-16im, 1.0 + 0im], BigFloat[1e-16, 1], Union{Missing, Float64}[1e-16, missing],
    ]
    for x in inputs
        x0 = deepcopy(x)
        r = zchop(x)
        @test isequal(r, zchop!(deepcopy(x)))
        @test typeof(r) == typeof(zchop!(deepcopy(x)))
        @test isequal(x, x0)
        r = zchop(x, 2)
        @test isequal(r, zchop!(deepcopy(x), 2))
        if !any(y -> y isa AbstractString, x)
            r = nchop(x; digits=3)
            @test isequal(r, nchop!(deepcopy(x); digits=3))
            @test typeof(r) == typeof(nchop!(deepcopy(x); digits=3))
            @test isequal(x, x0)
        end
    end
end

using SparseArrays

@testset "sparse" begin
    A = sparse([1.0 1e-16; 0.0 1.0])
    B = zchop(A)
    @test B isa SparseMatrixCSC{Float64}
    @test B == [1.0 0.0; 0.0 1.0]
    @test nnz(B) == 3 # zeroed entries remain stored
    @test A[1, 2] == 1e-16
    @test zchop!(A) === A
    @test A == [1.0 0.0; 0.0 1.0]
    @test nchop(sparse([1.0 + 1e-15, 0.0, 2.0])) == sparsevec([1.0, 0.0, 2.0])
    v = sparsevec([1e-16, 0.0, 1.0])
    @test zchop(v) isa SparseVector
    @test zchop(v) == [0.0, 0.0, 1.0]
    @test zchop([sparse([1e-16 1.0])])[1] == [0.0 1.0]
end
