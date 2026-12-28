// Made by `cheetah bind chunks` from the package's own Purr sources: changes here are lost.
package chunks

import "cheetah:sim"

// Which package a match with this in it is built with
PURR_PACKAGE :: "chunks"

@(purr = "Chunks.Viewer", component)
Viewer :: struct {
	player:    sim.Player_Id,
	dimension: i32,
	radius:    [3]i32, // chunks each way from the viewer's own, on x, y and z
}

// What a Viewer begins with. A literal without it is zero where it says nothing.
@(initial)
VIEWER :: Viewer {
	radius = {2, 1, 2},
}

@(purr = "Chunks.Streaming", singleton)
Streaming :: struct {
	size:   f32, // a chunk's side, in metres
	linger: i32, // ticks a chunk nobody is near is kept before it goes
	loaded: map[[4]i32]sim.Entity, // each chunk by (x, y, z, dimension)
	wanted: map[[4]i32]sim.Audience, // this tick's: the players near each chunk
}

// What a Streaming begins with. A literal without it is zero where it says nothing.
@(initial)
STREAMING :: Streaming {
	size   = 16,
	linger = 60,
}

@(purr = "Chunks.Chunk", component)
Chunk :: struct {
	at:        [3]i32, // which chunk: its least corner is at * size
	dimension: i32,
	// the players near it; give it to what the game spawns in the chunk
	group:     sim.Visibility_Group,
	audience:  sim.Audience, // the same players, as of this tick
	seen:      i32, // the last tick someone was near it
	// sent Unloading, and goes the next tick unless someone came back
	unloading: bool,
}

// Sent to a chunk the tick it's made: fill it
@(purr = "Chunks.Loading", event)
Loading :: struct {}

// Sent to a chunk nobody has been near for `linger` ticks: save it; it goes the next tick
@(purr = "Chunks.Unloading", event)
Unloading :: struct {}

// The same said to the match, with the chunk as it is then: for what fills chunks and is no chunk itself, each entity
// of which hears it (`[Each] event(ChunkLoading loading) Fill(Islands islands)`, whose chunk is `ChunkOf(loading.chunk)`)
@(purr = "Chunks.ChunkLoading", event)
Chunk_Loading :: struct {
	chunk: Chunk_Said,
}

@(purr = "Chunks.ChunkUnloading", event)
Chunk_Unloading :: struct {
	chunk: Chunk_Said,
}

// A Chunk in an event, which can't hold a component
@(purr = "Chunks.ChunkSaid")
Chunk_Said :: struct {
	at:        [3]i32,
	dimension: i32,
	group:     sim.Visibility_Group,
	audience:  sim.Audience,
	seen:      i32,
	unloading: bool,
}

@(purr = "Chunks.Said({0})", simulation)
said :: proc(chunk: Chunk) -> Chunk_Said {sim.only_in_a_match()}

@(purr = "Chunks.ChunkOf({0})", simulation)
chunk_of :: proc(said: Chunk_Said) -> Chunk {sim.only_in_a_match()}

key :: proc {
	key_1,
	key_2,
}

// A chunk's name in a store ("chunk:x,y,z:dimension"), the same in every engine. Saved worlds have it: it can't change.
@(purr = "Chunks.Key({0}, {1})", simulation)
key_1 :: proc(at: [3]i32, dimension: i32) -> string {sim.only_in_a_match()}
@(purr = "Chunks.Key({0})", simulation)
key_2 :: proc(chunk: Chunk) -> string {sim.only_in_a_match()}

// The chunk a point is in
@(purr = "Chunks.ChunkAt({0}, {1})", simulation)
chunk_at :: proc(position: [3]f32, size: f32) -> [3]i32 {sim.only_in_a_match()}

// Adds one viewer's nearby chunks to `s.wanted`
@(purr = "Chunks.WantAt({0}, {1}, {2})", simulation)
want_at :: proc(s: ^Streaming, viewer: Viewer, position: [3]f32) {sim.only_in_a_match()}
