// Functions that capture variables.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_captures : SimulatedIdentity
{
    static int BoostedDamage()
    {
        int bonus = 3;
        Func<int, int> boosted = value => value + bonus;
        return boosted(4);
    }
    [Simulate] void Step()
    {
        BoostedDamage();
    }
}
