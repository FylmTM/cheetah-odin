// Package API example.
using PurrNet.Cheetah;
using UnityEngine;
public class Thinker : SimulatedIdentity
{
    static readonly BehaviorTree<Thinker> Brain = BehaviorTree<Thinker>.Selector(t => t.Act());
    [Simulate]
    void Think() { Brain.Run(this); }
    BehaviorStatus Act() { return BehaviorStatus.Success; }
}
