// A display object follows confirmed state.
using PurrNet.Cheetah;
using UnityEngine;
public partial class Pawn
{
    public Transform marker;
    [View]
    static void Confirmed(Pawn pawn, [Verified] in PurrNet.Cheetah.Builtins.Transform at)
    {
        pawn.marker.position = at.localPosition;
    }
}
