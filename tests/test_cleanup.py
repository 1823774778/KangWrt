import json
import os
import shutil
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import cleanup


def run(number, workflow=1, **changes):
    data = dict(id=number, run_number=number, workflow_id=workflow,
                path=cleanup.CLEANUP if workflow == 2 else ".github/workflows/KangWrt-Daily.yml",
                event="workflow_run" if workflow == 2 else "schedule",
                status="completed", conclusion="success", head_branch="main")
    return dict(data, **changes)


# Git for Windows usually exposes git.exe but not bash.exe on PATH.
if os.name == "nt" and not shutil.which("bash") and shutil.which("git"):
    git_bin = Path(shutil.which("git")).parents[1] / "bin"
    os.environ["PATH"] = str(git_bin) + os.pathsep + os.environ["PATH"]


class CleanupTests(unittest.TestCase):
    def test_protect_latest_success_and_other_workflows(self):
        rows = [run(3, conclusion="failure"), run(1), run(2), run(4, 2), run(5, 2),
                run(6, event="workflow_dispatch"), run(7, 2, status="in_progress"),
                run(8, head_branch="dev"), run(9, path="unrelated.yml"),
                run(10, event="pull_request"), run(11, status="queued")]
        self.assertEqual(cleanup.old_runs(rows, {4, 7}), [1])
        self.assertEqual(cleanup.old_runs(rows[::-1], {1, 7}), [4])

    def test_drafts_and_prereleases_never_replace_stable(self):
        prefix = "X86-VIKINGYFY-owrt-26.12.30-04.00."
        rows = [dict(tag_name=prefix + str(i), draft=i == 13, prerelease=i == 12)
                for i in range(10, 14)]
        self.assertEqual(cleanup.old_tags(rows), [prefix + "10"])

    @patch.object(cleanup, "gh")
    def test_scheduled_history_cleanup_skips_releases(self, gh):
        runs = json.dumps([{"workflow_runs": [run(1)]}])
        gh.side_effect = [runs, runs]
        cleanup.clean("test/local", {1}, True, runs_only=True)
        self.assertTrue(all("actions/runs?" in c.args[-1] for c in gh.call_args_list))

    @patch.object(cleanup, "gh")
    def test_pagination_and_retry(self, gh):
        pages = json.dumps([{"workflow_runs": [run(2), run(1)]}, {"workflow_runs": [run(3)]}])
        gh.side_effect = [pages, "[[]]", pages, json.dumps(run(1, status="in_progress")),
                          json.dumps(run(2)), ""]
        cleanup.clean("test/local", set(), True)
        self.assertEqual([c.args for c in gh.call_args_list if "DELETE" in c.args],
                         [("api", "--method", "DELETE", "repos/test/local/actions/runs/2")])

    @patch.object(cleanup, "gh")
    def test_preview_and_concurrent_build(self, gh):
        idle = json.dumps([{"workflow_runs": [run(1), run(2)]}])
        busy = json.dumps([{"workflow_runs": [run(3, status="queued")]}])
        gh.side_effect = [idle, "[[]]", busy, idle, "[[]]", busy]
        cleanup.clean("test/local", set(), False)
        cleanup.clean("test/local", set(), True)
        cleanup.clean("test/local", set(), True)
        self.assertTrue(all("--paginate" in c.args for c in gh.call_args_list))


if __name__ == "__main__":
    unittest.main()
