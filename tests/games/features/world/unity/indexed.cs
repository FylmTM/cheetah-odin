// Indexed queries.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public struct NearbyRow : IRow
{
    public Body body;
}
public static class Near
{
    [Simulate] static void Nearby(Body body, Query<NearbyRow> rows, ref Totals totals)
    {
        foreach (var row in rows.Indexed())
        {
            if (PurrNet.Cheetah.Math.Distance(row.body.at, body.at) > 1) continue;
            totals.n += 1;
        }
    }
}
