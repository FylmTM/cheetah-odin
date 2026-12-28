// Package API example.
using PurrNet.Cheetah;
using UnityEngine;
public class Guard : SimulatedIdentity
{
    public int mood, entries;
    public int previous = -1;
    [Simulate]
    void EnterMood()
    {
        if (previous == mood) return;
        entries += 1;
        previous = mood;
    }
}
