// Text editing.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_editing : SimulatedIdentity
{
    static string PilotTag(string name)
    {
        var clean = name.Trim().ToUpper();
        return clean.Substring(0, 3);
    }
    [Simulate] void Step()
    {
        PilotTag("  pilot  ");
    }
}
