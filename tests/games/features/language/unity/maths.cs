// Maths.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_maths : SimulatedIdentity
{
    static float BrakingSpeed(float distance, float deceleration)
    {
        return Math.Sqrt(2 * deceleration * Math.Max(distance, 0));
    }
    [Simulate] void Step()
    {
        BrakingSpeed(9, 2);
    }
}
