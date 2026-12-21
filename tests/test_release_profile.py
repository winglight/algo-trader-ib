from pathlib import Path
import importlib.util
import hashlib
import json
import os
import shutil
import subprocess
import zipfile

import pytest

ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("release_profile", ROOT / "scripts/release_profile.py")
PROFILE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PROFILE)


def checkout(tmp_path):
    root = tmp_path / "runtime"
    shutil.copytree(ROOT, root, ignore=shutil.ignore_patterns(".git", "*.env", "__pycache__", ".pytest_cache", "data", "logs"))
    return root


def test_default_selection_pins_all_default_ati_images_and_adapter_source():
    profile, values = PROFILE.resolve(ROOT, {})
    assert values["ATI_INSTALL_CHANNEL"] == "release"
    assert len(PROFILE.IMAGE_KEYS) == 11
    for service, key in PROFILE.IMAGE_KEYS.items():
        assert values[key] == profile["images"][service]["reference"]
        assert "@sha256:" in values[key]
    assert values["ATI_ADAPTERS_REF"] == profile["adapters"]["commit"]
    assert values["ATI_ADAPTERS_ARCHIVE_SHA256"] == profile["adapters"]["archiveSha256"]
    assert "refs/heads" not in values["ATI_ADAPTERS_ARCHIVE_URL"]
    assert profile["runtimeSourceCommit"] == "f29edfff932a2a90e1c03bbce89694f2ff81d103"
    assert "redis:7-alpine" in profile["outsideScope"]


def test_override_precedence_and_explicit_channel_boundary():
    _, values = PROFILE.resolve(ROOT, {"ATI_UPDATE_IMAGE_TAG": "fixture", "FRONTEND_IMAGE": PROFILE.REGISTRY + "frontend:direct", "ATI_FRONTEND_IMAGE_OVERRIDE": PROFILE.REGISTRY + "frontend:highest"})
    assert values["ATI_INSTALL_CHANNEL"] == "custom"
    assert values["BACKEND_IMAGE"] == PROFILE.REGISTRY + "backend:fixture"
    assert values["ATI_LOCAL_TOOLS_IMAGE"] == PROFILE.REGISTRY + "ati-local-tools:fixture"
    assert values["FRONTEND_IMAGE"].endswith(":highest")
    with pytest.raises(ValueError, match="release channel forbids overrides"):
        PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "release", "ATI_UPDATE_IMAGE_TAG": "fixture"})
    _, values = PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "development"})
    assert values["BACKEND_IMAGE"].endswith(":latest")
    assert values["ATI_ADAPTERS_REF"] == "main"
    assert values["ATI_ADAPTERS_ARCHIVE_SHA256"] == ""
    _, values = PROFILE.resolve(ROOT, {"ATI_ADAPTERS_REF": "reviewed-branch"})
    assert values["ATI_INSTALL_CHANNEL"] == "custom"
    assert values["ATI_ADAPTERS_ARCHIVE_URL"].endswith("refs/heads/reviewed-branch.tar.gz")
    assert values["ATI_ADAPTERS_ARCHIVE_SHA256"] == ""


@pytest.mark.parametrize("reference", ["registry.example:5000/team/frontend:reviewed", "localhost:5000/frontend:local", "ati-local-frontend:dev"])
def test_custom_registry_and_local_image_references(reference):
    _, values = PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "custom", "ATI_FRONTEND_IMAGE_OVERRIDE": reference})
    assert values["FRONTEND_IMAGE"] == reference
    assert values["BACKEND_IMAGE"].startswith(PROFILE.REGISTRY + "backend@sha256:")
    _, values = PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "development", "BACKEND_IMAGE": reference})
    assert values["BACKEND_IMAGE"] == reference


