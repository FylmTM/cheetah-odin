// Package API example.
using System.Collections.Generic;
using PurrNet.Cheetah;
using UnityEngine;

public partial class PackageExamples : SimulatedIdentity
{
    public Navigation.NavMesh nav;

    [Simulate]
    void FindRoute()
    {
        var corners = new List<Vector3>();
        var status = nav.FindPath(Vector3.zero, new Vector3(8, 0, 8), corners);
    }
}
