// Validating input for the feature examples.
using PurrNet.Cheetah;

public struct LimitedSteering : IInput
{
    public float move;

    void Sanitize()
    {
        move = UnityEngine.Mathf.Clamp(move, -1f, 1f);
    }
}
