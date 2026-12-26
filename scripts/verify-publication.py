#!/usr/bin/env python3
"""Verify public GitHub source and every Release asset without authentication."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import urllib.request

ROOT = Path(__file__).resolve().parent.parent
REPO = "ng-trng-phcc/md05_ss11_bai_03"
TAG = "ss11-bai-03"
EVIDENCE = ROOT / "homework/session_11/exercise_03"
ASSETS = list(sorted(EVIDENCE.glob("[0-9][0-9]_*.png"))) + [
    EVIDENCE / "linux_commands.txt",
    ROOT / "nginx/production/https.conf",
    ROOT / "nginx/lab/default.conf",
    ROOT / "docker-compose.yml",
    *[ROOT / "certbot" / name for name in (
        "install-ubuntu.sh", "issue-certificate.sh", "renewal-systemd.md",
        "renewal-cron.example", "deploy-hook-reload-nginx.sh")],
    *[ROOT / "docs" / name for name in (
        "research-notes.md", "certificate-prerequisites.md",
        "https-configuration-report.md", "certificate-renewal-report.md",
        "verification-results.md")],
]


def download(url):
    request = urllib.request.Request(url, headers={
        "User-Agent": "rikkei-ss11-bai03-anonymous-verifier",
        "Cache-Control": "no-cache",
    })
    # No Authorization header, token, cookie or authenticated gh invocation.
    with urllib.request.urlopen(request, timeout=60) as response:
        assert response.status == 200, (url, response.status)
        return response.read()


def api(suffix=""):
    return json.loads(download(f"https://api.github.com/repos/{REPO}{suffix}"))


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()


def main():
    head = git("rev-parse", "HEAD")
    repo = api()
    assert repo["private"] is False and repo["visibility"] == "public"
    assert repo["default_branch"] == "main"
    commit = api("/commits/main")
    assert commit["sha"] == head
    assert commit["commit"]["message"] == "26-12-26 | md05_ss11_bài_03"
    for role in ("author", "committer"):
        identity = commit["commit"][role]
        assert identity["name"] == "ng.trgg.phcc"
        assert identity["email"] == "phuockt04062005@gmail.com"
    tag = api(f"/git/ref/tags/{TAG}")
    assert tag["object"]["type"] == "commit" and tag["object"]["sha"] == head
    tree = api(f"/git/trees/{head}?recursive=1")
    paths = {entry["path"] for entry in tree["tree"]}
    forbidden = [p for p in paths if p.startswith("certificates/")
                 or p == ".env" or p.endswith((".key", ".pem", ".p12", ".pfx"))]
    assert not forbidden, forbidden
    for required in (
        "nginx/production/https.conf", "certbot/install-ubuntu.sh",
        "certbot/issue-certificate.sh", "certbot/renewal-systemd.md",
        "scripts/generate-lab-certificates.sh", "scripts/verify-https.sh",
    ):
        assert required in paths, required
        raw = download(f"https://raw.githubusercontent.com/{REPO}/{head}/{required}")
        assert raw == (ROOT / required).read_bytes(), required
    print("Public visibility, main HEAD, author/committer, message, tag and source: VERIFIED")
    page = download(f"https://github.com/{REPO}").decode()
    assert '<article' in page and 'readme' in page.lower()
    readme = (ROOT / "README.md").read_text()
    for link in re.findall(r"!?\[[^\]]*\]\(([^)]+)\)", readme):
        if link.startswith(("https://", "http://", "#")):
            continue
        assert link in paths, link
        data = download(f"https://raw.githubusercontent.com/{REPO}/{head}/{link}")
        assert data == (ROOT / link).read_bytes(), link
    print("Rendered README, all relative links and all 12 screenshot downloads: VERIFIED")
    release = api(f"/releases/tags/{TAG}")
    assert not release["draft"] and not release["prerelease"]
    assert release["name"] == "Session 11 - Exercise 03 - HTTPS and Let's Encrypt Configuration"
    assert head in release["body"]
    assert len(ASSETS) == 26
    expected = {p.name: p for p in ASSETS}
    assert len(expected) == 26
    actual = {a["name"]: a for a in release["assets"]}
    assert set(expected) == set(actual), (set(expected) - set(actual), set(actual) - set(expected))
    for name, path in sorted(expected.items()):
        asset = actual[name]
        assert asset["state"] == "uploaded"
        local = path.read_bytes()
        assert asset["size"] == len(local) and len(local) > 0
        remote = download(asset["browser_download_url"])
        digest = hashlib.sha256(local).hexdigest()
        assert hashlib.sha256(remote).hexdigest() == digest
        if asset.get("digest"):
            assert asset["digest"] == f"sha256:{digest}"
        print(f"Asset VERIFIED: {name} ({len(local)} bytes) sha256={digest}")
    assert git("status", "--porcelain") == ""
    print("All 26 Release assets anonymously downloaded; byte sizes/SHA-256 match.")
    print("PUBLICATION VERIFICATION: PASS")


if __name__ == "__main__":
    main()
