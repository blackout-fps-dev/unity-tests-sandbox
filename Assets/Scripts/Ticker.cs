using UnityEngine;

namespace Sandbox
{
    /// <summary>Runtime behaviour: the play-mode test target. Counts Update frames.</summary>
    public class Ticker : MonoBehaviour
    {
        public int Ticks { get; private set; }
        public bool Started { get; private set; }

        void Start() { Started = true; }

        void Update() { Ticks++; }
    }
}
