// Noise.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_noise : SimulatedIdentity
{
    static float TerrainHeight(float2 at, int seed)
    {
        return Math.Perlin(at * 0.1f, seed) * 20;
    }
    [Simulate] void Step()
    {
        TerrainHeight(new float2(2, 3), 17);
    }
}
