"""Plan first, then prune only completed KangWrt runs and recognized releases."""
import json
import os
import subprocess
from collections import defaultdict
from pathlib import Path

CLEANUP = ".github/workflows/Cleanup-Releases.yml"
BUILDS = {
    f".github/workflows/{name}.yml"
    for name in ("KangWrt-Daily", "KangWrt-MediaTek", "KangWrt-Qualcomm", "Build-OpenWrt")
}
RELEASE_FILTER = Path(__file__).with_name("old-releases.sh")


def old_runs(runs, protected):
    groups = defaultdict(list)
    for run in runs:
        if run["path"] not in BUILDS | {CLEANUP} or run["head_branch"] != "main":
            continue
        if run["event"] not in {"schedule", "workflow_dispatch", "workflow_run"}:
            continue
        if run["status"] == "completed":
            groups[run["workflow_id"], run["event"]].append(run)

    keep = set(protected)
    for group in groups.values():
        # Run numbers are stable across retries. Never use the API page order.
        group.sort(key=lambda r: (r["run_number"], r["id"]), reverse=True)
        keep.add(group[0]["id"])
        success = next((r for r in group if r["conclusion"] == "success"), None)
        if success:
            keep.add(success["id"])
    return sorted({r["id"] for group in groups.values() for r in group} - keep)


def old_tags(releases):
    tags = {r["tag_name"] for r in releases if not r["draft"] and not r["prerelease"]}
    result = subprocess.run(
        ["bash", RELEASE_FILTER.as_posix()], input="".join(tag + "\n" for tag in tags).encode(),
        capture_output=True, check=True,
    )
    return sorted(tags.intersection(result.stdout.decode().splitlines()))


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def pages(repo, endpoint):
    data = gh("api", "--paginate", "--slurp", f"repos/{repo}/{endpoint}?per_page=100")
    return json.loads(data)


def active(runs):
    return any(r["path"] in BUILDS and r["status"] != "completed" for r in runs)


def clean(repo, protected, apply, *, runs_only=False):
    def snapshot():
        return [r for page in pages(repo, "actions/runs") for r in page["workflow_runs"]]

    runs = snapshot()
    if active(runs):
        print("::notice::仍有构建等待或运行中，本轮不清理。")
        return
    ids = old_runs(runs, protected)
    tags = []
    if not runs_only:
        releases = [r for page in pages(repo, "releases") for r in page]
        tags = old_tags(releases)
    print("旧发布", tags, "\n旧运行记录", ids, flush=True)
    if not apply:
        print("仅预览，未删除任何内容。")
        return
    # Recheck after pagination in case a build started while planning.
    latest = snapshot()
    if active(latest):
        print("::notice::发现新构建，本轮不清理。")
        return
    for tag in tags:
        gh("release", "delete", tag, "--repo", repo, "--yes", "--cleanup-tag")
    for run_id in sorted(set(ids).intersection(old_runs(latest, protected))):
        path = f"repos/{repo}/actions/runs/{run_id}"
        current = json.loads(gh("api", path))
        if current["status"] == "completed" and current["id"] == run_id:
            gh("api", "--method", "DELETE", path)


if __name__ == "__main__":
    protected = {int(os.environ["GITHUB_RUN_ID"])}
    if os.getenv("BUILD_RUN_ID"):
        protected.add(int(os.environ["BUILD_RUN_ID"]))
    clean(os.environ["GITHUB_REPOSITORY"], protected, os.getenv("APPLY") == "true",
          runs_only=bool(os.getenv("BUILD_RUN_ID")))
