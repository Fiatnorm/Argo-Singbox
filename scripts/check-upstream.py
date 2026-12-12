"""Email SBA and ArgoX changes, then persist the notified revisions."""

import base64
import json
import os
import smtplib
import ssl
from email.message import EmailMessage
from urllib.parse import urlencode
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


def upstream_snapshot(repo):
    head = github(f"repos/{repo}/commits?per_page=1")[0]
    releases = github(f"repos/{repo}/releases?per_page=1")
    release = releases[0] if releases else None
    return (
        {
            "commit": head["sha"],
            "release": (
                {"id": release["id"], "tag": release["tag_name"], "url": release["html_url"]}
                if release
                else None
            ),
        },
        head["commit"]["message"].partition("\n")[0],
    )


def change_summary(repo, previous, current, subject):
    url = f"https://github.com/{repo}"
    lines = [repo]
    if previous["commit"] != current["commit"]:
        old = previous["commit"]
        new = current["commit"]
        lines.extend((
            f"默认分支 {old[:12]} → {new[:12]}",
            f"最新提交 {subject}",
            f"比较变更 {url}/compare/{old}...{new}",
            f"查看提交 {url}/commit/{new}",
        ))
    if previous["release"] != current["release"]:
        release = current["release"]
        lines.append(f"Release {release['tag']} · {release['url']}" if release else f"查看 Releases {url}/releases")
    return "\n".join(lines)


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
        snapshot, subject = upstream_snapshot(repo)
        current[repo] = snapshot
        if snapshot != previous[repo]:
            updates.append(change_summary(repo, previous[repo], snapshot, subject))
            print(f"{repo}: upstream change detected.")
        else:
            print(f"{repo}: no upstream change.")

    if not updates:
        return
    if missing:
        print("::warning::Updates pending. Configure " + ", ".join(missing))
        return

    deliver("[Argo-Singbox] SBA / ArgoX 上游更新", "\n\n".join(updates))
    content = (json.dumps(current, indent=2, sort_keys=True) + "\n").encode()
    github(target, {
        "branch": STATE_BRANCH,
        "sha": stored["sha"],
        "message": "Record notified upstream revisions",
        "content": base64.b64encode(content).decode(),
    })
    print("Update email accepted by SMTP. Checkpoint saved.")


if __name__ == "__main__":
    main()
