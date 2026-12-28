// Transforms and children.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public class ChildExample : SimulatedIdentity
{
    public ChildExample parent;
    [On<Events.Spawned>] void Attach()
    {
        if (parent != null) transform.SetParent(parent.transform, false);
    }
}
