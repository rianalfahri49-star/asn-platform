#!/usr/bin/env python3
"""Static regression checks for the Copilot Free two-slot workflow."""

from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "sukses-cpns-codex-autopilot.yml"


class CopilotFreeWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.source = WORKFLOW.read_text(encoding="utf-8")

    def test_uses_copilot_free_without_openai_secret(self):
        self.assertIn("@github/copilot@1.0.48", self.source)
        self.assertIn("copilot-requests: write", self.source)
        self.assertNotIn("OPENAI_API_KEY", self.source)
        self.assertNotIn("openai/codex-action", self.source)

    def test_has_two_independent_concurrency_slots(self):
        self.assertIn("slot-1", self.source)
        self.assertIn("slot-2", self.source)
        self.assertIn("github.event.inputs.slot", self.source)
        self.assertIn("cancel-in-progress: false", self.source)

    def test_no_schedule_or_automatic_pr_trigger(self):
        self.assertIn("workflow_dispatch:", self.source)
        self.assertNotRegex(self.source, r"(?m)^\s+schedule:")
        self.assertNotRegex(self.source, r"(?m)^\s+pull_request:")

    def test_no_blanket_cli_permissions(self):
        self.assertNotIn("--allow-all", self.source)
        self.assertNotIn("--yolo", self.source)
        self.assertIn("--allow-tool='read,write,", self.source)

    def test_zero_cost_billing_guard_blocks_ai_by_default(self):
        self.assertIn("billing_guard:", self.source)
        self.assertIn("needs: billing_guard", self.source)
        self.assertIn("COPILOT_ZERO_COST_CONFIRMED", self.source)
        self.assertIn("ACTIONS_ZERO_COST_CONFIRMED", self.source)
        self.assertIn('!= "true"', self.source)

    def test_ai_job_cannot_publish_or_deploy(self):
        self.assertIn("copilot-requests: write", self.source)
        self.assertIn("open_draft_pr:", self.source)
        self.assertIn("pull-requests: write", self.source)
        self.assertIn("contents: read", self.source)


if __name__ == "__main__":
    unittest.main()
