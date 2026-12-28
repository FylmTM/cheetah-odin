// Package API example.
using System.Collections.Generic;
using PurrNet.Cheetah;
using UnityEngine;

public partial class PackageExamples : SimulatedIdentity
{
    [Simulate]
    void SteerCar(PurrCar car)
    {
        car.throttle = 0.5f;
        car.steer = 0.2f;
    }
}
