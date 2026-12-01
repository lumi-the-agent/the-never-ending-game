# s244: Tesserae on Mantle (any GPU Mantle drives: Vulkan here, Metal on a Mac). A copy of Tesserae's
# ext/TesseraeMetalExt.jl with Mantle's LavaArray in place of MtlArray. GOTCHA (s243): no global named `dev`.
using Tesserae, Mantle
using Tesserae: GPUDevice, EltypePolicy, CastFloat32, PreserveEltype, Tensor
const Adapt = Tesserae.Adapt
const KA = Tesserae.KernelAbstractions

struct MantleDevice{P} <: GPUDevice{P} end

KA.get_backend(::MantleDevice) = Mantle.Device()
Tesserae.get_device(::Mantle.LavaDevice) = MantleDevice{CastFloat32}()
Tesserae.has_device(::MantleDevice) = true

f32(A::AbstractArray{<:AbstractFloat}) = Float32.(A)
f32(A::AbstractArray{<:Tensor{S,T,N,L}}) where {S,T<:AbstractFloat,N,L} = convert(Array{Tensor{S,Float32,N,L}}, collect(A))
f32(A::AbstractArray) = A

Adapt.adapt_storage(::MantleDevice{CastFloat32}, A::AbstractArray) = Adapt.adapt(Mantle.LavaArray, f32(A))
Adapt.adapt_storage(::MantleDevice{PreserveEltype}, A::AbstractArray) = Adapt.adapt(Mantle.LavaArray, A)

"Tesserae arrays (grids, particles, weights) onto the Mantle GPU, Float32."
mantle(A) = A |> MantleDevice{CastFloat32}()
