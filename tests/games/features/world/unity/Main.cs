// Shared match state for the world examples.
using PurrNet.Cheetah;
using Unity.Mathematics;
using static PurrNet.Cheetah.Match;
public struct Body : IComponent
{
    public int hp;
    [Position] public float2 at;
}
public struct Sleeping : IComponent { }
public struct Totals : ISingleton
{
    public int n, steps, result;
    public Entity target;
}
public static class SetupWorld
{
    [Simulate] static void Setup(ref Totals totals)
    {
        if (totals.target == default) totals.target = Spawn(new Body { hp = 10 });
    }
}
