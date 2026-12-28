// Slow motion and fixed steps.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public class ClockExample : SimulatedIdentity
{
    public int steps;
    [Simulate] void Slow()
    {
        Match.timeScale = 0.5f;
    }
    [Simulate] void FixedUpdate()
    {
        steps += 1;
    }
}
