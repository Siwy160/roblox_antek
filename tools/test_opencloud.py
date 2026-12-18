import json
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(__file__))
import opencloud  # noqa: E402


class FakeResponse:
    def __init__(self, status, body):
        self.status_code = status
        self._body = body
        self.text = json.dumps(body)

    def json(self):
        return self._body


class FakeSession:
    def __init__(self, posts=(), gets=()):
        self.posts = list(posts)
        self.gets = list(gets)
        self.calls = []

    def post(self, url, **kwargs):
        self.calls.append(("POST", url, kwargs))
        return self._next(self.posts)

    def get(self, url, **kwargs):
        self.calls.append(("GET", url, kwargs))
        return self._next(self.gets)

    @staticmethod
    def _next(queue):
        item = queue.pop(0)
        return item if isinstance(item, FakeResponse) else FakeResponse(200, item)


@pytest.fixture(autouse=True)
def no_sleep(monkeypatch):
    monkeypatch.setattr(opencloud, "POLL_SECONDS", 0)


def test_upload_sends_multipart_and_polls(tmp_path):
    f = tmp_path / "x.glb"
    f.write_bytes(b"glb")
    s = FakeSession(
        posts=[{"path": "operations/op1", "done": False}],
        gets=[{"done": True, "response": {"assetId": "555"}}],
    )
    assert opencloud.upload_asset(s, str(f), "Kit", "Model") == "555"
    method, url, kw = s.calls[0]
    assert (method, url) == ("POST", "https://apis.roblox.com/assets/v1/assets")
    assert json.loads(kw["files"]["request"][1]) == {
        "assetType": "Model",
        "displayName": "Kit",
        "description": "Kenney kit (CC0) for the fire game",
        "creationContext": {"creator": {"userId": "9906119751"}},
    }
    assert kw["files"]["fileContent"][2] == "model/gltf-binary"
    assert s.calls[1][:2] == ("GET", "https://apis.roblox.com/assets/v1/operations/op1")


def test_upload_content_types(tmp_path):
    assert opencloud.content_type("a.fbx") == "model/fbx"
    assert opencloud.content_type("a.png") == "image/png"
    assert opencloud.content_type("a.glb") == "model/gltf-binary"
    with pytest.raises(ValueError):
        opencloud.content_type("a.obj")


def test_upload_http_error_raises(tmp_path):
    f = tmp_path / "x.glb"
    f.write_bytes(b"glb")
    s = FakeSession(posts=[FakeResponse(403, {"message": "nope"})])
    with pytest.raises(opencloud.OpenCloudError) as e:
        opencloud.upload_asset(s, str(f), "Kit", "Model")
    assert "403" in str(e.value) and "nope" in str(e.value)


TASK = "universes/1/places/2/versions/3/luau-execution-sessions/s/tasks/t"


def test_luau_posts_polls_and_reads_logs():
    s = FakeSession(
        posts=[{"path": TASK, "state": "QUEUED"}],
        gets=[
            {"state": "PROCESSING"},
            {"state": "COMPLETE", "output": {"results": [1, "a"]}},
            {"luauExecutionSessionTaskLogs": [{"messages": ["hi", "there"]}]},
        ],
    )
    assert opencloud.run_luau(s, "return 1") == (["hi", "there"], [1, "a"])
    method, url, kw = s.calls[0]
    assert url == (
        "https://apis.roblox.com/cloud/v2/universes/10789926303/places/"
        "97844451154512/luau-execution-session-tasks"
    )
    assert kw["json"] == {"script": "return 1"}
    assert s.calls[1][1] == "https://apis.roblox.com/cloud/v2/" + TASK
    assert s.calls[3][1] == "https://apis.roblox.com/cloud/v2/" + TASK + "/logs"


def test_luau_failed_raises_with_logs():
    s = FakeSession(
        posts=[{"path": TASK, "state": "QUEUED"}],
        gets=[
            {"state": "FAILED", "error": {"code": "SCRIPT_ERROR", "message": "boom"}},
            {"luauExecutionSessionTaskLogs": [{"messages": ["before"]}]},
        ],
    )
    with pytest.raises(opencloud.OpenCloudError) as e:
        opencloud.run_luau(s, "error('boom')")
    assert "boom" in str(e.value)
    assert e.value.logs == ["before"]


def test_api_key_header_only_when_env_set(monkeypatch):
    monkeypatch.delenv("ROBLOX_API_KEY", raising=False)
    assert "x-api-key" not in opencloud.make_session().headers
    monkeypatch.setenv("ROBLOX_API_KEY", "k")
    assert opencloud.make_session().headers["x-api-key"] == "k"
