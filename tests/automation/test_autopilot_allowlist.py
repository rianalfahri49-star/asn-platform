#!/usr/bin/env python3
"""Regression tests for the exact inline allowlist validators in the Autopilot workflow."""

from __future__ import annotations

import os
import re
import subprocess
import tempfile
import textwrap
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "sukses-cpns-codex-autopilot.yml"


def validator_blocks() -> list[str]:
    source = WORKFLOW.read_text(encoding="utf-8")
    matches = re.findall(
        r"(?m)^          python3 - <<'PY'\n(.*?)^          PY$",
        source,
        flags=re.DOTALL,
    )
    return [textwrap.dedent(block) for block in matches]


def git(cwd: Path, *args: str) -> bytes:
    return subprocess.check_output(["git", *args], cwd=cwd, stderr=subprocess.STDOUT)


class AutopilotAllowlistTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        blocks = validator_blocks()
        if len(blocks) != 2:
            raise AssertionError(f"Expected two inline validators, found {len(blocks)}")
        if blocks[0] != blocks[1]:
            raise AssertionError("Producer and publisher validators are not identical")
        cls.validator = blocks[0]

    def run_validator(self, workstream: str, files: dict[str, bytes], symlinks: tuple[str, ...] = ()) -> int:
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            git(root, "init", "-q")
            git(root, "config", "user.email", "autopilot-test@example.invalid")
            git(root, "config", "user.name", "Autopilot test")
            (root / "baseline.txt").write_text("baseline\n", encoding="utf-8")
            git(root, "add", "baseline.txt")
            git(root, "commit", "-qm", "baseline")

            for name, data in files.items():
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(data)
            for name in symlinks:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.symlink_to("baseline.txt")

            git(root, "add", "-A")
            patch = git(root, "diff", "--cached", "--binary", "HEAD")
            (root / "codex.patch").write_bytes(patch)
            env = dict(os.environ, WORKSTREAM=workstream)
            result = subprocess.run(
                ["python3", "-c", self.validator],
                cwd=root,
                env=env,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
            return result.returncode

    def test_producer_and_publisher_use_identical_policy(self) -> None:
        self.assertEqual(len(validator_blocks()), 2)
        self.assertEqual(validator_blocks()[0], validator_blocks()[1])

    def test_each_workstream_accepts_its_own_area(self) -> None:
        cases = {
            "master": "docs/notes.md",
            "website-user": "app/latihan/page.tsx",
            "website-admin": "app/admin/page.tsx",
            "apk-user": "android-app/lib/main.dart",
            "apk-admin": "apps/admin_mobile/lib/app.dart",
            "content-bank": "docs/content-bank/batch.md",
            "docs-and-tests": "tests/automation/example.test.py",
        }
        for workstream, path in cases.items():
            with self.subTest(workstream=workstream):
                self.assertEqual(self.run_validator(workstream, {path: b"valid\n"}), 0)

    def test_each_workstream_rejects_another_owners_area(self) -> None:
        cases = {
            "master": "app/admin/page.tsx",
            "website-user": "app/admin/page.tsx",
            "website-admin": "app/latihan/page.tsx",
            "apk-user": "apps/admin_mobile/lib/app.dart",
            "apk-admin": "android-app/lib/main.dart",
            "content-bank": "app/admin/page.tsx",
            "docs-and-tests": "supabase/migrations/unsafe.sql",
        }
        for workstream, path in cases.items():
            with self.subTest(workstream=workstream):
                self.assertNotEqual(self.run_validator(workstream, {path: b"blocked\n"}), 0)

    def test_secret_like_file_is_rejected_inside_allowed_area(self) -> None:
        self.assertNotEqual(
            self.run_validator("website-user", {"app/latihan/.env.local": b"NOT_A_REAL_SECRET"}),
            0,
        )

    def test_symlink_is_rejected(self) -> None:
        self.assertNotEqual(
            self.run_validator("website-user", {}, ("app/latihan/link",)),
            0,
        )

    def test_secret_like_token_is_rejected(self) -> None:
        token = b"sk-" + b"proj-" + (b"A" * 32)
        self.assertNotEqual(
            self.run_validator("website-user", {"app/latihan/config.ts": b"const apiKey = '" + token + b"';"}),
            0,
        )

    def test_private_key_material_is_rejected(self) -> None:
        header = b"-----BEGIN " + b"PRIVATE KEY-----"
        self.assertNotEqual(
            self.run_validator("website-user", {"app/latihan/config.ts": header}),
            0,
        )

    def test_nested_agent_and_protected_docs_are_rejected(self) -> None:
        for path in ("app/latihan/AGENTS.md", "docs/project-governance/policy.md",
                     "docs/automation/guide.md", ".github/workflows/extra.yml"):
            with self.subTest(path=path):
                self.assertNotEqual(
                    self.run_validator("docs-and-tests", {path: b"blocked\\n"}),
                    0,
                )

    def test_more_than_sixty_files_is_rejected(self) -> None:
        files = {f"app/latihan/page-{index}.tsx": b"x\n" for index in range(61)}
        self.assertNotEqual(self.run_validator("website-user", files), 0)

    def test_patch_larger_than_five_mib_is_rejected(self) -> None:
        self.assertNotEqual(
            self.run_validator("website-user", {"app/latihan/large.tsx": b"x" * (5 * 1024 * 1024 + 1)}),
            0,
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
