# Prints what the run depends on after `fixed_heap_addresses!`: where Julia is
# mapped, the id of a new object, the paths it sees and whether the collector
# is on.

include(ENV["RULES_JULIA_COMMON"])

fixed_heap_addresses!()

println(UInt(cglobal(:jl_gc_collect)))
println(UInt(pointer_from_objref(Base)))
println(objectid(Ref(1)))
println(Sys.BINDIR)
println(pwd())
println(GC.enable(true))

exit(parse(Int, get(ENV, "HEAP_PROBE_EXIT", "0")))
