// Multiplayer settings and a final result.
using PurrNet;
using PurrNet.Cheetah;
using UnityEngine;
[assembly: Settings(
    maxPlayers = 4, maxRewind = 0.5f,
    predictionRange = 30)]
public struct RaceResult { public PlayerID winner; }
public partial class Pawn : SimulatedIdentity
{
    [MatchResult] public static RaceResult result;
    [Command]
    public void Finish([Sender] PlayerID sender = default)
    {
        result.winner = sender;
        Match.Finish();
    }

    [Command, WithOwnership]
    public void Teleport()
    {
        transform.position = new Vector3(10, 0, 0);
        entity.Snap();
    }
}
