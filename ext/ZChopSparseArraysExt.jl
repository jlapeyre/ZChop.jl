module ZChopSparseArraysExt

using ZChop: ZChop
using SparseArrays: SparseArrays, SparseMatrixCSC, SparseVector, nonzeros

# Process only the stored entries. Structural zeros are left alone, which gives the same
# result as visiting every entry, because `zchop` and `nchop` map zero to zero.
# Stored entries that become zero remain stored. Use `SparseArrays.dropzeros!` to remove them.
function ZChop.applyf!(func::F, A::Union{SparseMatrixCSC, SparseVector}, args...; kwargs...) where {F}
    nz = nonzeros(A)
    @inbounds for i in eachindex(nz)
        nz[i] = ZChop.applyf!(func, nz[i], args...; kwargs...)
    end
    return A
end

ZChop._copy(A::Union{SparseMatrixCSC{<:Number}, SparseVector{<:Number}}) = copy(A)

end # module ZChopSparseArraysExt
