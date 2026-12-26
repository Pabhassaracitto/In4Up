#!/usr/bin/env python3
"""Regression checks for HUB-only README writes and transient PR statistics."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parent.parent


class ReadmeBranchPolicyTests(unittest.TestCase):
    def test_bot_only_runs_on_hub_even_when_dispatched(self):
        text = (ROOT / '.github/workflows/readme_stats_fix.yml').read_text()
        self.assertIn("branches: ['arena/01a0251e-in4up']", text)
        self.assertIn("if: github.ref == 'refs/heads/arena/01a0251e-in4up'", text)
        self.assertNotIn("branches: ['arena/**']", text)

    def test_design_checks_transient_copy_and_restores_it(self):
        text = (ROOT / '.github/workflows/design_guard.yml').read_text()
        self.assertIn("github.event_name != 'pull_request'", text)
        self.assertIn("git restore --worktree README.md README.vi.md", text)
        self.assertIn('r.ghi(r.measure()); sys.exit(r.chay_check())', text)
        self.assertIn('python3 tool/refresh_readme_stats.py --check', text)

    def test_roadmap_counts_follow_kanban(self):
        import sys
        sys.path.insert(0, str(ROOT / 'tool'))
        import readme_stats_fix as fixer
        counts = {'kanban_status': {'doing': 121}}
        self.assertIn('**121** cards in flight', fixer.DONG_EN[16](counts))
        self.assertIn('**121** thẻ đang làm', fixer.DONG_VI[16](counts))

    def test_labeled_counts_update_only_target_lines(self):
        import sys
        import tempfile
        sys.path.insert(0, str(ROOT / 'tool'))
        import readme_stats_fix as fixer
        stats = fixer.measure()
        stats['features_modules'] = 4321
        stats['features_files'] = 8765
        stats['kanban_status'] = dict(stats['kanban_status'], doing=3456, proposed=2345)
        with tempfile.TemporaryDirectory() as tmp:
            for name, table, substitutions, extra, feature_line, roadmap_line in (
                ('README.md', fixer.DONG_EN, fixer.THAY_SO_EN, fixer._so_trong_dong,
                 447, 616),
                ('README.vi.md', fixer.DONG_VI, fixer.THAY_SO_VI, fixer._so_trong_dong_vi,
                 441, 590),
            ):
                target = Path(tmp) / name
                target.write_text((ROOT / name).read_text())
                before = target.read_text().splitlines()
                warnings = fixer.ap_dung(stats, target, table, substitutions, extra(stats))
                self.assertEqual([], warnings)
                after = target.read_text().splitlines()
                self.assertIn('**4321**', after[feature_line - 1])
                self.assertIn('**8765', after[feature_line - 1])
                self.assertIn('**3456**', after[roadmap_line - 1])
                self.assertIn('**2345**', after[roadmap_line - 1])
                self.assertEqual(before[feature_line], after[feature_line])
                # A changed label fails closed and is not overwritten.
                after[feature_line - 1] = 'changed label'
                target.write_text('\n'.join(after) + '\n')
                warnings = fixer.ap_dung(stats, target, table, substitutions, extra(stats))
                self.assertTrue(any(f'dòng {feature_line}' in w for w in warnings))
                self.assertEqual('changed label', target.read_text().splitlines()[feature_line - 1])

    def test_readmes_still_protected(self):
        rules = (ROOT / 'tool/nam_cham.txt').read_text()
        for path in ('README.md', 'README.vi.md'):
            self.assertIn(f'CAM|{path}|', rules)


if __name__ == '__main__':
    unittest.main()
