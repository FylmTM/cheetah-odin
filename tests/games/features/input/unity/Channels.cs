// Independent command channels.
using PurrNet.Cheetah;
public enum Lanes { Game, Chat }
public partial class Racer
{
    [Command, WithOwnership, Channel(Lanes.Chat)]
    public void Say(string text)
    {
        racerName = text;
    }

    [Command, WithOwnership, Unordered]
    public void Wave() { taken = true; }
    [Command, WithOwnership, Secret]
    public void Whisper(string text) { racerName = text; }
}
