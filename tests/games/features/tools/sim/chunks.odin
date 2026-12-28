// Populate a chunk for the players who can see it.
package features
import "cheetah:chunks"
import "cheetah:sim"

@(component)
Terrain :: struct {
	key: string,
}

@(on)
fill_chunk :: proc(_: chunks.Loading, chunk: chunks.Chunk) {
	sim.spawn(Terrain{key = chunks.key(chunk.at, chunk.dimension)}, sim.Visibility{group = chunk.group})
}
