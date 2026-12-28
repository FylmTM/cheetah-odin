// JSON.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_json : SimulatedIdentity
{
    public struct SaveData
    {
        public int gold;
    }
    static int ReadCoins(string text)
    {
        var loaded = Json.Read<SaveData>(text);
        return (loaded ?? new SaveData()).gold;
    }
    static string SaveCoins(int coins)
    {
        return Json.Write(new SaveData { gold = coins });
    }
    [Simulate] void Step()
    {
        ReadCoins(SaveCoins(7));
    }
}
