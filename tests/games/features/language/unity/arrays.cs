// Arrays, lists and maps.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_arrays : SimulatedIdentity
{
    static int StockAmmo()
    {
        int[] ammo = { 4, 8, 12 };
        var recent = new List<int>();
        recent.Add(ammo[1]);
        var stock = new Dictionary<int, int>();
        stock[7] = recent[0];
        return stock[7];
    }
    [Simulate] void Step()
    {
        StockAmmo();
    }
}
