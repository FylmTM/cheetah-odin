// Cheetah's built-in camera stream.
using PurrNet;
using PurrNet.Cheetah;
using UnityEngine;
public class CameraView : SimulatedIdentity
{
    public Vector3 position;
    [Simulate]
    void ReadCamera()
    {
        position = PlayerCamera.Of(owner).position;
    }
}
