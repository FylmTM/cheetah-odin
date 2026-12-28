// Predicting input for the feature examples.
using PurrNet.Cheetah;

public struct FadingSteering : IInput
{
    public float move;

    void Extrapolate()
    {
        move *= 0.7f;
    }
}
