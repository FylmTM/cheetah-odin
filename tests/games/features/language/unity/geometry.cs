// Vectors, matrices and quaternions.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_geometry : SimulatedIdentity
{
    static float3 TurnShot(float3 direction)
    {
        var turn = quaternion.AxisAngle(new float3(0, 1, 0), 90);
        var basis = float4x4.TRS(new float3(0, 0, 0), turn, new float3(1, 1, 1));
        return Math.Rotate(basis, direction);
    }
    [Simulate] void Step()
    {
        TurnShot(new float3(1, 0, 0));
    }
}
