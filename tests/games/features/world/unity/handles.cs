// Any entity’s components and handles.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public static class Handles
{
    [Simulate] static void HealTarget(ref World world, Totals totals)
    {
        world.Edit(totals.target, (ref Body body) =>
        {
            body.hp += 1;
        });
    }
}
