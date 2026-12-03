#!/bin/bash
# Notarize through another machine when this Mac's network can't reach Apple's notary service
# (seen 2026-12-04: every connection to appstoreconnect.apple.com fails from the home line).
#
#   NOTARY_VIA=root@host packaging/notarize-via-ssh.sh <file.zip|file.dmg>
#
# The App Store Connect key never leaves this Mac: a short-lived (20 min) token is signed here and
# only that token and the file go to the helper, which needs python3 with requests and boto3.
# Prints "status: Accepted" on success (the same line release.sh looks for). Then staple locally.
set -euo pipefail
F="${1:?file}"; VIA="${NOTARY_VIA:?NOTARY_VIA=user@host}"
: "${NOTARY_KEY:?}" "${NOTARY_KEY_ID:?}" "${NOTARY_ISSUER:?}"

token() {
  python3 - "$NOTARY_KEY" "$NOTARY_KEY_ID" "$NOTARY_ISSUER" <<'PY'
import base64, json, subprocess, sys, time
key, kid, iss = sys.argv[1:4]
b64 = lambda b: base64.urlsafe_b64encode(b).rstrip(b"=").decode()
now = int(time.time())
msg = b64(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode()) + "." + \
      b64(json.dumps({"iss": iss, "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"}).encode())
der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key], input=msg.encode(), capture_output=True, check=True).stdout
# DER ECDSA signature -> raw r||s (JWS)
def ints(d):
    i = 2 + (1 if d[1] & 0x80 else 0); out = []
    for _ in range(2):
        assert d[i] == 2; l = d[i + 1]; v = d[i + 2:i + 2 + l]; i += 2 + l
        out.append(v.lstrip(b"\0").rjust(32, b"\0"))
    return b"".join(out)
print(msg + "." + b64(ints(der)))
PY
}

remote_py='
import json, os, sys, time, hashlib, requests, boto3
tok, mode, arg = os.environ["NT"], sys.argv[1], sys.argv[2]
H = {"Authorization": "Bearer " + tok, "Content-Type": "application/json"}
API = "https://appstoreconnect.apple.com/notary/v2/submissions"
if mode == "submit":
    sha = hashlib.sha256(open(arg, "rb").read()).hexdigest()
    r = requests.post(API, headers=H, json={"submissionName": os.path.basename(arg), "sha256": sha}, timeout=60)
    r.raise_for_status(); a = r.json()["data"]["attributes"]
    s3 = boto3.client("s3", region_name="us-west-2", aws_access_key_id=a["awsAccessKeyId"],
                      aws_secret_access_key=a["awsSecretAccessKey"], aws_session_token=a["awsSessionToken"])
    s3.upload_file(arg, a["bucket"], a["object"])
    print(r.json()["data"]["id"])
elif mode == "status":
    r = requests.get(API + "/" + arg, headers=H, timeout=60); r.raise_for_status()
    print(r.json()["data"]["attributes"]["status"])
elif mode == "log":
    r = requests.get(API + "/" + arg + "/logs", headers=H, timeout=60); r.raise_for_status()
    u = r.json()["data"]["attributes"]["developerLogUrl"]; print(requests.get(u, timeout=60).text)
'
rf="/tmp/notarize-$$-$(basename "$F")"
scp -q "$F" "$VIA:$rf"
trap 'ssh -o BatchMode=yes "$VIA" "rm -f $rf" >/dev/null 2>&1 || true' EXIT
id="$(ssh -o BatchMode=yes "$VIA" "NT=$(token) python3 -c '$remote_py' submit $rf")"
echo "  id: $id"
for i in $(seq 1 90); do
  st="$(ssh -o BatchMode=yes "$VIA" "NT=$(token) python3 -c '$remote_py' status $id")"
  [ "$st" = "In Progress" ] || break; sleep 20
done
echo "  status: $st"
if [ "$st" != Accepted ]; then ssh -o BatchMode=yes "$VIA" "NT=$(token) python3 -c '$remote_py' log $id" | head -60; exit 1; fi
