// Text.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_text : SimulatedIdentity
{
    static string ScoreLabel(string line)
    {
        var parts = line.Split(':');
        if (parts.Length != 2) return "invalid";
        int score = int.TryParse(parts[1], out int parsed) ? parsed : 0;
        return $"{parts[0]}: {score}";
    }
    [Simulate] void Step()
    {
        ScoreLabel("Ada:12");
    }
}
