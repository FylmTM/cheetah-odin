// Procedures as arguments.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_procedures : SimulatedIdentity
{
    static int AddOne(int value)
    {
        return value + 1;
    }
    static int ApplyBonus(Func<int, int> change, int value)
    {
        return change(value);
    }
    static int BonusDamage()
    {
        return ApplyBonus(AddOne, 4);
    }
    [Simulate] void Step()
    {
        BonusDamage();
    }
}
