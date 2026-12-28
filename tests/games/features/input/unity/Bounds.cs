// Bounds on incoming command data.
using PurrNet.Cheetah;
using UnityEngine;
public struct Purchase { [Min(0), Max(10)] public int count; }
public partial class Racer
{
    [Command, WithOwnership]
    public void Buy(Purchase order)
    {
        racerName = $"Bought {order.count}";
    }

    [Command, WithOwnership]
    public void BuyCount([Clamp(0, 10)] int count)
    {
        racerName = $"Bought {count}";
    }
}
