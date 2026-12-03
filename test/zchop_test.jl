using SparseArrays

@testset "default_eps and default_digits" begin
    @test ZChop.default_eps(1.0) == 100 * eps(Float64)
    @test ZChop.default_eps(1f0) == 100 * eps(Float32)
    @test ZChop.default_eps(Float16(1)) == 100 * eps(Float16)
    @test ZChop.default_eps(1) == ZChop.default_eps(1.0)
    @test ZChop.default_eps(1//2) == ZChop.default_eps(1.0)
    @test ZChop.default_eps(BigFloat(1; precision=100)) == 100 * eps(BigFloat(1; precision=100))
    @test ZChop.default_digits(1.0) == 14
    @test ZChop.default_digits(1f0) == 5
end

@testset "zchop numbers" begin
    @test zchop(1.0) === 1.0
    @test zchop(1e-15) === 0.0
    @test zchop(-1e-15) === 0.0
    @test zchop(3e-14) === 3e-14
    @test zchop(1f-6) === 0f0
    @test zchop(1f-4) === 1f-4
    @test zchop(1) === 1
    @test zchop(1, 3) === 0
    @test zchop(true) === true
    @test zchop(false) === false
    @test zchop(1e-10, 1e-8) === 0.0
    @test zchop(Inf) === Inf
    @test zchop(BigInt(1), 3) == 0
    @test zchop(BigFloat(10)^-80) == 0
    @test zchop(BigFloat(10)^-70) != 0 # default threshold for BigFloat is much smaller
    if Int != Int32
        @test zchop(1//10^15) == 0//1
    end
    @test zchop(pi) === float(pi)
    @test zchop(pi, 4) === 0.0
    @test zchop(missing) === missing
end

@testset "NaN" begin
    @test isnan(zchop(NaN))
    @test isnan(real(zchop(complex(NaN, 1.0))))
    @test isnan(imag(zchop(complex(1.0, NaN))))
end

@testset "complex" begin
    @test zchop(complex(1, 1e-15)) === complex(1.0, 0.0)
    @test zchop(complex(1e-15, 1)) === complex(0.0, 1.0)
    @test zchop(complex(1f0, 1f-6)) === complex(1f0, 0f0)
    za = [complex(1, 1e-15), complex(1e-15, 1)]
    zza = [complex(1.0, 0.0), complex(0.0, 1.0)]
    @test zchop(za) == zza
    @test zchop((za, za)) == (zza, zza)
    @test zchop([za za]) == [zza zza]
end

@testset "unsupported types throw" begin
    @test_throws MethodError zchop("cat")
    @test_throws MethodError zchop(:a)
    @test_throws MethodError zchop(Any[1e-16, "cat"])
    @test_throws MethodError zchop(:(1 + 1e-16))
    @test_throws MethodError zchop(Set([1e-16]))
    @test_throws MethodError zchop(1e-16 => 2.0)
    @test_throws MethodError zchop(nothing)
    @test_throws MethodError zchop()
    @test_throws MethodError zchop!(1.0)
    @test_throws MethodError zchop!((1.0, 2.0))
    @test_throws MethodError nchop("cat")
    @test_throws MethodError nchop!(1.0)
end

struct NumberSubtype <: Number end

@testset "unsupported Number subtype throws" begin
    @test_throws MethodError zchop(NumberSubtype())
    @test_throws MethodError nchop(NumberSubtype())
end

@testset "arrays" begin
    @test zchop([1e-16, 1.0]) == [0.0, 1.0]
    @test zchop(Any[1e-16, 1.0]) == [0.0, 1.0]
    m = [[1.0, 2.0, 1e-16] [3.0, 4.0, 5.0]]
    @test zchop(m) == [[1.0, 2.0, 0.0] [3.0, 4.0, 5.0]]
    @test zchop(BigFloat[1e-15, 1], 1e-14) == BigFloat[0, 1]
    @test zchop([true, false]) == [true, false]
    @test zchop([1e-16, missing]) isa Vector{Union{Missing, Float64}}
    @test isequal(zchop([1e-16, missing]), [0.0, missing])
    @test zchop([pi, 1.0]) == [float(pi), 1.0]
    @test zchop(Float32[1f-6, 1]) == Float32[0, 1]
    b = collect(1:5) * 1e-15
    c = zchop(b)
    @test b[1] == 1e-15 # not mutated
    @test zchop!(b) === b
    @test c == b == zeros(5)
end

@testset "ranges" begin
    r = 1e-16:1.0:3
    @test zchop(r) == [0.0, 1.0, 2.0, 3.0]
    @test r[1] == 1e-16
    @test zchop(1:3, 2) == [0, 0, 3]
    @test nchop(1.0+1e-16:1.0:3) == [1.0, 2.0, 3.0]
end

@testset "views" begin
    a = [1e-16, 1.0, 1e-16]
    zchop!(view(a, 1:2))
    @test a == [0.0, 1.0, 1e-16]
end

@testset "nested arrays" begin
    x = [1e-15, 2.0]
    y = [2e-16, 3.0]
    m = [x, y]
    r = zchop(m)
    @test r == [[0.0, 2.0], [0.0, 3.0]]
    @test x == [1e-15, 2.0] # not mutated
    @test zchop!(m) === m
    @test x == [0.0, 2.0] # mutated in place
    @test y == [0.0, 3.0]
end

@testset "tuples and NamedTuples" begin
    @test zchop((1e-15, 1, 1)) === (0.0, 1, 1)
    @test @inferred(zchop((1e-16, 2))) === (0.0, 2)
    @test @inferred(zchop((1e-16, 2.0f0, 1e-16 + 1im))) === (0.0, 2.0f0, 0.0 + 1.0im)
    @test zchop((a=1e-15, b=2.0)) === (a=0.0, b=2.0)
    @test @inferred(zchop((a=1e-15, b=2))) === (a=0.0, b=2)
    x = [1e-15, 2.0]
    t = (x, (a=1e-16, b=[1e-16]))
    r = zchop(t)
    @test r[1] == [0.0, 2.0]
    @test r[2].b == [0.0]
    @test x == [1e-15, 2.0]
    # zchop! on an array of tuples replaces the tuples
    v = [(1e-16, 1.0), (2.0, 2e-16)]
    @test zchop!(v) === v
    @test v == [(0.0, 1.0), (2.0, 0.0)]
end

@testset "Dict" begin
    d = Dict(0 => 1e-15, 1 => 1e-8)
    @test zchop(d) == Dict(0 => 0.0, 1 => 1e-8)
    @test d[0] == 1e-15
    @test zchop!(d) === d
    @test d == Dict(0 => 0.0, 1 => 1e-8)
    # keys are not chopped
    @test zchop(Dict(1e-16 => 1e-16)) == Dict(1e-16 => 0.0)
    # nested
    v = [1e-16, 1.0]
    d = Dict(:a => v, :b => (2e-16, 2.0))
    r = zchop(d)
    @test r[:a] == [0.0, 1.0]
    @test v == [1e-16, 1.0]
    zchop!(d)
    @test v == [0.0, 1.0]
    @test d[:b] == (0.0, 2.0)
    # Dict in array
    v = [Dict(:a => 1e-16)]
    zchop!(v)
    @test v[1][:a] == 0.0
    # AbstractDict that is not a Dict
    d = IdDict(0 => 1e-15, 1 => 1e-8)
    r = zchop(d)
    @test r isa IdDict
    @test r[0] == 0.0 && r[1] == 1e-8
    zchop!(d)
    @test d[0] == 0.0 && d[1] == 1e-8
end

@testset "rtol" begin
    @test zchop([1e6, 1e-5]; rtol=1e-10) == [1e6, 0.0]
    @test zchop([1e6, 1e-3]; rtol=1e-10) == [1e6, 1e-3]
    # rtol uses the largest finite absolute value; Inf and NaN are ignored
    r = zchop([1e6, 1e-5, Inf, NaN]; rtol=1e-10)
    @test r[1:3] == [1e6, 0.0, Inf]
    @test isnan(r[4])
    # with rtol, the default absolute threshold is zero
    @test zchop([1e-20, 1e-30]; rtol=1e-5) == [1e-20, 0.0]
    # eps and rtol together: the larger threshold is used
    @test zchop([1.0, 1e-5, 1e-3], 1e-4; rtol=1e-6) == [1.0, 0.0, 1e-3]
    @test zchop([1.0, 1e-5, 1e-3], 1e-6; rtol=1e-2) == [1.0, 0.0, 0.0]
    # complex: scale is the largest abs of the complex numbers
    @test zchop([3.0 + 4.0im, 1e-6 + 1.0im]; rtol=1e-5) == [3.0 + 4.0im, 0.0 + 1.0im]
    # scale is computed over the whole nested structure
    @test zchop(([1e6], [1e-5, 1.0]); rtol=1e-10) == ([1e6], [0.0, 1.0])
    @test zchop((a=1e6, b=1e-5); rtol=1e-10) == (a=1e6, b=0.0)
    @test zchop(Dict(:a => 1e6, :b => 1e-5); rtol=1e-10) == Dict(:a => 1e6, :b => 0.0)
    a = [1e6, 1e-5]
    @test zchop!(a; rtol=1e-10) === a
    @test a == [1e6, 0.0]
    d = Dict(:a => 1e6, :b => 1e-5)
    zchop!(d; rtol=1e-10)
    @test d[:b] == 0.0
    @test zchop(Float64[]; rtol=1e-3) == Float64[]
    # missing is ignored when computing the scale
    @test isequal(zchop([1e6, 1e-5, missing]; rtol=1e-10), [1e6, 0.0, missing])
end

@testset "nchop numbers" begin
    @test nchop(1.0) === 1.0
    @test nchop(1.0 + 1e-16) === 1.0
    @test nchop(1e-16) === 0.0
    @test nchop(1f0 + 1f-6) === 1f0
    @test nchop(1) === 1
    @test nchop(true) === true
    @test nchop(BigInt(10)^30) == BigInt(10)^30
    @test nchop(pi; digits=3) == 3.142
    @test nchop(missing) === missing
    x = 0.34950394582398472374294723
    @test nchop(x; digits=3) == 0.35
    @test nchop(x; digits=4) == 0.3495
    @test nchop(123.456; sigdigits=2) == 120.0
    @test nchop(123.456; digits=1, sigdigits=2) == 120.0
    @test nchop(1.25, RoundUp; digits=1) == 1.3
    @test nchop(complex(1.0 + 1e-15, 2.0 - 1e-15)) === complex(1.0, 2.0)
end

@testset "nchop containers" begin
    @test nchop((1., 2., 3. + 1e-16)) === (1., 2., 3.)
    @test nchop((a=1.0 + 1e-15, b=1)) === (a=1.0, b=1)
    v = [1., 2., 123. + 1e-5]
    @test nchop(v; sigdigits=5)[3] == 123.0
    @test nchop(v; digits=5)[3] == 123.00001
    @test nchop(v; digits=4)[3] == 123.0
    @test nchop([1, 2]) == [1, 2]
    @test nchop(Dict(:a => 1.0 + 1e-15)) == Dict(:a => 1.0)
    d = Dict(:a => [1.0 + 1e-15])
    nchop!(d)
    @test d[:a] == [1.0]
    # AbstractDict that is not a Dict
    d = IdDict(:a => 1.0 + 1e-15, :b => [2.0 + 1e-15])
    @test nchop!(d) === d
    @test d[:a] == 1.0 && d[:b] == [2.0]
end

@testset "nchop nested mutation" begin
    x = [1.0 + 1e-15, 2.0 - 1e-16]
    y = [1e4 + 1e-15, 3e4 - 1e-16]
    m = [x, y]
    m1 = [[1.0, 2.0], [1e4, 3e4]]
    @test nchop(m) == m1
    @test m != m1
    @test nchop!(m) === m
    @test m == m1
    @test x == [1.0, 2.0]
end

@testset "inference" begin
    @test @inferred(zchop([1e-16])) == [0.0]
    @test @inferred(zchop([1e-16], 1e-10)) == [0.0]
    @test @inferred(zchop([[1e-16]])) == [[0.0]]
    @test @inferred(nchop([1.0])) == [1.0]
    @test @inferred(zchop(1e-16 + 0im)) === 0.0 + 0.0im
end

@testset "sparse" begin
    A = sparse([1.0 1e-16; 0.0 1.0])
    B = zchop(A)
    @test B isa SparseMatrixCSC{Float64}
    @test B == [1.0 0.0; 0.0 1.0]
    @test nnz(B) == 2 # zeroed entries are dropped
    @test A[1, 2] == 1e-16
    @test zchop!(A) === A
    @test A == [1.0 0.0; 0.0 1.0]
    @test nnz(A) == 2
    @test zchop(sparse([1e6 1e-5]); rtol=1e-10) == [1e6 0.0]
    v = sparsevec([1e-16, 0.0, 1.0])
    @test zchop(v) isa SparseVector
    @test zchop(v) == [0.0, 0.0, 1.0]
    @test nnz(zchop(v)) == 1
    s = nchop(sparse([1.0 + 1e-15, 1e-16, 2.0]))
    @test s == sparsevec([1.0, 0.0, 2.0])
    @test nnz(s) == 2
    @test zchop([sparse([1e-16 1.0])])[1] == [0.0 1.0]
end
