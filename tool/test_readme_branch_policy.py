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

    def test_readmes_still_protected(self):
        rules = (ROOT / 'tool/nam_cham.txt').read_text()
        for path in ('README.md', 'README.vi.md'):
            self.assertIn(f'CAM|{path}|', rules)


if __name__ == '__main__':
    unittest.main()
