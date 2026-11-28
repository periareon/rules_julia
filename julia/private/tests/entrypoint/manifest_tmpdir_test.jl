"""
With only a runfiles manifest and `TEST_TMPDIR` set, the entrypoint installs
its runfiles under `TEST_TMPDIR` and leaves them there when it exits, so files
written next to the installed sources, such as `.cov` files, are kept.
"""

using Runfiles: rlocation
using Test

@testset "manifest runfiles stay under TEST_TMPDIR" begin
    entrypoint = rlocation(ENV["ENTRYPOINT"])
    @test entrypoint !== nothing && isfile(entrypoint)

    work = mktempdir(ENV["TEST_TMPDIR"])
    lib = joinpath(work, "src", "Foo.jl")
    main = joinpath(work, "src", "main.jl")
    mkpath(dirname(lib))
    write(lib, "f(x) = x + 1\n")
    write(main, """
        include(joinpath(ENV["RUNFILES_DIR"], "_main/Foo.jl"))
        println(f(1))
        """)

    runfiles = joinpath(work, "runfiles")
    mkpath(runfiles)
    manifest = joinpath(runfiles, "MANIFEST")
    write(manifest, "_main/Foo.jl $lib\n_main/main.jl $main\n")

    config = joinpath(work, "config.toml")
    write(config, """
        includes = ["_main"]
        runfiles = ["_main/Foo.jl", "_main/main.jl"]
        """)

    tmp = joinpath(work, "tmp")
    mkpath(tmp)
    env = copy(ENV)
    env["RUNFILES_DIR"] = runfiles
    env["RUNFILES_MANIFEST_FILE"] = manifest
    env["TEST_TMPDIR"] = tmp

    cmd = `$(Base.julia_cmd()) --code-coverage=user $entrypoint $config _main/main.jl --`
    output = read(setenv(cmd, env), String)
    @test strip(output) == "2"

    cov = String[]
    for (root, _, files) in walkdir(tmp), file in files
        endswith(file, ".cov") && push!(cov, joinpath(root, file))
    end
    @test !isempty(cov)
end
