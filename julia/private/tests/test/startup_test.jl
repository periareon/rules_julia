"""
The entrypoint reads its config without loading the TOML standard library.
"""

using Test

@testset "startup" begin
    @test !any(id -> id.name == "TOML", keys(Base.loaded_modules))
end
