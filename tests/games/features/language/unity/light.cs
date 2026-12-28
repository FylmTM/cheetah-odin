// sRGB and linear light.
using PurrNet.Cheetah;
using Math = PurrNet.Cheetah.Math;
public class LightExample : SimulatedIdentity
{
    static float BlendLight(float a, float b)
    {
        return Math.ToDisplay((Math.ToLinear(a) + Math.ToLinear(b)) * 0.5f);
    }
    [Simulate] void Step()
    {
        BlendLight(0.2f, 0.8f);
    }
}
