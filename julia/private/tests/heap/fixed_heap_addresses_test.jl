"""
Tests for `fixed_heap_addresses!`: a run is laid out the same way wherever it
starts, and its exit status is passed on.
"""

using Runfiles: rlocation
using Test

const COMMON = abspath(rlocation(ENV["RULES_JULIA_COMMON"]))
const PROBE = abspath(rlocation(ENV["RULES_JULIA_HEAP_PROBE"]))
const ADDR_NO_RANDOMIZE = 0x0040000

julia() = Base.julia_cmd().exec[1]

# Run `heap_addresses.jl` from `dir`.
function probe(dir::String; exit_code = 0)
    cmd = Cmd(`$(julia()) --startup-file=no $PROBE`; dir = dir)
    cmd = addenv(
        cmd,
        "RULES_JULIA_COMMON" => COMMON,
        "HEAP_PROBE_EXIT" => string(exit_code),
        "JULIA_NUM_THREADS" => "1",
    )
    out = IOBuffer()
    process = run(pipeline(ignorestatus(cmd); stdout = out, stderr = stderr))
    return process.exitcode, String(take!(out))
end

# Whether this machine lets a process turn address space randomization off
# (the default Docker seccomp profile does not).
function personality_allowed()
    code = "exit(ccall(:personality, Cint, (Culong,), $ADDR_NO_RANDOMIZE) == -1 ? 1 : 0)"
    return success(`$(julia()) --startup-file=no -e $code`)
end

@testset "fixed_heap_addresses!" begin
    if !Sys.islinux() || !personality_allowed()
        @test_skip false
    else
        mktempdir() do root
            dir_a = mkpath(joinpath(root, "a"))
            dir_b = mkpath(joinpath(root, "b", "deeper"))

            @testset "same layout from any directory" begin
                code_a, out_a = probe(dir_a)
                code_b, out_b = probe(dir_b)
                @test code_a == 0
                @test code_b == 0
                @test out_a == out_b

                libjulia, base, id, bindir, cwd, collector =
                    split(out_a, '\n'; keepempty = false)
                @test parse(UInt, libjulia) != 0
                @test parse(UInt, base) != 0
                @test parse(UInt, id) != 0
                launchers = joinpath(realpath(tempdir()), "rules_julia_")
                @test startswith(bindir, launchers)
                @test startswith(cwd, launchers)
                # The collector is off for the run.
                @test collector == "false"
            end

            @testset "same layout for runs at the same time" begin
                runs = asyncmap(_ -> probe(dir_a), 1:4)
                @test all(==(0) ∘ first, runs)
                @test allequal(last.(runs))
            end

            @testset "exit status is passed on" begin
                @test probe(dir_a; exit_code = 7)[1] == 7
            end

            @testset "launcher is removed" begin
                _, out = probe(dir_a)
                bindir = split(out, '\n')[4]
                launcher = dirname(dirname(bindir))
                @test !ispath(launcher)
                @test !ispath(launcher * ".lock")
            end
        end
    end
end
