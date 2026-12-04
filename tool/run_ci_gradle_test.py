import tempfile
from pathlib import Path
import unittest
from run_ci_gradle import is_rate_limited, run

LIMIT = 'FAILURE: Build failed with an exception.\nCould not resolve Kotlin.\nReceived status code 429 from server: Too Many Requests\n'


class CiGradleTest(unittest.TestCase):
    def exercise(self, responses):
        calls, sleeps = [], []
        def execute(command):
            calls.append(command.copy())
            return responses[len(calls) - 1]
        with tempfile.TemporaryDirectory() as root:
            code = run(['canonical-wrapper', '--locked'], Path(root), execute, sleeps.append)
        return code, calls, sleeps

    def test_only_rate_limit_retries_preserve_command(self):
        code, calls, delays = self.exercise([(1, LIMIT), (1, LIMIT), (0, 'Built')])
        self.assertEqual(0, code)
        self.assertEqual([30, 60], delays)
        self.assertEqual([['canonical-wrapper', '--locked']] * 3, calls)

    def test_exhaustion_propagates_failure(self):
        code, calls, delays = self.exercise([(7, LIMIT)] * 3)
        self.assertEqual(7, code)
        self.assertEqual(3, len(calls))
        self.assertEqual([30, 60], delays)

    def test_compile_or_guard_failure_is_never_retried(self):
        for text in ['FAILURE: Build failed\nCompilation error', 'Wrong source SHA',
                     LIMIT + 'FAILURE: Build failed\nCompilation error',
                     'HTTP 429 warning without a Gradle dependency failure']:
            with self.subTest(text=text):
                code, calls, delays = self.exercise([(2, text)])
                self.assertEqual((2, 1, []), (code, len(calls), delays))

    def test_success_is_not_repeated(self):
        self.assertEqual((0, [['canonical-wrapper', '--locked']], []), self.exercise([(0, 'Built')]))


if __name__ == '__main__':
    unittest.main()
