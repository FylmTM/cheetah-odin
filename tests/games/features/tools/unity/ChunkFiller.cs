// Populate a chunk for the players who can see it.
using PurrNet.Cheetah;
public class ChunkFiller : SimulatedIdentity
{
[On<Chunks.Loading>]
void FillChunk(Chunk chunk)
{
    Spawn(new Terrain { key = chunk.Key }, inChunk: chunk);
}
}
