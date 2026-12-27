namespace Sandbox
{
    /// <summary>Pure logic with no engine dependency: the edit-mode test target.</summary>
    public static class MathUtil
    {
        public static int Sum(int a, int b) => a + b;

        public static int Clamp(int value, int min, int max)
        {
            if (value < min) return min;
            if (value > max) return max;
            return value;
        }
    }
}
