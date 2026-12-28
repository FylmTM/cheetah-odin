// Querying physics at the owner's view time.
using PurrNet.Cheetah;
using UnityEngine;
public class Gunner : SimulatedIdentity
{
    public bool hitAny;
    [Simulate]
    void Aim()
    {
        if (!PurrPhysics2D.Rewind(out var world)) return;
        hitAny = world.Raycast(Vector2.zero, Vector2.right, 10f);
    }
}
