// Hiding an object's state from all but its owner.
using PurrNet.Cheetah;
public class PrivatePawn : SimulatedIdentity
{
    [On<Events.Spawned>]
    void Hide()
    {
        var group = Visibility.CreateGroup(Audience.Only(owner));
        AddComponent(new Visibility { group = group });
    }
}
