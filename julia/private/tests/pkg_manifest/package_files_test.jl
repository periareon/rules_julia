"""
Test that a package can read files outside `src/` while it loads.
"""

using ExceptionUnwrapping
using Test

@testset "ExceptionUnwrapping reads its README.md" begin
    @test isfile(joinpath(pkgdir(ExceptionUnwrapping), "README.md"))
end
