// Unions and optional values.
using System;
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using Unity.Mathematics;
using UnityEngine;
using Math = PurrNet.Cheetah.Math;
public partial class Language_optional : SimulatedIdentity
{
    public struct Reward
    {
        public int? coins;
        public bool text;
        public string label;
    }
    static int RewardCoins(Reward reward, int? fallback)
    {
        if (reward.coins is int coins) return coins;
        if (reward.text) return int.TryParse(reward.label, out int parsed) ? parsed : 0;
        return fallback ?? 0;
    }
    [Simulate] void Step()
    {
        RewardCoins(new Reward { coins = 7 }, null);
    }
}
