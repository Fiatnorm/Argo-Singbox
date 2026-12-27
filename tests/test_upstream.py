"""Offline regression tests for the upstream notification workflow."""
import base64
import json
import os
from pathlib import Path
import runpy
import unittest
from unittest.mock import Mock, patch

main = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/check-upstream.py"))["main"]
monitor = main.__globals__
SBA, ARGO = monitor["UPSTREAMS"]


def commit(sha, message, parent="old"):
    return {"sha": sha, "commit": {"message": message}, "parents": [{"sha": parent}]}


class MonitorTest(unittest.TestCase):
    def setUp(self):
        self.state = {repo: {"commit": "old", "release": None} for repo in (SBA, ARGO)}
        self.heads = {
            SBA: commit("a00b09abc", "v1.1.10 feat: 订阅链接稳定化"),
            ARGO: commit("b44c2fbcd", "v2.2.4 feat: watch\n- add watch\n\nv2.2.4 feat: 监控 "
                         "https://github.com/fscarmen/ArgoX/issues/100\n\n- 新增 watch"),
        }
        self.releases = []
        self.mail = Mock()
        env = dict.fromkeys(monitor["MAIL_SETTINGS"], "test")
        env.update(GITHUB_REPOSITORY="test/ags", SEND_TEST_EMAIL="false")
        for context in (patch.dict(os.environ, env), patch.dict(monitor, github=self.api, send_email=self.mail)):
            context.start()
            self.addCleanup(context.stop)

    def api(self, path, payload=None):
        if payload:
            self.state = json.loads(base64.b64decode(payload["content"]))
        elif "/contents/" in path:
            return {"sha": "file", "content": base64.b64encode(json.dumps(self.state).encode())}
        elif "/compare/" in path:
            return {"commits": self.commits, "total_commits": len(self.commits)}
        elif "/releases?" in path:
            return self.releases if ARGO in path else []
        elif "/commits/" in path:
            return self.heads[ARGO]
        else:
            return [self.heads[ARGO if ARGO in path else SBA]]

    def test_digest_and_delayed_release(self):
        main()
        main()
        self.releases = [{"id": 1, "tag_name": "v2.2.4", "html_url": "url"}]
        main()
        self.mail.assert_called_once()
        subject, body = self.mail.call_args.args
        for label in ("ArgoX b44c2fb", "sba a00b09a"):
            self.assertIn(label, subject)
            self.assertIn(label, body)
        self.assertIn("v2.2.4 feat: 监控 #100\n- 新增 watch", body)
        self.assertNotIn("add watch", body)

    def test_multiple_versions_and_unversioned_head(self):
        self.commits = [self.heads[ARGO], commit("next", "v2.2.5 修复"),
                        commit("again", "v2.2.5 重复"), commit("tip", "docs", "again")]
        self.heads[ARGO] = self.commits[-1]
        self.heads[SBA] = commit("docs", "更新说明")
        main()
        body = self.mail.call_args.args[1]
        self.assertIn("v2.2.4", body)
        self.assertEqual(body.count("v2.2.5"), 1)
        self.assertNotIn("sba", body)
        main()
        self.mail.assert_called_once()

    def test_release_only(self):
        self.heads[ARGO] = commit("tip", "docs")
        self.heads[SBA] = commit("old", "docs")
        main()
        self.mail.assert_not_called()
        self.releases = [{"id": 2, "tag_name": "v3.0.0", "html_url": "url", "body": "正式发布"}]
        main()
        main()
        self.mail.assert_called_once()
        self.assertIn("v3.0.0\n正式发布", self.mail.call_args.args[1])

    def test_retry(self):
        self.mail.side_effect = OSError()
        with self.assertRaises(SystemExit):
            main()
        self.assertEqual(self.state[ARGO]["commit"], "old")
        self.mail.side_effect = None
        main()
        self.assertEqual(self.state[ARGO]["commit"], "b44c2fbcd")


if __name__ == "__main__":
    unittest.main()
