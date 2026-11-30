"""
Tests that precompiling a package gives the same output wherever the action
runs: the cache file names and the paths Julia sees do not depend on the
sandbox directory.
"""

using Runfiles: rlocation
using Test

include(rlocation(ENV["RULES_JULIA_COMMON"]))

const DRIVER = rlocation(ENV["RULES_JULIA_PRECOMPILE"])

# Run the driver in `<root>/exec`, as an action does in its sandbox, and list the
# cache entries it writes to the depot (`compiled/<version>/<package>/<entry>`).
function precompile_in(root::String)
    exec = mkpath(joinpath(root, "exec"))
    mkpath(joinpath(exec, "src"))
    # Bazel makes an action's output directory before it runs, and the driver
    # re-runs from a mirror of the working directory as it is then.
    mkpath(joinpath(exec, "out"))
    write(
        joinpath(exec, "Project.toml"),
        "name = \"stablepkg\"\nuuid = \"2d1c8e7a-6a39-4b73-9f0e-0d6f5d4d9a11\"\n",
    )
    write(joinpath(exec, "src", "stablepkg.jl"), "module stablepkg\nanswer() = 42\nend\n")
    write(
        joinpath(exec, "manifest.txt"),
        "_main/pkg/Project.toml Project.toml\n_main/pkg/src/stablepkg.jl src/stablepkg.jl\n",
    )
    write(joinpath(exec, "config.toml"), "includes = [\"_main/pkg\"]\ndepots = []\n")

    julia = Base.julia_cmd().exec[1]
    cmd = Cmd(
        `$julia --startup-file=no --compiled-modules=yes --pkgimages=yes $DRIVER
        --config config.toml --manifest manifest.txt --depot out/stablepkg.depot
        --package stablepkg`;
        dir = exec,
    )
    cmd = addenv(
        cmd,
        "JULIA_DEPOT_PATH" => joinpath(root, "home"),
        "JULIA_NUM_PRECOMPILE_TASKS" => "1",
        "JULIA_NUM_THREADS" => "1",
        "JULIA_PKG_OFFLINE" => "true",
    )
    @test success(pipeline(cmd; stdout = stdout, stderr = stderr))

    depot = joinpath(exec, "out", "stablepkg.depot")
    entries = String[]
    for (dir, _, files) in walkdir(depot), file in files
        parts = splitpath(relpath(joinpath(dir, file), depot))
        push!(entries, joinpath(parts[1:min(4, length(parts))]...))
    end
    return sort(unique(entries))
end

@testset "precompile driver" begin
    @testset "output does not depend on the directory" begin
        dir_a = mktempdir(prefix = "rules_julia_a_")
        dir_b = mktempdir(prefix = "rules_julia_b_")
        try
            files = precompile_in(dir_a)
            @test length(files) >= 2
            @test files == precompile_in(dir_b)
            @test all(contains("_rules."), files)
        finally
            rm(dir_a; force = true, recursive = true)
            rm(dir_b; force = true, recursive = true)
        end
    end

    @testset "stable_path" begin
        if Sys.islinux()
            @test stable_path("a/../b/c") == "/proc/self/cwd/b/c"
            @test stable_path("/abs/path") == "/abs/path"
        else
            @test stable_path("a/b") == abspath("a/b")
        end
    end

    @testset "fixed_slug!" begin
        mktempdir() do compiled
            entry = mkpath(joinpath(compiled, "v1.13", "Pkg"))
            for name in ("AbCdE_FgHiJ.ji", "AbCdE_FgHiJ.so", "other.txt")
                touch(joinpath(entry, name))
            end
            fixed_slug!(compiled)
            @test sort(readdir(entry)) == ["AbCdE_rules.ji", "AbCdE_rules.so", "other.txt"]
        end
    end
end
