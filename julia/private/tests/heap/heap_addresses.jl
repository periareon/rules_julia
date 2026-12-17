# Prints what the run depends on after `fixed_heap_addresses!` and 300 MB of
# garbage: where Julia is mapped, the id of a new object, the paths it sees and
# how many collections the garbage caused.

include(ENV["RULES_JULIA_COMMON"])

fixed_heap_addresses!()

const COLLECTIONS = Base.gc_num().pause
const SINK = Ref{Any}()
for _ in 1:75_000
    SINK[] = Vector{UInt8}(undef, 4096)
end

println(UInt(cglobal(:jl_gc_collect)))
println(UInt(pointer_from_objref(Base)))
println(objectid(Ref(1)))
println(Sys.BINDIR)
println(pwd())
println(Base.gc_num().pause - COLLECTIONS)

exit(parse(Int, get(ENV, "HEAP_PROBE_EXIT", "0")))
