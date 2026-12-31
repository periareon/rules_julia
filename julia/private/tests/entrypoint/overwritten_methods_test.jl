"""
With `--warn-overwrite=yes`, a script that overwrites a method fails.
"""

using Runfiles: rlocation
using Test

@testset "overwritten methods" begin
    entrypoint = rlocation(ENV["ENTRYPOINT"])
    @test entrypoint !== nothing && isfile(entrypoint)

    work = mktempdir(ENV["TEST_TMPDIR"])
    write(joinpath(work, "config.toml"), "includes = [\"_main\"]\nrunfiles = []\n")
    runfiles = joinpath(work, "runfiles")
    mkpath(joinpath(runfiles, "_main"))

    function run_script(script, flags = `--warn-overwrite=yes`)
        main = joinpath(work, "main.jl")
        write(main, script)
        cmd =
            `$(Base.julia_cmd()) $flags $entrypoint $(joinpath(work, "config.toml")) $main --`
        env = copy(ENV)
        env["RUNFILES_DIR"] = runfiles
        err = IOBuffer()
        process =
            run(pipeline(ignorestatus(setenv(cmd, env)); stdout = devnull, stderr = err))
        return process.exitcode, String(take!(err))
    end

    overwrite = "answer(x::Int) = 41\nanswer(x::Int) = 42\n"

    # Julia keeps all methods in one table since 1.12, which the check reads.
    fails = isdefined(Core, :methodtable)
    code, err = run_script(overwrite)
    @test code == (fails ? 1 : 0)
    @test occursin("ERROR: Method overwritten: answer(x::Int", err) == fails

    code, _ = run_script("Base.isascii(::Char) = true\n")
    @test code == (fails ? 1 : 0)

    code, _ = run_script(overwrite, `--warn-overwrite=no`)
    @test code == 0

    code, _ = run_script("answer(x::Int) = 41\nanswer(x::String) = 42\n")
    @test code == 0

    code, _ = run_script(overwrite * "exit(3)\n")
    @test code == 3
end
