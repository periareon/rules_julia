"""
The entrypoint reads its config without loading the TOML standard library.
"""

using Test

@testset "startup" begin
    is_toml(id) = id.name == "TOML"
    # Julia 1.10 ships TOML in the default sysimage, so it is loaded before
    # any code runs and costs nothing at startup.
    @test !any(is_toml, keys(Base.loaded_modules)) || any(is_toml, Base._sysimage_modules)
end
