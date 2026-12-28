// Slices.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_slices : SimulatedIdentity
{
    static int TotalAmmo(int[] ammo)
    {
        int total = 0;
        foreach (var n in ammo) total += n;
        return total;
    }
    static int StartingAmmo()
    {
        return TotalAmmo(new[] { 4, 8, 12 });
    }
    [Simulate] void Step()
    {
        StartingAmmo();
    }
}
