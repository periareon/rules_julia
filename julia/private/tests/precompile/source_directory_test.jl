"""
Tests that the `@__DIR__` of a precompiled package names its directory at run time.
"""

using source_directory
using Test

@testset "source directory" begin
    @test isdir(source_directory.DIRECTORY)
    @test source_directory.content() == "La-Li-Lu-Le-Lo.\n"
    @test success(`ls $(source_directory.DIRECTORY)`)
end
