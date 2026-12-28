// Tasks that wait.
using System.Collections;
using PurrNet.Cheetah;
using UnityEngine;
public class FuseExample : SimulatedIdentity
{
    public int shots;
    [On<Events.Spawned>] void Begin()
    {
        StartCoroutine(ArmThenFire());
    }
    IEnumerator Arm()
    {
        yield return new WaitForSeconds(0.5f);
    }
    IEnumerator ArmThenFire()
    {
        var pending = StartCoroutine(Arm());
        yield return pending;
        shots += 1;
    }
}
