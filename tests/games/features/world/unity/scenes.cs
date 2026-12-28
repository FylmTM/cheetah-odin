// Scenes: load, switch, keep and join again.
using System.Collections;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using static PurrNet.Cheetah.Match;
using Scene = PurrNet.Cheetah.Builtins.Scene;
using Time = PurrNet.Cheetah.Builtins.Time;
public struct Arena : IScene
{
    public int round;
}
public class SceneExample : SimulatedIdentity
{
    [On<Events.Spawned>] void OpenArena()
    {
        DontDestroyOnLoad(gameObject);
        PurrNet.Cheetah.Builtins.Scene.Load(new Arena { round = 2 });
    }
}