def test_real_local_image_preflight_checks_every_selected_reference(tmp_path):
    source = (ROOT / "setup_and_run.sh").read_text()
    required = "require_local_application_images() {" + source.split("require_local_application_images() {", 1)[1].split("\nbackup_database_for_update()", 1)[0]
    validate = "validate_public_image_reference() {" + source.split("validate_public_image_reference() {", 1)[1].split("\nwait_for_http()", 1)[0]
    services = "TRADER_IMAGE_SERVICES=(" + source.split("TRADER_IMAGE_SERVICES=(", 1)[1].split(")\n", 1)[0] + ")\n"
    _, values = PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "custom", "ATI_UPDATE_IMAGE_TAG": "local", "BACKEND_IMAGE": "registry.example:5000/backend:local", "FRONTEND_IMAGE": "ati-frontend:local"})
    log = tmp_path / "image-inspections"
    command = 'set -euo pipefail\n' + services + validate + required + '\ndocker() { printf "%s\\n" "$*" >> "$CALLS"; }\nvalidate_public_image_reference "$BACKEND_IMAGE" backend\nvalidate_public_image_reference "$FRONTEND_IMAGE" frontend\nrequire_local_application_images "$FRONTEND_IMAGE"\n'
    result = subprocess.run(["bash", "-c", command], env={**os.environ, **values, "CALLS": str(log)}, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    calls = log.read_text().splitlines()
    assert len(calls) == 10
    for service, key in PROFILE.IMAGE_KEYS.items():
        if service != "ati-local-tools":
            assert "image inspect " + values[key] in calls


@pytest.mark.parametrize("reference", ["", "https://registry.example/image:dev", "image:dev\nINJECT=1", "image with spaces:dev"])
def test_custom_image_rejects_invalid_references(reference):
    with pytest.raises(ValueError, match="invalid"):
        PROFILE.resolve(ROOT, {"ATI_INSTALL_CHANNEL": "custom", "BACKEND_IMAGE": reference})


@pytest.mark.parametrize("shape, message", [("root", "root must be an object"), ("images", "images must be an object"), ("entry", "image entry must be an object"), ("adapters", "adapters must be an object")])
def test_invalid_nested_profile_shape_is_a_clear_rejection(tmp_path, shape, message):
    data = json.loads((ROOT / PROFILE.DEFAULT_PROFILE).read_text())
    if shape == "root": data = []
    elif shape == "images": data["images"] = []
    elif shape == "entry": data["images"]["backend"] = "unexpected"
    else: data["adapters"] = []
    path = tmp_path / "profile.json"
    path.write_text(json.dumps(data))
    result = subprocess.run(["python3", str(ROOT / "scripts/release_profile.py"), "check"], env={**os.environ, "ATI_INSTALL_CHANNEL": "custom", "ATI_DEPLOYMENT_PROFILE": str(path)}, capture_output=True, text=True)
    assert result.returncode == 2 and message in result.stderr
    assert "Traceback" not in result.stderr


def test_invalid_profile_stops_setup_before_configuration_or_docker(tmp_path):
    root = checkout(tmp_path)
    profile = root / PROFILE.DEFAULT_PROFILE
    profile.write_text(profile.read_text().replace("sha256:", "sha256:0", 1))
    state = tmp_path / "identity"
    commands = tmp_path / "bin"
    commands.mkdir()
    log = tmp_path / "docker-actions"
    docker = commands / "docker"
    docker.write_text('#!/bin/bash\nprintf "%s\\n" "$*" >> "$CALLS"\n')
    docker.chmod(0o755)
    result = subprocess.run(["bash", str(root / "setup_and_run.sh"), "--non-interactive", "--components", "research"], env={**os.environ, "ATI_ENVIRONMENT_DIR": str(state), "CALLS": str(log), "PATH": str(commands) + os.pathsep + os.environ["PATH"]}, capture_output=True, text=True, timeout=15)
    assert result.returncode != 0 and "DEPLOYMENT_PROFILE_INVALID" in result.stderr
    assert not log.exists() and not state.exists()
    assert not (root / ".local-tools.env").exists() and not (root / ".env").exists()


@pytest.mark.parametrize("bad_archive_checksum", [False, True])
def test_bootstrap_rejects_bad_profile_or_archive_before_runtime_access(tmp_path, bad_archive_checksum):
    installed = tmp_path / "installed"
    installed.mkdir()
    original = "KEEP_CURRENT_CONFIGURATION=1\n"
    (installed / ".env").write_text(original)
    (installed / "docker-compose.yml").write_text("services: {}\n")
    (installed / "current-runtime").write_text("preserve")
    archive = tmp_path / "candidate.zip"
    with zipfile.ZipFile(archive, "w") as bundle:
        for name in ["scripts/release_profile.py", "scripts/installer_python.sh", PROFILE.DEFAULT_PROFILE]:
            value = (ROOT / name).read_text()
            if name == PROFILE.DEFAULT_PROFILE:
                value += " "  # valid JSON, incorrect pinned hash
            bundle.writestr("algo-trader-ib-candidate/" + name, value)
    commands = tmp_path / "bin"
    commands.mkdir()
    log = tmp_path / "actions"
    docker = commands / "docker"
    docker.write_text('#!/bin/bash\nprintf "%s\\n" "$*" >> "$CALLS"\n')
    docker.chmod(0o755)
    curl = commands / "curl"
    curl.write_text('#!/bin/bash\nwhile [ "$#" -gt 0 ]; do if [ "$1" = -o ]; then cp "$ARCHIVE_FIXTURE" "$2"; exit; fi; shift; done\nexit 1\n')
    curl.chmod(0o755)
    env = {**os.environ, "PATH": str(commands) + os.pathsep + os.environ["PATH"], "ATI_INSTALL_DIR": str(installed), "ATI_PUBLIC_ARCHIVE_URL": "https://fixture.invalid/installer.zip", "ATI_ALLOW_UPDATE": "1", "ARCHIVE_FIXTURE": str(archive), "CALLS": str(log)}
    if bad_archive_checksum:
        env["ATI_PUBLIC_ARCHIVE_SHA256"] = "0" * 64
    result = subprocess.run(["bash", str(ROOT / "scripts/install.sh"), "--update", "--non-interactive"], env=env, capture_output=True, text=True, timeout=15)
    assert result.returncode != 0
    assert ("INSTALLER_ARCHIVE_INVALID" if bad_archive_checksum else "DEPLOYMENT_PROFILE_INVALID") in result.stderr
    assert not log.exists()
    assert (installed / ".env").read_text() == original
    assert (installed / "current-runtime").read_text() == "preserve"


def test_local_bootstrap_reuses_saved_pin_remote_bootstrap_selects_new_default(tmp_path):
    source = (ROOT / "scripts/install.sh").read_text()
    function = source.split("select_installer_source() {", 1)[1].split("\nverify_installer_archive()", 1)[0]
    body = 'PINNED_INSTALLER_COMMIT=' + "2" * 40 + '\nPINNED_INSTALLER_ARCHIVE_SHA256=' + "2" * 64 + '\nselect_installer_source() {' + function + '\nselect_installer_source\nprintf "%s\\n" "$SELECTED_INSTALLER_COMMIT" "$EXPECTED_ARCHIVE_SHA256"\n'
    scripts = tmp_path / "scripts"
    scripts.mkdir()
    script = scripts / "local-bootstrap.sh"
    script.write_text(body)
    (tmp_path / "install-source.json").write_text(json.dumps({"installerCommit": "1" * 40, "installerArchiveSha256": "1" * 64}))
    result = subprocess.run(["bash", str(script)], text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    assert result.stdout.splitlines()[-2:] == ["1" * 40, "1" * 64]
    result = subprocess.run(["bash", "-c", body], text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    assert result.stdout.splitlines()[-2:] == ["2" * 40, "2" * 64]
    result = subprocess.run(["bash", str(script)], env={**os.environ, "ATI_INSTALLER_REF": "3" * 40, "ATI_PUBLIC_ARCHIVE_SHA256": "3" * 64}, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    assert result.stdout.splitlines()[-2:] == ["3" * 40, "3" * 64]


def test_direct_local_tools_install_uses_release_digest(tmp_path):
    root = checkout(tmp_path)
    commands = tmp_path / "bin"
    commands.mkdir()
    log = tmp_path / "actions"
    docker = commands / "docker"
    docker.write_text('#!/bin/bash\nprintf "%s\\n" "$*" >> "$CALLS"\n')
    docker.chmod(0o755)
    result = subprocess.run(["bash", str(root / "scripts/install_local_tools.sh"), "install"], env={**os.environ, "PATH": str(commands) + os.pathsep + os.environ["PATH"], "CALLS": str(log)}, text=True, capture_output=True)
    assert result.returncode == 0, result.stderr
    _, values = PROFILE.resolve(ROOT, {})
    assert log.read_text().splitlines() == ["pull " + values["ATI_LOCAL_TOOLS_IMAGE"]]
    assert values["ATI_LOCAL_TOOLS_IMAGE"] in (root / ".local-tools.env").read_text()


@pytest.mark.parametrize("inside_old_installation", [False, True])
def test_custom_profile_survives_cwd_change_and_old_tree_replacement(tmp_path, inside_old_installation):
    installed = tmp_path / "installed"
    installed.mkdir()
    (installed / ".components.env").write_text("ATI_INSTALLED_COMPONENTS=research\n")
    data = json.loads((ROOT / PROFILE.DEFAULT_PROFILE).read_text())
    data["profileId"] = "custom-profile-fixture"
    data["images"]["ati-local-tools"]["reference"] = PROFILE.REGISTRY + "ati-local-tools@sha256:" + "a" * 64
    original = json.dumps(data).encode()
    requested = (installed if inside_old_installation else tmp_path) / "chosen-profile.json"
    requested.write_bytes(original)
    archive = tmp_path / "candidate.zip"
    setup = '''#!/bin/bash
set -eu
python3 scripts/release_profile.py check
test -f "$ATI_DEPLOYMENT_PROFILE"
printf '%s' "$ATI_DEPLOYMENT_PROFILE" > setup-profile-path
'''
    with zipfile.ZipFile(archive, "w") as bundle:
        for name in ["scripts/install.sh", "scripts/release_profile.py", "scripts/release_profile.sh", "scripts/installer_python.sh", "scripts/install_local_tools.sh", PROFILE.DEFAULT_PROFILE]:
            bundle.writestr("algo-trader-ib-candidate/" + name, (ROOT / name).read_bytes())
        bundle.writestr("algo-trader-ib-candidate/setup_and_run.sh", setup)
    commands = tmp_path / "bin"
    commands.mkdir()
    curl = commands / "curl"
    curl.write_text('#!/bin/bash\nwhile [ "$#" -gt 0 ]; do if [ "$1" = -o ]; then cp "$ARCHIVE_FIXTURE" "$2"; exit; fi; shift; done\nexit 1\n')
    curl.chmod(0o755)
    docker = commands / "docker"
    docker.write_text('#!/bin/bash\nprintf "%s\\n" "$*" >> "$CALLS"\n')
    docker.chmod(0o755)
    log = tmp_path / "calls"
    env = {**os.environ, "PATH": str(commands) + os.pathsep + os.environ["PATH"], "ATI_INSTALL_DIR": str(installed), "ATI_PUBLIC_ARCHIVE_URL": "https://fixture.invalid/installer.zip", "ATI_ALLOW_UPDATE": "1", "ARCHIVE_FIXTURE": str(archive), "CALLS": str(log), "ATI_DEPLOYMENT_PROFILE": str(requested) if inside_old_installation else requested.name}
    env.update(ATI_INSTALLER_REF="1" * 40, ATI_PUBLIC_ARCHIVE_SHA256=hashlib.sha256(archive.read_bytes()).hexdigest())
    result = subprocess.run(["bash", str(ROOT / "scripts/install.sh"), "--update", "--non-interactive"], env=env, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    preserved = installed / PROFILE.CUSTOM_PROFILE
    assert preserved.read_bytes() == original
    assert Path((installed / "setup-profile-path").read_text()) == preserved
    record = json.loads((installed / "install-source.json").read_text())
    assert record["deploymentProfilePath"] == PROFILE.CUSTOM_PROFILE
    _, selected = PROFILE.resolve(installed, {})
    assert selected["ATI_INSTALL_CHANNEL"] == "custom"
    assert selected["ATI_LOCAL_TOOLS_IMAGE"] == data["images"]["ati-local-tools"]["reference"]
    # The installed payload's local update has no explicit profile/source env.
    # It must carry the saved profile into its next candidate before replacement.
    local_update = {key: value for key, value in env.items() if not key.startswith("ATI_")}
    local_update.update(ATI_INSTALL_DIR=str(installed), ATI_ALLOW_UPDATE="1")
    result = subprocess.run(["bash", str(installed / "scripts/install.sh"), "--update", "--non-interactive"], env=local_update, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    assert preserved.read_bytes() == original
    assert json.loads((installed / "install-source.json").read_text())["deploymentProfilePath"] == PROFILE.CUSTOM_PROFILE
    _, selected = PROFILE.resolve(installed, {})
    assert selected["ATI_LOCAL_TOOLS_IMAGE"] == data["images"]["ati-local-tools"]["reference"]
    # A new standalone process has no explicit profile env and a different cwd.
    standalone = {key: value for key, value in env.items() if not key.startswith("ATI_")}
    result = subprocess.run(["bash", str(installed / "scripts/install_local_tools.sh"), "install"], env=standalone, cwd=tmp_path, capture_output=True, text=True, timeout=15)
    assert result.returncode == 0, result.stdout + result.stderr
    assert log.read_text().splitlines()[-1] == "pull " + selected["ATI_LOCAL_TOOLS_IMAGE"]
