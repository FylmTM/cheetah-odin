// Numbers.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_numbers : SimulatedIdentity
{
    static double AmmoScore(byte ammo, long score, float speed)
    {
        long bonus = (long)ammo * 100;
        return (double)(score + bonus) * speed;
    }
    [Simulate] void Step()
    {
        AmmoScore(12, 1000, 2.5f);
    }
}
