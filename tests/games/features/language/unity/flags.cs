// Flags.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_flags : SimulatedIdentity
{
    [Flags] public enum Ability
    {
        None = 0, Jump = 1, Dash = 2
    }
    public struct Loadout
    {
        public Ability abilities;
    }
    static bool CanDash(Loadout loadout)
    {
        return (loadout.abilities & Ability.Dash) != Ability.None;
    }
    [Simulate] void Step()
    {
        CanDash(new Loadout { abilities = Ability.Dash });
    }
}
