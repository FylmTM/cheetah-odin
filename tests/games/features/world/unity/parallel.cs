// Parallel loops.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public struct Heat : ISingleton
{
    public List<int> cells;
}
public static class Cooling
{
    [Simulate] static void Cool(ref Heat heat)
    {
        var cells = heat.cells;
        Parallel.For(cells, i =>
        {
            cells[i] /= 2;
        });
    }
}
