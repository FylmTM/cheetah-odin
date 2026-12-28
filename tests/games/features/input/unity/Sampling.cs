// Input sampling for the feature examples.
using PurrNet.Cheetah;

public struct Steering : IInput
{
    public float move;

    void Sample(in Devices devices)
    {
        move = devices.gamepad.leftStick.x;
    }
}
