// Commands, as docs/FEATURES.md shows them
using PurrNet;
using PurrNet.Cheetah;

public partial class Racer : SimulatedIdentity
{
    public string racerName;
    public bool taken;

    // Only the player who owns this racer may rename it
    [Command, WithOwnership]
    public void Rename(string newName)
    {
        if (newName.Length >= 1 && newName.Length <= 16) racerName = newName;
    }

    // Any player may take a racer that nobody has
    [Command]
    public void Claim([Sender] PlayerID sender = default)
    {
        if (taken) return;
        taken = true;
        GiveOwnership(sender);
    }
}
