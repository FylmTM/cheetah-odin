// Constants, tables and conditional code.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_constants : SimulatedIdentity
{
    const bool HardMode = true;
    static readonly int[] Damage = { 4, 8, 12 };
    const string LootText = "coins";
    static int WeaponDamage(int level)
    {
        int damage = Damage[level];
        if (HardMode) damage *= 2;
        return damage;
    }
    [Simulate] void Step()
    {
        WeaponDamage(1);
    }
}
