#!/usr/bin/env python3
"""Validate installer-owned deployment profiles before runtime mutation."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys

DEFAULT_PROFILE = "releases/0.1.88-deployment.json"
CUSTOM_PROFILE = "releases/selected-custom-profile.json"
DEFAULT_PROFILE_SHA256 = "b9411cfe39b6b0fa12d491da09e0b3a69723e2c996325ca75a7d6e13f54fd1a7"
REGISTRY = "ghcr.io/winglight/algo-trader/"
ADAPTER_REPOSITORY = "winglight/algo-trader-broker-adapters"
IMAGE_KEYS = {
    "backend": "BACKEND_IMAGE",
    "broker-runner-service": "BROKER_RUNNER_IMAGE",
    "frontend": "FRONTEND_IMAGE",
    "account-service": "ACCOUNT_SERVICE_IMAGE",
    "orders-service": "ORDERS_SERVICE_IMAGE",
    "market-data-service": "MARKET_DATA_SERVICE_IMAGE",
    "risk-service": "RISK_SERVICE_IMAGE",
    "strategy-spec-service": "STRATEGY_SPEC_SERVICE_IMAGE",
    "audit-service": "AUDIT_SERVICE_IMAGE",
    "screeners-service": "SCREENERS_SERVICE_IMAGE",
    "ati-local-tools": "ATI_LOCAL_TOOLS_IMAGE",
}


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"duplicate profile key: {key}")
        result[key] = value
    return result


def read_profile(root: Path, env: dict[str, str]):
    root = root.resolve()
    saved = {}
    record = root / "install-source.json"
    if not env.get("ATI_DEPLOYMENT_PROFILE") and record.is_file():
        saved = json.loads(record.read_bytes(), object_pairs_hook=unique_object)
        require(isinstance(saved, dict), "installed source record must be an object")
        require(saved.get("deploymentProfilePath", DEFAULT_PROFILE) in {DEFAULT_PROFILE, CUSTOM_PROFILE}, "invalid saved deployment profile path")
    path = Path(env.get("ATI_DEPLOYMENT_PROFILE", root / saved.get("deploymentProfilePath", DEFAULT_PROFILE))).resolve()
    payload = path.read_bytes()
    actual = hashlib.sha256(payload).hexdigest()
    expected = env.get("ATI_DEPLOYMENT_PROFILE_SHA256")
    if not env.get("ATI_DEPLOYMENT_PROFILE"):
        expected = expected or saved.get("deploymentProfileSha256") or DEFAULT_PROFILE_SHA256
    if expected:
        require(bool(re.fullmatch(r"[0-9a-f]{64}", expected)), "invalid profile SHA256")
        require(actual == expected, "deployment profile SHA256 mismatch")
    data = json.loads(payload, object_pairs_hook=unique_object)
    require(isinstance(data, dict), "deployment profile root must be an object")
    require(data.get("schemaVersion") == 1, "unsupported deployment profile schema")
    require(data.get("kind") == "installer-deployment-profile", "invalid profile kind")
    require(bool(re.fullmatch(r"[A-Za-z0-9._-]+", data.get("profileId", ""))), "invalid profile ID")
    require(bool(re.fullmatch(r"[0-9a-f]{40}", data.get("runtimeSourceCommit", ""))), "invalid runtime source commit")
    require(bool(re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", data.get("runtimeRelease", ""))), "invalid runtime release")
    require(isinstance(data.get("images"), dict), "profile images must be an object")
    require(set(data["images"]) == set(IMAGE_KEYS), "profile must include all ten Trader images and local tools")
    for service, image in data["images"].items():
        require(isinstance(image, dict), f"image entry must be an object: {service}")
        require(bool(re.fullmatch(re.escape(REGISTRY + service) + r"@sha256:[0-9a-f]{64}", image.get("reference", ""))), f"invalid pinned image: {service}")
        require(isinstance(image.get("platforms"), list) and all(isinstance(p, str) for p in image["platforms"]), f"invalid platform list: {service}")
        require(set(image["platforms"]) == {"linux/amd64", "linux/arm64"}, f"missing supported platform: {service}")
    adapters = data.get("adapters", {})
    require(isinstance(adapters, dict), "profile adapters must be an object")
    require(adapters.get("repository") == ADAPTER_REPOSITORY, "unexpected adapter repository")
    require(bool(re.fullmatch(r"[0-9a-f]{40}", adapters.get("commit", ""))), "invalid adapter commit")
    expected_url = f"https://github.com/{ADAPTER_REPOSITORY}/archive/{adapters['commit']}.tar.gz"
    require(adapters.get("archiveUrl") == expected_url, "adapter archive must match its immutable commit")
    require(bool(re.fullmatch(r"[0-9a-f]{64}", adapters.get("archiveSha256", ""))), "invalid adapter archive SHA256")
    require(isinstance(data.get("outsideScope"), list) and data["outsideScope"] and all(isinstance(s, str) for s in data["outsideScope"]), "profile must disclose its scope limits")
    return data, actual, path, saved.get("channel", "release")


def valid_custom_image(reference: str) -> bool:
    # Common Docker/OCI references, including private registries and local tags.
    # No schemes, shell whitespace, credentials or unbounded tag/digest strings.
    component = r"[a-z0-9]+(?:(?:[._]|__|-+)[a-z0-9]+)*"
    registry = r"(?:[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?(?::[0-9]{1,5})?/)?"
    suffix = r"(?::[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}|@sha256:[0-9a-f]{64})?"
    return bool(re.fullmatch(registry + component + r"(?:/" + component + r")*" + suffix, reference))


def resolve(root: Path, env: dict[str, str]):
    profile, profile_sha, profile_path, saved_channel = read_profile(root, env)
    channel = env.get("ATI_INSTALL_CHANNEL", saved_channel)
    require(channel in {"release", "development", "custom"}, "ATI_INSTALL_CHANNEL must be release, development or custom")
    values = {key: profile["images"][service]["reference"] for service, key in IMAGE_KEYS.items()}
    adapters = profile["adapters"]
    values.update(ATI_ADAPTERS_REPOSITORY=adapters["repository"], ATI_ADAPTERS_REF=adapters["commit"],
                  ATI_ADAPTERS_ARCHIVE_URL=adapters["archiveUrl"], ATI_ADAPTERS_ARCHIVE_SHA256=adapters["archiveSha256"])
    override_keys = list(values) + ["ATI_UPDATE_IMAGE_TAG", "ATI_FRONTEND_IMAGE_OVERRIDE", "ATI_DEPLOYMENT_PROFILE"]
    changed = [key for key in override_keys if env.get(key) and env[key] != values.get(key)]
    if env.get("ATI_DEPLOYMENT_PROFILE_SHA256", DEFAULT_PROFILE_SHA256) != DEFAULT_PROFILE_SHA256:
        changed.append("ATI_DEPLOYMENT_PROFILE_SHA256")
    if channel == "release" and changed:
        require("ATI_INSTALL_CHANNEL" not in env, "release channel forbids overrides; explicitly choose ATI_INSTALL_CHANNEL=custom")
        channel = "custom"  # An existing explicit override is an explicit custom selection.
    tag = env.get("ATI_UPDATE_IMAGE_TAG", "latest" if channel == "development" else profile["runtimeRelease"])
    require(bool(re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}", tag)), "invalid image tag")
    if channel == "development" or (channel == "custom" and env.get("ATI_UPDATE_IMAGE_TAG")):
        values.update({key: REGISTRY + service + ":" + tag for service, key in IMAGE_KEYS.items()})
    if channel == "development":
        values.update(ATI_ADAPTERS_REF="main", ATI_ADAPTERS_ARCHIVE_URL=f"https://github.com/{ADAPTER_REPOSITORY}/archive/refs/heads/main.tar.gz", ATI_ADAPTERS_ARCHIVE_SHA256="")
    if channel in {"custom", "development"}:
        # Explicit image reference > explicit tag > selected profile/default.
        for key in list(values):
            if key in env:
                values[key] = env[key]
        if env.get("ATI_FRONTEND_IMAGE_OVERRIDE"):
            values["FRONTEND_IMAGE"] = env["ATI_FRONTEND_IMAGE_OVERRIDE"]
        # An explicit source selection must never retain another archive's checksum.
        if any(env.get(k) for k in ("ATI_ADAPTERS_REF", "ATI_ADAPTERS_REPOSITORY")) and not env.get("ATI_ADAPTERS_ARCHIVE_URL"):
            repo, ref = values["ATI_ADAPTERS_REPOSITORY"], values["ATI_ADAPTERS_REF"]
            suffix = ref if re.fullmatch(r"[0-9a-f]{40}", ref) else "refs/heads/" + ref
            values["ATI_ADAPTERS_ARCHIVE_URL"] = f"https://github.com/{repo}/archive/{suffix}.tar.gz"
        if any(env.get(k) for k in ("ATI_ADAPTERS_REF", "ATI_ADAPTERS_REPOSITORY", "ATI_ADAPTERS_ARCHIVE_URL")):
            values["ATI_ADAPTERS_ARCHIVE_SHA256"] = env.get("ATI_ADAPTERS_ARCHIVE_SHA256", "")
    for key, value in values.items():
        require(isinstance(value, str) and not any(c in value for c in "\n\r\0"), f"invalid value for {key}")
    for service, key in IMAGE_KEYS.items():
        if channel == "release":
            require(values[key] == profile["images"][service]["reference"], f"release image override: {key}")
        else:
            require(valid_custom_image(values[key]), f"invalid image override: {key}")
    require(values["ATI_ADAPTERS_ARCHIVE_URL"].startswith("https://"), "adapter archive must use HTTPS")
    checksum = values["ATI_ADAPTERS_ARCHIVE_SHA256"]
    require(not checksum or bool(re.fullmatch(r"[0-9a-f]{64}", checksum)), "invalid adapter archive checksum")
    values.update(ATI_INSTALL_CHANNEL=channel, ATI_RUNTIME_IMAGE_TAG=tag,
                  ATI_DEPLOYMENT_PROFILE_ID=profile["profileId"], ATI_DEPLOYMENT_PROFILE_RESOLVED_SHA256=profile_sha,
                  ATI_DEPLOYMENT_PROFILE_RESOLVED_PATH=str(profile_path))
    if env.get("ATI_DEPLOYMENT_PROFILE") or profile_path == (root.resolve() / CUSTOM_PROFILE):
        values["ATI_DEPLOYMENT_PROFILE"] = str(profile_path)
    return profile, values


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("action", choices=["env", "check", "record"])
    parser.add_argument("--installer-ref", default="")
    parser.add_argument("--archive-sha256", default="")
    args = parser.parse_args()
    try:
        profile, values = resolve(args.root, dict(os.environ))
        channel = values["ATI_INSTALL_CHANNEL"]
        print(f"Deployment selection: {channel}; profile {profile['profileId']}; runtime source {profile['runtimeSourceCommit']}.", file=sys.stderr)
        if channel != "release":
            print("CUSTOM/DEVELOPMENT: selected overrides are outside the fixed release combination.", file=sys.stderr)
        print("Outside this profile: " + "; ".join(profile["outsideScope"]), file=sys.stderr)
        if args.action == "env":
            for key, value in values.items():
                print(f"{key}={value}")
        elif args.action == "record":
            require(not args.installer_ref or bool(re.fullmatch(r"[0-9a-f]{40}", args.installer_ref)), "invalid installer commit")
            require(not args.archive_sha256 or bool(re.fullmatch(r"[0-9a-f]{64}", args.archive_sha256)), "invalid installer archive checksum")
            record = {"schemaVersion": 1, "channel": channel, "installerCommit": args.installer_ref,
                      "installerArchiveSha256": args.archive_sha256, "deploymentProfileId": profile["profileId"],
                      "deploymentProfileSha256": values["ATI_DEPLOYMENT_PROFILE_RESOLVED_SHA256"],
                      "deploymentProfilePath": str(Path(values["ATI_DEPLOYMENT_PROFILE_RESOLVED_PATH"]).relative_to(args.root.resolve())),
                      "runtimeSourceCommit": profile["runtimeSourceCommit"]}
            (args.root / "install-source.json").write_text(json.dumps(record, indent=2) + "\n")
    except (OSError, ValueError, TypeError, KeyError) as exc:
        print(f"DEPLOYMENT_PROFILE_INVALID: {exc}; no runtime configuration or service was changed by this check.", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
