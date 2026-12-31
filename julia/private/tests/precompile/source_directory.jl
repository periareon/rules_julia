"""
A package that reads a file next to its source.
"""
module source_directory

const DIRECTORY = @__DIR__

content() = read(joinpath(@__DIR__, "source_directory.txt"), String)

end
