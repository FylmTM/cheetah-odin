// Package API example.
using System.Collections.Generic;
using PurrNet.Cheetah;
using UnityEngine;

public partial class PackageExamples : SimulatedIdentity
{
    [Simulate]
    void WalkAnimation(PurrAnimator anim)
    {
        anim.SetFloat("Speed", 1f);
    }
}
