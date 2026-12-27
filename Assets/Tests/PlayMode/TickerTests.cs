using System.Collections;
using NUnit.Framework;
using UnityEngine;
using UnityEngine.TestTools;
using Sandbox;

namespace Sandbox.Tests
{
    public class TickerTests
    {
        [UnityTest]
        public IEnumerator Ticker_StartsAndTicksOncePerFrame()
        {
            var go = new GameObject("ticker-under-test");
            var ticker = go.AddComponent<Ticker>();

            yield return null; // let Start run
            Assert.IsTrue(ticker.Started, "Start should have run");

            var before = ticker.Ticks;
            yield return null;
            yield return null;

            Assert.GreaterOrEqual(ticker.Ticks, before + 2, "Update should tick every frame");
            Object.Destroy(go);
            yield return null;
        }
    }
}
