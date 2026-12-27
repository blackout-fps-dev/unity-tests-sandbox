using NUnit.Framework;
using Sandbox;

namespace Sandbox.Tests
{
    public class MathUtilTests
    {
        [Test]
        public void Sum_AddsTwoNumbers()
        {
            Assert.AreEqual(5, MathUtil.Sum(2, 3));
        }

        [Test]
        public void Clamp_KeepsValueInsideRange()
        {
            Assert.AreEqual(10, MathUtil.Clamp(42, 0, 10));
            Assert.AreEqual(0, MathUtil.Clamp(-7, 0, 10));
            Assert.AreEqual(6, MathUtil.Clamp(6, 0, 10));
        }
    }
}
