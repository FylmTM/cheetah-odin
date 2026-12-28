// Random numbers.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_random : SimulatedIdentity
{
    static int RollLoot(int seed)
    {
        var random = new PurrNet.Cheetah.Builtins.Random(seed);
        return random.NextInt(1, 7);
    }
    [Simulate] void Step()
    {
        RollLoot(17);
    }
}
