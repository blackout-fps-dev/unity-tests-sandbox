# unity-tests-sandbox

Throwaway sandbox. Purpose: prove that Unity Test Framework runs real edit-mode and
play-mode tests on a GitHub Actions runner with no display and no paid Unity license.

- `Assets/Scripts` - one pure-logic class (`MathUtil`) and one `MonoBehaviour` (`Ticker`).
- `Assets/Tests/EditMode` - NUnit tests for the pure logic.
- `Assets/Tests/PlayMode` - a `[UnityTest]` coroutine that instantiates `Ticker` and checks it ticks.
- `.github/workflows/unity-tests.yml` - pulls the unityci editor image, creates a project,
  copies the tests in, runs both suites, keeps the NUnit XML.

Nothing here is game code and nothing here is used by any game repository.
