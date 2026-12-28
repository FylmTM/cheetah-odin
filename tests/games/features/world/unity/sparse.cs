// Sparse components.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
[Sparse] public struct Burning : IComponent
{
    public int ticks;
}
public static class Fire
{
    [Simulate] static void Burn(ref Body body, Burning burning)
    {
        if (burning.ticks > 0) body.hp -= 1;
    }
}
