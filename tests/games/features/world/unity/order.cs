// Systems, order and stages.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public enum Order
{
    Normal
}

public static class Ordered
{
    [Simulate, Stage(Order.Normal)] static void Heal(ref Body body)
    {
        body.hp += 1;
    }
    [Simulate, After(nameof(Heal))]
    static void Count(Body body, ref Totals totals)
    {
        totals.n += body.hp;
    }
}
