// Rule-level storage requests for the bytes of "42".
using System.Collections.Generic;
using PurrNet;
using PurrNet.Cheetah;
using PurrNet.Cheetah.Builtins;
public class Saved : SimulatedIdentity
{
[Command]
public void SaveScore([Sender] PlayerID sender = default)
{
    Storage.Save("score", "42".ToBytes());
    Storage.Load("score");
}
}
