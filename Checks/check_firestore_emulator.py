"""Run ONLY against a local synthetic Firestore emulator, never production."""
import base64
import json
import os
import time
import urllib.request
import urllib.error
import uuid

host = os.environ.get("SHIFT_TEST_EMULATOR_HOST", "127.0.0.1:8787")
assert host.startswith("127.0.0.1:") or host.startswith("localhost:"), "local emulator only"
project = "demo-shift-tracker"
root = f"http://{host}/v1/projects/{project}/databases/(default)/documents/"
alice = "alice-" + uuid.uuid4().hex
bob = "bob-" + uuid.uuid4().hex
record = str(uuid.uuid4())
op = str(uuid.uuid4())
path = f"shiftTrackerUsers/{alice}/shifts/{record}"
retirement = f"shiftTrackerRetirements/{alice}"

def token(uid):
    def b(value):
        return base64.urlsafe_b64encode(json.dumps(value).encode()).decode().rstrip("=")
    now = int(time.time())
    return b({"alg": "none", "typ": "JWT"}) + "." + b({
        "sub": uid, "user_id": uid, "aud": project,
        "iss": f"https://securetoken.google.com/{project}", "iat": now, "exp": now + 3600,
        "firebase": {"sign_in_provider": "custom"},
    }) + "."

def field(value):
    if value is None: return {"nullValue": None}
    if isinstance(value, bool): return {"booleanValue": value}
    if isinstance(value, int): return {"integerValue": str(value)}
    return {"stringValue": value}

def request(method, path, uid, values=None):
    headers = {"Content-Type": "application/json"}
    if uid: headers["Authorization"] = "Bearer " + token(uid)
    data = None if values is None else json.dumps({"fields": {k: field(v) for k, v in values.items()}}).encode()
    req = urllib.request.Request(root + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=10) as response:
            return response.status
    except urllib.error.HTTPError as e:
        return e.code

def expect(label, method, path, uid, expected, values=None):
    actual = request(method, path, uid, values)
    assert actual == expected, (label, actual, expected)
    print("PASS:", label)

wire = dict(revision=1, operationID=op, deleted=False, startMS=100000, endMS=3700000,
            breakMinutes=15, name="Synthetic Shift", rateCents=2000, rateUpdatedMS=None)

expect("unauthenticated create denied", "PATCH", path, None, 403, wire)
expect("cross-account create denied", "PATCH", path, bob, 403, wire)
expect("owner invalid initial revision denied", "PATCH", path, alice, 403, dict(wire, revision=2))
expect("owner malformed duration denied", "PATCH", path, alice, 403, dict(wire, endMS=100001))
expect("owner unknown field denied", "PATCH", path, alice, 403, dict(wire, extraneous="invalid"))
expect("owner create allowed", "PATCH", path, alice, 200, wire)
expect("owner read allowed", "GET", path, alice, 200)
expect("other account read denied", "GET", path, bob, 403)
expect("unauthenticated read denied", "GET", path, None, 403)
expect("owner list allowed", "GET", f"shiftTrackerUsers/{alice}/shifts", alice, 200)
expect("other account list denied", "GET", f"shiftTrackerUsers/{alice}/shifts", bob, 403)
expect("stale revision denied", "PATCH", path, alice, 403, dict(wire, rateCents=2100))
expect("revision jump denied", "PATCH", path, alice, 403, dict(wire, revision=3, operationID=str(uuid.uuid4())))
expect("next revision allowed", "PATCH", path, alice, 200, dict(wire, revision=2, operationID=str(uuid.uuid4())))
expect("cross-account update denied", "PATCH", path, bob, 403, dict(wire, revision=3, operationID=str(uuid.uuid4())))
expect("hard deletion before retirement denied", "DELETE", path, alice, 403)
tombstone = dict(revision=3, operationID=str(uuid.uuid4()), deleted=True, startMS=None, endMS=None,
                 breakMinutes=None, name=None, rateCents=None, rateUpdatedMS=None)
expect("tombstone permitted", "PATCH", path, alice, 200, tombstone)
expect("other account retirement denied", "PATCH", retirement, bob, 403, {"retiring": True})
expect("owner retirement allowed", "PATCH", retirement, alice, 200, {"retiring": True})
expect("retired account cannot update", "PATCH", path, alice, 403, dict(wire, revision=4, operationID=str(uuid.uuid4())))
expect("owner purge allowed after retirement", "DELETE", path, alice, 200)
expect("retired account cannot recreate", "PATCH", path, alice, 403, wire)
expect("retirement removal denied", "DELETE", retirement, alice, 403)
expect("unrelated collection denied", "PATCH", f"other/{record}", alice, 403, wire)
print("24 emulator security-rule scenarios passed.")
