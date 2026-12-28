// Development-only commands.
using PurrNet;
using PurrNet.Cheetah;
using UnityEngine;
public partial class Cheats : SimulatedIdentity
{
    public static int coins;
    [Command, Dev]
    public void GiveCoins([Sender] PlayerID sender = default)
    {
        coins += 100;
    }
}
