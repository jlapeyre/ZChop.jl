module ZChopSparseArraysExt

using ZChop: ZChop, zchop, nchop
using SparseArrays: SparseArrays, SparseMatrixCSC, SparseVector, nonzeros, dropzeros!

const SparseVecOrMat = Union{SparseMatrixCSC, SparseVector}

# Process only the stored entries. Structural zeros are left alone, because
# `zchop` and `nchop` map zero to zero. Stored entries that become zero are dropped.

ZChop._maxabs(A::SparseVecOrMat) = ZChop._maxabs(nonzeros(A))

function ZChop._zchop!(A::SparseVecOrMat, th)
    nz = nonzeros(A)
    @inbounds for i in eachindex(nz)
        nz[i] = zchop(nz[i], th)
    end
    return dropzeros!(A)
end

ZChop._zchop(A::SparseVecOrMat, th) = ZChop._zchop!(copy(A), th)

function ZChop.nchop!(A::SparseVecOrMat, args...; kwargs...)
    nz = nonzeros(A)
    @inbounds for i in eachindex(nz)
        nz[i] = nchop(nz[i], args...; kwargs...)
    end
    return dropzeros!(A)
end

ZChop.nchop(A::SparseVecOrMat, args...; kwargs...) = ZChop.nchop!(copy(A), args...; kwargs...)

end # module ZChopSparseArraysExt
