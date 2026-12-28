// Structs, enums and initial values.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_records : SimulatedIdentity
{
    public enum Team
    {
        Red, Blue
    }
    public struct Health : IComponent
    {
        [Default(100)] public int hp;
        [Default(Team.Blue)] public Team team;
    }
    [Simulate] void Step()
    {
        Match.Spawn(new Health());
    }
}
