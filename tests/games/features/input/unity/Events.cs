// Broadcast and targeted events and field changes.
using PurrNet;
using PurrNet.Cheetah;
using UnityEngine;
public struct Hit : IEvent { public int damage; }
public struct Blast : IEvent { public int damage; }
public partial class Health : SimulatedIdentity
{
    public int value, lost;
    [Local] public int predictedDamage, confirmedDamage;
    public ParticleSystem impact;
    [On<Blast>]
    void HurtAll(Blast hit)
{
    value -= hit.damage;
}
    [On<Hit>]
    void Hurt(Hit hit) { value -= hit.damage; }
    [Command]
    public void BlastAll(Health target, [Sender] PlayerID sender = default)
    {
        Match.Send(new Blast { damage = 1 });
        target.Send(new Hit { damage = 2 });
    }

    [OnChanged(nameof(value))]
    void HealthChanged(int oldValue, int newValue)
    {
        lost = Mathf.Max(oldValue - newValue, 0);
    }

    [On<Hit>, Local]
    void PredictedHit(Hit hit) { predictedDamage = hit.damage; }
    [On<Hit>, Local, Verified]
    void VerifiedHit(Hit hit) { confirmedDamage = hit.damage; }
    [ViewCall]
    void PlayImpact() { impact.Play(); }
    [Simulate]
    void ShowImpact() { if (value == 1) PlayImpact(); }
}
