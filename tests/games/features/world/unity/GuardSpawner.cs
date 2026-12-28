// Spawn the prefab assigned in the Inspector.
using PurrNet.Cheetah;
using UnityEngine;
public class GuardSpawner : SimulatedIdentity
{
    public GameObject chosen;

    [On<Events.Spawned>] void SpawnGuard()
    {
        if (chosen != null) Instantiate(chosen);
    }
}
