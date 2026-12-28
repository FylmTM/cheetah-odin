// Control flow.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_flow : SimulatedIdentity
{
    // The first free place in a bag of 3 rows with 4 places each
    static (int row, int column, bool found) FreePlace(int[] bag)
    {
        for (int y = 0; y < 3; y++)
        {
            for (int x = 0; x < 4; x++)
            {
                if (bag[y * 4 + x] == 0) return (y, x, true);
            }
        }
        return default;
    }

    [Simulate] void Step()
    {
        FreePlace(new int[12]);
    }
}
