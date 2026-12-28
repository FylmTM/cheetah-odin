// Tick-start values.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public struct BeforeRow : IRow
{
    [Previous] public Body was;
}
public static class BeforeTick
{
    [Simulate] static void CountBefore(Query<BeforeRow> rows, ref Totals totals)
    {
        foreach (var row in rows) totals.n += row.was.hp;
    }
}
