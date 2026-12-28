// Package API example.
using System.Collections.Generic;
using PurrNet.Cheetah;
using UnityEngine;

public partial class PackageExamples : SimulatedIdentity
{
    public int triangles;
    [On<Events.Spawned>]
    void MakeBox()
    {
        var mesh = new Geometry.Mesh();
        mesh.AddBox(Vector3.zero, new Vector3(2, 4, 6));
        triangles = mesh.TriangleCount();
    }
}
