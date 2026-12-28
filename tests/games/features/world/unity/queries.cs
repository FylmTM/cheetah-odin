// Queries and filters.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
[Without<Sleeping>]
public struct AwakeRow : IRow
{
    public Body body;
}
public static class Queries
{
    [Simulate] static void CountAwake(Query<AwakeRow> rows, ref Totals totals)
    {
        foreach (var row in rows) totals.n += row.body.hp;
    }
}
