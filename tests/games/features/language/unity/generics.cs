// Generics and overloads.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_generics : SimulatedIdentity
{
    static T Keep<T>(T value)
    {
        return value;
    }
    static int Boost(int ammo)
    {
        return Keep(ammo) * 2;
    }
    static float Boost(float speed)
    {
        return Keep(speed) * 2;
    }
    [Simulate] void Step()
    {
        Boost(4);
        Boost(1.5f);
    }
}
