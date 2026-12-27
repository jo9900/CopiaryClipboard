#!/usr/bin/env python3
"""Sync docs/store and docs/screenshots/store to a draft App Store version.

Prints the plan by default; --apply writes it. It never submits a version for review.
Reads ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH from the environment and never prints them.
"""
import argparse
import base64
import hashlib
import json
import os
import pathlib
import subprocess
import time
import urllib.error
import urllib.request

API = "https://api.appstoreconnect.apple.com"
APP = "6812302284"
SUPPORT_URL = "https://github.com/jo9900/CopiaryClipboard/issues"
PRIVACY_URL = "https://github.com/jo9900/CopiaryClipboard/blob/release/docs/privacy.md"
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}
ROOT = pathlib.Path(__file__).resolve().parent.parent


def encode(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=")


def token():
    now = int(time.time())
    header = {"alg": "ES256", "kid": os.environ["ASC_KEY_ID"], "typ": "JWT"}
    claims = {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}
    message = b".".join(encode(json.dumps(part).encode()) for part in (header, claims))
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", os.environ["ASC_KEY_PATH"]],
                         input=message, capture_output=True, check=True).stdout
    # A DER sequence of two short integers; the token needs both as 32 fixed bytes.
    signature, offset = b"", 2
    for _ in range(2):
        length = der[offset + 1]
        signature += der[offset + 2:offset + 2 + length].lstrip(b"\0").rjust(32, b"\0")
        offset += 2 + length
    return (message + b"." + encode(signature)).decode()


