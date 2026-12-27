"""Email SBA and ArgoX changes, then persist the notified revisions."""

import base64
import json
import os
import re
import smtplib
import ssl
from email.message import EmailMessage
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen

UPSTREAMS = ("fscarmen/sba", "fscarmen/ArgoX")
STATE_BRANCH = "codex/upstream-monitor-state"
MAIL_SETTINGS = (
    "UPSTREAM_SMTP_HOST",
    "UPSTREAM_SMTP_USER",
    "UPSTREAM_SMTP_PASSWORD",
    "UPSTREAM_MAIL_TO",
)


def github(path, payload=None):
    body = None if payload is None else json.dumps(payload).encode()
    request = Request(
        f"https://api.github.com/{path}",
        data=body,
        headers={"Accept": "application/vnd.github+json", "Content-Type": "application/json"},
        method="GET" if body is None else "PUT",
    )
    request.add_unredirected_header("Authorization", f"Bearer {os.environ['GH_TOKEN']}")
    with urlopen(request, timeout=25) as response:
        return json.load(response)


VERSION = re.compile(r"(?im)^\s*#*\s*\[?v?(\d+\.\d+\.\d+(?:-[\w.-]+)?)(?![\w.])")
CHINESE = re.compile(r"[\u3400-\u9fff]")


def notes(repo, message):
    message = re.sub(rf"https://github\.com/{re.escape(repo)}/issues/(\d+)", r"#\1", message)
    lines = [line.strip() for line in message.splitlines() if line.strip()]
    chinese = [line for line in lines if CHINESE.search(line)]
    return "\n".join(chinese or lines)


def new_commits(repo, old, head):
    if old == head["sha"]:
        return
    if len(head["parents"]) == 1 and head["parents"][0]["sha"] == old:
        yield head
        return
    path = f"repos/{repo}/compare/{old}...{head['sha']}"
    page = 1
    while True:
        result = github(f"{path}?per_page=100&page={page}")
        yield from result["commits"]
        if page * 100 >= result["total_commits"]:
            return
        page += 1


def upstream_updates(repo, previous):
    path = f"repos/{repo}"
    head = github(f"{path}/commits?per_page=1")[0]
    releases = github(f"{path}/releases?per_page=1")
    release = releases[0] if releases else None
    seen = set(previous.get("seen", []))
    if "seen" not in previous:
        # The legacy checkpoint already notified this head.
        seen.add(previous["commit"])
    old_release = previous["release"]
    if old_release:
        seen.add(old_release["tag"].lower().removeprefix("v"))
    updates = []

    def record(commit, tag="", body=""):
        sha = commit["sha"]
        message = commit["commit"]["message"]
        match = VERSION.search(tag) or VERSION.search(message)
        if not match and not tag:
            return
        version = match[1] if match else tag.lower()
        duplicate = sha in seen or version in seen
        seen.update((sha, version))
        if duplicate:
            return
        title = f"{repo.split('/')[-1]} {sha[:7]}"
        details = notes(repo, message)
        if tag and body and (CHINESE.search(body) or not CHINESE.search(message)):
            details = notes(repo, body)
        if not VERSION.search(details):
            details = f"{tag or 'v' + version}\n{details}"
        updates.append((title, f"{title}\n\n{details}\n\n查看提交  https://github.com/{repo}/commit/{sha}"))

    for commit in new_commits(repo, previous["commit"], head):
        record(commit)
    if release and (not old_release or release["id"] != old_release["id"]):
        tag = release["tag_name"]
        commit = github(f"{path}/commits/{quote(tag, safe='')}")
        record(commit, tag, release.get("body") or "")

    snapshot = {
        "commit": head["sha"],
        "release": (
            {"id": release["id"], "tag": release["tag_name"], "url": release["html_url"]}
            if release else None
        ),
        "seen": sorted(seen),
    }
    return snapshot, updates


def send_email(subject, body):
    host, user, password, recipient = (os.environ[name] for name in MAIL_SETTINGS)
    sender = os.environ.get("UPSTREAM_MAIL_FROM") or user
    message = EmailMessage()
    message["From"] = sender
    message["To"] = recipient
    message["Subject"] = subject
    message.set_content(body)

    port = int(os.environ.get("UPSTREAM_SMTP_PORT") or "465")
    context = ssl.create_default_context()
    if port == 465:
        connection = smtplib.SMTP_SSL(host, port, timeout=25, context=context)
    else:
        connection = smtplib.SMTP(host, port, timeout=25)
    try:
        if port != 465:
            connection.starttls(context=context)
        connection.login(user, password)
        if connection.send_message(message):
            raise smtplib.SMTPException("SMTP refused delivery")
    finally:
        connection.close()


def deliver(subject, body):
    try:
        send_email(subject, body)
    except (OSError, ValueError, smtplib.SMTPException) as error:
        raise SystemExit(f"Email delivery failed ({type(error).__name__}).") from None


def main():
    missing = [name for name in MAIL_SETTINGS if not os.environ.get(name)]
    if os.environ.get("SEND_TEST_EMAIL") == "true":
        if missing:
            raise SystemExit("SMTP settings missing: " + ", ".join(missing))
        deliver("[Argo-Singbox] 上游通知投递测试", "这是一封 GitHub Actions 上游更新通知测试邮件。")
        print("Test email accepted by SMTP.")
        return

    target = f"repos/{os.environ['GITHUB_REPOSITORY']}/contents/upstream-state.json"
    stored = github(f"{target}?{urlencode({'ref': STATE_BRANCH})}")
    previous = json.loads(base64.b64decode(stored["content"]))
    current = {}
    updates = []
    for repo in UPSTREAMS:
        current[repo], changes = upstream_updates(repo, previous[repo])
        updates.extend(changes)
        print(f"{repo}: {len(changes)} new versions.")

    if updates:
        if missing:
            print("::warning::Updates pending. Configure " + ", ".join(missing))
            return
        titles = "、".join(title for title, _ in updates)
        body = "\n\n────────────────────\n\n".join(section for _, section in updates)
        deliver(f"[Argo-Singbox] 上游更新 · {titles}", body)
    elif current == previous:
        return

    content = (json.dumps(current, indent=2, sort_keys=True) + "\n").encode()
    github(target, {
        "branch": STATE_BRANCH,
        "sha": stored["sha"],
        "message": "Record notified upstream revisions",
        "content": base64.b64encode(content).decode(),
    })
    print("Upstream checkpoint saved.")


if __name__ == "__main__":
    main()
