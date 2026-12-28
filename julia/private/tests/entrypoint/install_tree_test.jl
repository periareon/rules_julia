"""
Tests that a runfiles tree made from a manifest links its files, and that it
copies them only where the user may not create links.
"""

using Runfiles: rlocation
using Test

include(rlocation(ENV["RULES_JULIA_COMMON"]))

function can_link(dir)
    try
        symlink(joinpath(dir, "target"), joinpath(dir, "link"))
        return true
    catch
        return false
    end
end

@testset "install_tree" begin
    work = mktempdir(ENV["TEST_TMPDIR"])
    source = joinpath(work, "Foo.jl")
    write(source, "f(x) = x + 1\n")
    manifest = joinpath(work, "MANIFEST")
    write(manifest, "_main/pkg/Foo.jl $source\n_main/pkg/Skipped.jl $source\n")

    root = joinpath(work, "tree")
    installed = install_tree(manifest, root; keep = endswith("Foo.jl"))

    dest = joinpath(root, "_main/pkg/Foo.jl")
    @test installed == Dict("_main/pkg/Foo.jl" => abspath(source))
    @test read(dest, String) == "f(x) = x + 1\n"
    @test islink(dest) == can_link(work)
    @test !ispath(joinpath(root, "_main/pkg/Skipped.jl"))
end