def call(method, path, body=None):
    request = urllib.request.Request(API + path if path.startswith("/") else path, method=method,
                                     data=json.dumps(body).encode() if body else None,
                                     headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            data = response.read()
    except urllib.error.HTTPError as error:
        raise SystemExit(f"{method} {path}: HTTP {error.code}\n{error.read().decode()}")
    return json.loads(data) if data else {}


def resource(kind, attributes, identifier=None, **relationships):
    data = {"type": kind, "attributes": attributes}
    if identifier:
        data["id"] = identifier
    if relationships:
        data["relationships"] = {key: {"data": {"type": value[0], "id": value[1]}} for key, value in relationships.items()}
    return {"data": data}


def localizations(path):
    return {item["attributes"]["locale"]: item for item in call("GET", path + "?limit=200")["data"]}


def save(kind, existing, attributes, locale, **parent):
    if existing:
        call("PATCH", f"/v1/{kind}/{existing['id']}", resource(kind, attributes, existing["id"]))
        return existing["id"]
    return call("POST", f"/v1/{kind}", resource(kind, {"locale": locale, **attributes}, **parent))["data"]["id"]


def upload(set_id, path):
    data = path.read_bytes()
    created = call("POST", "/v1/appScreenshots", resource(
        "appScreenshots", {"fileName": path.name, "fileSize": len(data)}, appScreenshotSet=("appScreenshotSets", set_id)))["data"]
    for part in created["attributes"]["uploadOperations"]:
        chunk = data[part["offset"]:part["offset"] + part["length"]]
        headers = {header["name"]: header["value"] for header in part["requestHeaders"]}
        request = urllib.request.Request(part["url"], method=part["method"], data=chunk, headers=headers)
        urllib.request.urlopen(request, timeout=120).close()
    call("PATCH", f"/v1/appScreenshots/{created['id']}", resource(
        "appScreenshots", {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}, created["id"]))
    return created["id"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("version")
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--texts-only", action="store_true", help="leave the screenshots as they are")
    options = parser.parse_args()
    listings = {path.stem: json.loads(path.read_text("utf-8")) for path in sorted((ROOT / "docs/store").glob("*.json"))}
    images = {locale: sorted((ROOT / "docs/screenshots/store" / locale).glob("*.png")) for locale in listings}

    print("App:", call("GET", f"/v1/apps/{APP}")["data"]["attributes"]["bundleId"])
    versions = call("GET", f"/v1/apps/{APP}/appStoreVersions?filter[platform]=MAC_OS&limit=10")["data"]
    for item in versions:
        print("Version:", item["attributes"]["versionString"], item["attributes"]["appStoreState"])
    draft = next((item for item in versions if item["attributes"]["appStoreState"] in EDITABLE), None)
    if draft and draft["attributes"]["versionString"] != options.version:
        raise SystemExit("Another draft version exists; not touching it.")
    if any(item["attributes"]["versionString"] == options.version for item in versions) and not draft:
        raise SystemExit("This version is no longer editable.")
    if not options.apply:
        if draft:
            print("Draft locales:", ", ".join(localizations(f"/v1/appStoreVersions/{draft['id']}/appStoreVersionLocalizations")))
        for info in call("GET", f"/v1/apps/{APP}/appInfos")["data"]:
            print("App info:", info["attributes"]["appStoreState"],
                  ", ".join(localizations(f"/v1/appInfos/{info['id']}/appInfoLocalizations")))
        for locale in listings:
            print("Would write:", locale, len(images[locale]), "screenshots")
        return
    missing = [locale for locale, files in images.items() if len(files) != 3]
    if missing:
        raise SystemExit(f"Screenshots missing: {missing}")
    # Apple accepts keyboard symbols in the description and release notes, but not here.
    symbols = [locale for locale, listing in listings.items()
               if any(symbol in listing["promotionalText"] for symbol in "\u2318\u2325\u21e7\u2303")]
    if symbols:
        raise SystemExit(f"Remove the keyboard symbols from the promotional text in: {symbols}")

    if not draft:
        draft = call("POST", "/v1/appStoreVersions", resource(
            "appStoreVersions", {"platform": "MAC_OS", "versionString": options.version}, app=("apps", APP)))["data"]
        print("Created draft", options.version)
    infos = [info for info in call("GET", f"/v1/apps/{APP}/appInfos")["data"] if info["attributes"]["appStoreState"] in EDITABLE]
    if len(infos) != 1:
        raise SystemExit("Expected one editable app info record.")
    info = infos[0]["id"]

    for locale, listing in listings.items():
        names = localizations(f"/v1/appInfos/{info}/appInfoLocalizations")
        save("appInfoLocalizations", names.get(locale),
             {"name": listing["name"], "subtitle": listing["subtitle"], "privacyPolicyUrl": PRIVACY_URL},
             locale, appInfo=("appInfos", info))
        # Read again, because adding a language to the app can also add it to the version.
        texts = localizations(f"/v1/appStoreVersions/{draft['id']}/appStoreVersionLocalizations")
        text = save("appStoreVersionLocalizations", texts.get(locale),
                    {key: listing[key] for key in ("description", "keywords", "promotionalText", "whatsNew")}
                    | {"supportUrl": SUPPORT_URL}, locale, appStoreVersion=("appStoreVersions", draft["id"]))
        if options.texts_only:
            print(locale, "texts saved")
            continue
        sets = call("GET", f"/v1/appStoreVersionLocalizations/{text}/appScreenshotSets?include=appScreenshots&limit=50")["data"]
        desktop = next((item for item in sets if item["attributes"]["screenshotDisplayType"] == "APP_DESKTOP"), None)
        if desktop:
            # The draft starts with copies of the live screenshots. Replacing them leaves the live version alone.
            for old in call("GET", f"/v1/appScreenshotSets/{desktop['id']}/appScreenshots")["data"]:
                call("DELETE", f"/v1/appScreenshots/{old['id']}")
        else:
            desktop = call("POST", "/v1/appScreenshotSets", resource(
                "appScreenshotSets", {"screenshotDisplayType": "APP_DESKTOP"},
                appStoreVersionLocalization=("appStoreVersionLocalizations", text)))["data"]
        uploaded = [upload(desktop["id"], path) for path in images[locale]]
        for _ in range(30):
            states = [call("GET", f"/v1/appScreenshots/{item}")["data"]["attributes"]["assetDeliveryState"]["state"] for item in uploaded]
            if all(state in ("COMPLETE", "FAILED") for state in states):
                break
            time.sleep(4)
        print(locale, "saved; screenshots:", ", ".join(states))


main()
