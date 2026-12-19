"""Unit tests for scripts/run_tests_batched.py and scripts/run_changed_tests.py."""
from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SCRIPTS_DIR = Path(__file__).resolve().parent.parent
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import run_changed_tests
import run_tests_batched


class RunTestsBatchedTest(unittest.TestCase):
    def test_should_isolate_goldens_and_relative_golden_matchers(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "goldens").mkdir()
            (root / "unit").mkdir()
            g1 = root / "goldens" / "a_test.dart"
            g2 = root / "unit" / "b_test.dart"
            u1 = root / "unit" / "c_test.dart"
            g1.write_text("void main() {}", encoding="utf-8")
            g2.write_text("expect(x, matchesGoldenFile('goldens/foo.png'));", encoding="utf-8")
            u1.write_text("void main() {}", encoding="utf-8")

            batchable, isolated = run_tests_batched.discover_tests(root)
            self.assertEqual([u1], batchable)
            self.assertEqual([g1, g2], isolated)

    def test_partition_round_robin_caps_empty_buckets(self) -> None:
        items = [Path(f"a_{i}_test.dart") for i in range(5)]
        buckets = run_tests_batched.partition_round_robin(items, 8)
        self.assertEqual(5, len(buckets))
        self.assertEqual(5, sum(len(b) for b in buckets))

    def test_render_batch_file_groups_each_test_main(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            t1 = root / "core" / "one_test.dart"
            t2 = root / "core" / "two_test.dart"
            content = run_tests_batched.render_batch_file([t1, t2], root)
            self.assertIn("import 'core/one_test.dart' as t0;", content)
            self.assertIn("group('core/one_test.dart', () {", content)
            self.assertIn("t1.main();", content)

    def test_run_batched_cleans_up_temp_files_on_failure(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            t_root = root / "test"
            t_root.mkdir()
            (t_root / "sample_test.dart").write_text("void main() {}", encoding="utf-8")

            with mock.patch.object(run_tests_batched, "ROOT", root), mock.patch.object(
                run_tests_batched.subprocess,
                "run",
                return_value=mock.Mock(returncode=1),
            ):
                code = run_tests_batched.run_batched(
                    jobs=2,
                    batches=2,
                    coverage=True,
                    flutter_bin="flutter",
                    extra_args=[],
                    test_root=t_root,
                )
            self.assertEqual(1, code)
            self.assertEqual([], list(t_root.glob(".optimized_test_batch_*.dart")))

    def test_discover_tests_skips_performance_by_default_and_isolates_when_included(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "performance").mkdir()
            (root / "unit").mkdir()
            perf = root / "performance" / "bench_test.dart"
            unit = root / "unit" / "unit_test.dart"
            perf.write_text("void main() {}", encoding="utf-8")
            unit.write_text("void main() {}", encoding="utf-8")

            batchable, isolated = run_tests_batched.discover_tests(root)
            self.assertEqual([unit], batchable)
            self.assertEqual([], isolated)

            batchable_inc, isolated_inc = run_tests_batched.discover_tests(
                root,
                include_performance=True,
            )
            self.assertEqual([unit], batchable_inc)
            self.assertEqual([perf], isolated_inc)

    def test_run_batched_excludes_performance_tag_unless_included(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            t_root = root / "test"
            (t_root / "performance").mkdir(parents=True)
            (t_root / "sample_test.dart").write_text("void main() {}", encoding="utf-8")
            (t_root / "performance" / "bench_test.dart").write_text(
                "void main() {}",
                encoding="utf-8",
            )

            with mock.patch.object(run_tests_batched, "ROOT", root), mock.patch.object(
                run_tests_batched.subprocess,
                "run",
                return_value=mock.Mock(returncode=0),
            ) as run_mock:
                code = run_tests_batched.run_batched(
                    jobs=2,
                    batches=2,
                    coverage=False,
                    flutter_bin="flutter",
                    extra_args=[],
                    test_root=t_root,
                )
            self.assertEqual(0, code)
            cmd_default = run_mock.call_args.args[0]
            self.assertIn("--exclude-tags", cmd_default)
            idx = cmd_default.index("--exclude-tags")
            self.assertEqual("performance", cmd_default[idx + 1])
            self.assertNotIn("test/performance/bench_test.dart", cmd_default)

            with mock.patch.object(run_tests_batched, "ROOT", root), mock.patch.object(
                run_tests_batched.subprocess,
                "run",
                return_value=mock.Mock(returncode=0),
            ) as run_mock:
                code_inc = run_tests_batched.run_batched(
                    jobs=2,
                    batches=2,
                    coverage=False,
                    flutter_bin="flutter",
                    extra_args=[],
                    include_performance=True,
                    test_root=t_root,
                )
            self.assertEqual(0, code_inc)
            cmd_inc = run_mock.call_args.args[0]
            self.assertNotIn("--exclude-tags", cmd_inc)
            self.assertIn("test/performance/bench_test.dart", cmd_inc)

    def test_parse_args_include_performance_flag(self) -> None:
        self.assertFalse(run_tests_batched.parse_args([]).include_performance)
        self.assertTrue(
            run_tests_batched.parse_args(["--include-performance"]).include_performance,
        )


class RunChangedTestsTest(unittest.TestCase):
    def test_resolve_test_targets_maps_features_and_falls_back_to_arch(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "test" / "features" / "tasks").mkdir(parents=True)
            (root / "test" / "architecture").mkdir(parents=True)
            t1 = root / "test" / "features" / "tasks" / "calendar_test.dart"
            t1.write_text("void main() {}", encoding="utf-8")

            mapped = run_changed_tests.resolve_test_targets(["lib/features/tasks/domain/foo.dart"], root)
            self.assertEqual(["test/features/tasks/calendar_test.dart"], mapped)

            fallback = run_changed_tests.resolve_test_targets(["README.md"], root)
            self.assertEqual(["test/architecture"], fallback)


if __name__ == "__main__":
    unittest.main()
