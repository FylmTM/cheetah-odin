// Session requests from a Unity menu.
using PurrNet.Cheetah;
using UnityEngine;
public class SessionMenu : MonoBehaviour
{
public void ConnectToHost()
{
    Session.Connect("127.0.0.1", 7777);
}

public void JoinRoom(string code)
{
    Session.Join(code);
}
}
