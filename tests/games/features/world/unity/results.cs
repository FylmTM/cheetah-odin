// Task results.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Time = PurrNet.Cheetah.Builtins.Time;
public class ResultExample : SimulatedIdentity
{
    public int result;
    [On<Events.Spawned>] void Begin()
    {
        StartCoroutine(CountLater());
    }
    IEnumerator CountLater()
    {
        yield return new WaitForSeconds(0.5f);
        result = 7;
    }
}
