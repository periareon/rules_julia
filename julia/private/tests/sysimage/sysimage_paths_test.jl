"""
Tests that the system image driver stores no path of the directory it runs in,
so building the same image elsewhere does not change the paths in it.
"""

using Runfiles: rlocation
using Test

const DRIVER = rlocation(ENV["RULES_JULIA_SYSIMAGE_DRIVER"])

@testset "sysimage driver" begin
    root = realpath(mktempdir(prefix = "rules_julia_sysimage_test_"))
    try
        exec = mkpath(joinpath(root, "exec"))
        mkpath(joinpath(exec, "src"))
        # Bazel makes an action's output directory before it runs, and the
        # driver re-runs from a mirror of the working directory as it is then.
        mkpath(joinpath(exec, "out"))
        write(joinpath(exec, "src", "pathpkg.jl"), "module pathpkg\nanswer() = 42\nend\n")
        write(joinpath(exec, "manifest.txt"), "_main/pkg/src/pathpkg.jl src/pathpkg.jl\n")
        write(
            joinpath(exec, "config.toml"),
            "includes = [\"_main/pkg/src\"]\ndepots = []\n",
        )

        julia = Base.julia_cmd().exec[1]
        sysimage = unsafe_string(Base.JLOptions().image_file)
        cmd = Cmd(
            `$julia --startup-file=no --history-file=no --threads=1
            --sysimage=$sysimage
            --output-o=out/image.sysimage.a $DRIVER --config config.toml
            --manifest manifest.txt --package pathpkg`;
            dir = exec,
        )
        cmd = addenv(
            cmd,
            "JULIA_DEPOT_PATH" => joinpath(root, "home"),
            "JULIA_IMAGE_THREADS" => "1",
            "JULIA_PKG_OFFLINE" => "true",
        )
        @test success(pipeline(cmd; stdout = stdout, stderr = stderr))

        archive = joinpath(exec, "out", "image.sysimage.a")
        @test isfile(archive)

        if Sys.islinux()
            @test isdir(joinpath(exec, "out", "image.sysimage.a.tree"))
            image = read(archive, String)
            @test !occursin(root, image)
            @test occursin("/proc/self/fd/199/_main/pkg/src/pathpkg.jl", image)
        end
    finally
        rm(root; force = true, recursive = true)
    end
end
