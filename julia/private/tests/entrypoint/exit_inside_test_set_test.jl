"""
A script that exits with code 0 inside a test set fails, because the test set
has not reported its failures yet. Every other exit keeps its code.
"""

using Runfiles: rlocation
using Test

@testset "exit inside a test set" begin
    entrypoint = rlocation(ENV["ENTRYPOINT"])
    @test entrypoint !== nothing && isfile(entrypoint)

    work = mktempdir(ENV["TEST_TMPDIR"])
    write(joinpath(work, "config.toml"), "includes = [\"_main\"]\nrunfiles = []\n")
    runfiles = joinpath(work, "runfiles")
    mkpath(joinpath(runfiles, "_main"))

    function exit_code(script)
        main = joinpath(work, "main.jl")
        write(main, script)
        cmd = `$(Base.julia_cmd()) $entrypoint $(joinpath(work, "config.toml")) $main --`
        env = copy(ENV)
        env["RUNFILES_DIR"] = runfiles
        err = IOBuffer()
        cmd = pipeline(ignorestatus(setenv(cmd, env)); stdout = devnull, stderr = err)
        process = run(cmd)
        return process.exitcode, String(take!(err))
    end

    code, err = exit_code("""
        using Test
        @testset "failed" begin
            @test false
            exit(0)
        end
        """)
    @test code == 1
    @test occursin("exited with code 0 inside a test set", err)

    code, err = exit_code("""
        using Test
        @testset "outer" begin
            @testset "inner" begin
                exit(3)
            end
        end
        """)
    @test code == 3

    code, err = exit_code("""
        using Test
        @testset "passed" begin
            @test true
        end
        exit(0)
        """)
    @test code == 0

    code, err = exit_code("exit(0)")
    @test code == 0
end
