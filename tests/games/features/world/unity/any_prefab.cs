// A prefab value for any prefab.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public class AnyPrefabExample : SimulatedIdentity
{
    public GameObject chosen;
    [On<Events.Spawned>] void SpawnAny()
    {
        if (chosen != null) Instantiate(chosen);
    }
}
