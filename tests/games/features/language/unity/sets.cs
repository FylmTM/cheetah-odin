// Sets.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_sets : SimulatedIdentity
{
    static bool OpenChest(HashSet<int> opened, int id)
    {
        if (opened.Contains(id)) return false;
        return opened.Add(id);
    }
    [Simulate] void Step()
    {
        var opened = new HashSet<int>();
        OpenChest(opened, 7);
    }
}
