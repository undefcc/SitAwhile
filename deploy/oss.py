#!/usr/bin/env python3
"""Tiny Alibaba Cloud OSS helper: upload a file and print a presigned GET URL.

Uses OSS V1 signature so it needs no SDK. Credentials come from the
environment (OSS_ACCESS_KEY_ID / OSS_ACCESS_KEY_SECRET) or from a credentials
file passed as OSS_ENV_FILE.
"""
import base64, hashlib, hmac, email.utils, os, sys, urllib.parse, urllib.request

BUCKET = os.environ.get("OSS_BUCKET", "ccbit-test")
ENDPOINT = os.environ.get("OSS_ENDPOINT", "oss-cn-shenzhen.aliyuncs.com")
AK = os.environ.get("OSS_ACCESS_KEY_ID", "")
SK = os.environ.get("OSS_ACCESS_KEY_SECRET", "")


def _host():
    return f"{BUCKET}.{ENDPOINT}"


def _sign(string_to_sign: str) -> str:
    return base64.b64encode(hmac.new(SK.encode(), string_to_sign.encode(), hashlib.sha1).digest()).decode()


def upload(local_path: str, object_key: str) -> str:
    """PUT the file to OSS, then return a presigned GET URL valid for an hour."""
    with open(local_path, "rb") as fh:
        data = fh.read()
    date = email.utils.formatdate(usegmt=True)
    sts = f"PUT\n\napplication/octet-stream\n{date}\n/{BUCKET}/{object_key}"
    headers = {
        "Date": date,
        "Authorization": f"OSS {AK}:{_sign(sts)}",
        "Content-Type": "application/octet-stream",
    }
    req = urllib.request.Request(f"https://{_host()}/{object_key}", data=data, headers=headers, method="PUT")
    with urllib.request.urlopen(req, timeout=120) as resp:
        if resp.status not in (200, 201):
            raise SystemExit(f"upload failed: {resp.status}")
    expires = int(__import__("time").time()) + 3600
    sts = f"GET\n\n\n{expires}\n/{BUCKET}/{object_key}"
    sig = urllib.parse.quote_plus(_sign(sts))
    return (
        f"https://{_host()}/{object_key}"
        f"?OSSAccessKeyId={urllib.parse.quote_plus(AK)}&Expires={expires}&Signature={sig}"
    )


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] != "upload":
        raise SystemExit("usage: oss.py upload <local-file> <object-key>")
    print(upload(sys.argv[2], sys.argv[3]))
