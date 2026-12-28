// Checkpoint bytes in ordinary Unity code.
using PurrNet.Cheetah.Unity;
using UnityEngine;
public class Checkpoints : MonoBehaviour
{
public byte[] SaveCheckpoint(PurrRunner runner)
{
    return runner.SaveCheckpoint(out var reason);
}

public bool RestoreCheckpoint(PurrRunner runner, byte[] saved)
{
    return saved != null && runner.LoadCheckpoint(saved, out var reason);
}
}
