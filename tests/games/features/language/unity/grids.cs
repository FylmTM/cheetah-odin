// Grids.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_grids : SimulatedIdentity
{
    static Grid2<int> MakeTiles()
    {
        var tiles = new Grid2<int>(8, 8);
        tiles[new int2(2, 3)] = 7;
        return tiles;
    }
    [Simulate] void Step()
    {
        MakeTiles();
    }
}
