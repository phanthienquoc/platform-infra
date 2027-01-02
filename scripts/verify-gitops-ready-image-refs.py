#!/usr/bin/env python3
"""Resolve only digest-pinned GitOps images for an authenticated promotion event."""

from __future__ import annotations

import argparse
import re
import sys
import tempfile
from pathlib import Path

DIGEST = re.compile(r"^sha256:[0-9a-f]{64}$")
SHA = re.compile(r"^[0-9a-f]{40}$")
PROD_RELEASE = re.compile(r"^prod-v[0-9]+\.[0-9]+\.[0-9]+-([0-9a-f]{40})$")
MICROFE_RELEASE = re.compile(r"^microfe-([0-9a-f]{7})$")
IMAGE_NAME = re.compile(r"^- name:\s*([^\s#]+)\s*$")
IMAGE_FIELD = re.compile(r"^  (newName|newTag|digest):\s*([^\s#]+)\s*$")
ROOT_MAPPING_KEY = re.compile(r"^[A-Za-z_][A-Za-z0-9_.-]*:")

APP_IMAGES = {
    "auth-service": (
        "platform/auth-service/kustomization.yaml",
        (
            "ghcr.io/phanthienquoc/auth-service/auth",
            "ghcr.io/phanthienquoc/auth-service/web",
        ),
    ),
    "tce-dashboard": (
        "apps/tce-dashboard/overlays/prod/kustomization.yaml",
        (
            "ghcr.io/phanthienquoc/tce-dashboard/web",
            "ghcr.io/phanthienquoc/tce-dashboard/service",
        ),
    ),
    "blue-xchange": (
        "apps/blue-xchange/overlays/prod/kustomization.yaml",
        ("ghcr.io/phanthienquoc/blue-xchange/worker",),
    ),
    "doc-truyen": (
        "apps/doc-truyen/overlays/prod/kustomization.yaml",
        ("ghcr.io/phanthienquoc/doc-truyen/app",),
    ),
    "microfe": (
        "platform/microfe/kustomization.yaml",
        (
            "ghcr.io/phanthienquoc/microfe-shell",
            "ghcr.io/phanthienquoc/microfe-ws",
        ),
    ),
}

# Auth API and Web are released separately, so a release tag only identifies one of them.
AUTH_COMPONENT_IMAGES = {
    "auth": "ghcr.io/phanthienquoc/auth-service/auth",
    "web": "ghcr.io/phanthienquoc/auth-service/web",
}


class ContractError(ValueError):
    pass


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ContractError(message)


def parse_image_entries(content: str) -> list[dict[str, object]]:
    lines = content.splitlines()
    image_sections = [index for index, line in enumerate(lines) if line == "images:"]
    require(
        len(image_sections) == 1,
        "GitOps manifest must contain exactly one root-level images section.",
    )

    entries: list[dict[str, object]] = []
    current: dict[str, object] | None = None
    for line in lines[image_sections[0] + 1 :]:
        stripped = line.strip()
        if not stripped or line.lstrip().startswith("#"):
            continue

        # A new unindented mapping key ends the root-level Kustomize images list.
        # Never collect '- name:' entries from unrelated sections such as configMapGenerator.
        if not line.startswith((" ", "\t", "-")):
            if ROOT_MAPPING_KEY.match(line):
                break
            raise ContractError("Unexpected root-level content in the Kustomize images section.")

        if line.startswith("-"):
            match = IMAGE_NAME.fullmatch(line)
            require(
                match is not None,
                "Only direct '- name: <repository>' entries are allowed under images.",
            )
            current = {"name": match.group(1), "fields": {}}
            entries.append(current)
            continue

        require(current is not None, "Kustomize image fields must follow a direct image entry.")
        field_match = IMAGE_FIELD.fullmatch(line)
        require(
            field_match is not None,
            "Only direct image entries and supported image fields are allowed under images.",
        )
        field, value = field_match.groups()
        fields = current["fields"]
        require(field not in fields, f"Duplicate {field} field in Kustomize image entry.")
        fields[field] = value

    return entries


def validate_image_set(content: str, expected_images: tuple[str, ...]) -> None:
    entries = parse_image_entries(content)
    actual_images = [entry["name"] for entry in entries]
    require(
        len(actual_images) == len(expected_images)
        and len(actual_images) == len(set(actual_images))
        and set(actual_images) == set(expected_images),
        "GitOps image set does not exactly match the allowlist (unexpected, missing or duplicate image names).",
    )
    for entry in entries:
        image = entry["name"]
        fields = entry["fields"]
        if "newName" in fields:
            require(
                fields["newName"] == image,
                f"newName for {image} must resolve to the allowlisted repository {image}.",
            )
        pins = [field for field in ("newTag", "digest") if field in fields]
        require(len(pins) == 1, f"Expected exactly one tag/digest field for {image}, found {len(pins)}.")
        if "digest" in fields:
            require(DIGEST.fullmatch(fields["digest"]) is not None, f"{image} has an invalid sha256 digest.")


def extract_digest(content: str, image: str) -> str:
    entries = parse_image_entries(content)
    matches = [entry for entry in entries if entry["name"] == image]
    require(len(matches) == 1, f"Expected exactly one GitOps image entry for {image}, found {len(matches)}.")
    fields = matches[0]["fields"]
    if "newName" in fields:
        require(
            fields["newName"] == image,
            f"newName for {image} must resolve to the allowlisted repository {image}.",
        )
    require(
        "digest" in fields and "newTag" not in fields,
        f"{image} is not digest-pinned in the current GitOps manifest.",
    )
    digest = fields["digest"]
    require(DIGEST.fullmatch(digest) is not None, f"{image} has an invalid sha256 digest.")
    return digest


def resolve(
    app: str,
    release: str,
    source_commit: str,
    root: Path = Path("."),
    component: str | None = None,
) -> list[tuple[str, str, str]]:
    require(app in APP_IMAGES, f"Retired or unsupported GitOps-ready application: {app!r}.")
    require(SHA.fullmatch(source_commit) is not None, "source_commit must be a full lowercase 40-character SHA.")
    if app == "auth-service" and component == "web":
        # Auth Web publishes one tag, the full source SHA, without a prod-v prefix.
        require(release == source_commit, "auth-service/web release tag must be the exact source_commit.")
        immutable_tag = release
    elif app in ("auth-service", "tce-dashboard", "blue-xchange", "doc-truyen"):
        match = PROD_RELEASE.fullmatch(release)
        require(match is not None and match.group(1) == source_commit,
                f"{app} release tag must end with the exact source_commit.")
        immutable_tag = release
    else:
        match = MICROFE_RELEASE.fullmatch(release)
        require(match is not None and match.group(1) == source_commit[:7],
                "MicroFE release label must match the source commit's first seven characters.")
        immutable_tag = source_commit

    manifest_path, images = APP_IMAGES[app]
    path = root / manifest_path
    require(path.is_file(), f"GitOps image manifest does not exist: {manifest_path}.")
    content = path.read_text(encoding="utf-8")
    validate_image_set(content, images)
    released = images
    if app == "auth-service":
        require(component in AUTH_COMPONENT_IMAGES, f"Unsupported auth-service component: {component!r}.")
        # The other component must still be digest-pinned, but belongs to another release.
        for image in images:
            extract_digest(content, image)
        released = (AUTH_COMPONENT_IMAGES[component],)
    return [(image, immutable_tag, extract_digest(content, image)) for image in released]


def self_test() -> None:
    source = "a" * 40
    digest_a = "sha256:" + "a" * 64
    digest_b = "sha256:" + "b" * 64
    auth_image = APP_IMAGES["auth-service"][1][0]
    tce_web, tce_service = APP_IMAGES["tce-dashboard"][1]
    microfe_shell, microfe_ws = APP_IMAGES["microfe"][1]

    auth_fixture = f"images:\n- name: {auth_image}\n  newName: {auth_image}\n  digest: {digest_a}\n"
    tce_fixture = (
        f"images:\n- name: {tce_web}\n  digest: {digest_a}\n"
        f"- name: {tce_service}\n  digest: {digest_b}\n"
    )
    microfe_fixture = (
        f"images:\n- name: {microfe_shell}\n  digest: {digest_a}\n"
        f"- name: {microfe_ws}\n  digest: {digest_b}\n"
    )

    require(extract_digest(auth_fixture, auth_image) == digest_a, "Auth digest fixture failed.")
    require(extract_digest(tce_fixture, tce_web) == digest_a, "TCE web digest fixture failed.")
    require(extract_digest(tce_fixture, tce_service) == digest_b, "TCE service digest fixture failed.")
    require(extract_digest(microfe_fixture, microfe_shell) == digest_a, "MicroFE Shell digest fixture failed.")
    require(extract_digest(microfe_fixture, microfe_ws) == digest_b, "MicroFE WS digest fixture failed.")

    bad_cases = [
        (auth_fixture.replace(f"  digest: {digest_a}", "  newTag: latest"), auth_image),
        (auth_fixture.replace(f"  digest: {digest_a}", f"  digest: {digest_a}\n  digest: {digest_b}"), auth_image),
        (auth_fixture.replace(auth_image, "ghcr.io/phanthienquoc/other/image"), auth_image),
        (auth_fixture.replace(digest_a, "sha256:bad"), auth_image),
        (auth_fixture.replace(f"  newName: {auth_image}", "  newName: ghcr.io/phanthienquoc/untrusted/auth"), auth_image),
        (
            auth_fixture.replace(
                f"  newName: {auth_image}",
                f"  newName: {auth_image}\n  newName: ghcr.io/phanthienquoc/untrusted/auth",
            ),
            auth_image,
        ),
    ]
    for fixture_text, image in bad_cases:
        try:
            extract_digest(fixture_text, image)
        except ContractError:
            continue
        raise SystemExit("GitOps image-ref self-test accepted an invalid digest or image identity.")

    validate_image_set(auth_fixture, (auth_image,))
    validate_image_set(tce_fixture, (tce_web, tce_service))
    validate_image_set(microfe_fixture, (microfe_shell, microfe_ws))
    # A Kustomize resource generator also uses '- name:' entries. Those must
    # not be mistaken for image transformer entries outside the root images block.
    scoped_fixture = auth_fixture + (
        "configMapGenerator:\n"
        "- name: unrelated-config\n"
        "  literals:\n"
        "  - key=value\n"
    )
    validate_image_set(scoped_fixture, (auth_image,))

    image_set_cases = [
        (
            tce_fixture + f"- name: ghcr.io/phanthienquoc/unexpected/sidecar\n  digest: {digest_a}\n",
            (tce_web, tce_service),
        ),
        (tce_fixture.replace(f"- name: {tce_service}", f"- name: {tce_web}"), (tce_web, tce_service)),
        (
            tce_fixture.replace(f"- name: {tce_service}\n  digest: {digest_b}\n", ""),
            (tce_web, tce_service),
        ),
        (tce_fixture.replace("images:\n", ""), (tce_web, tce_service)),
        (
            f"metadata:\n  images:\n  - name: {auth_image}\n    digest: {digest_a}\n",
            (auth_image,),
        ),
        (
            f"images:\nconfigMapGenerator:\n- name: {auth_image}\n  digest: {digest_a}\n",
            (auth_image,),
        ),
        (
            f"images:\n- name: {auth_image}\n  digest: {digest_a}\n  unrelatedField: attacker\n",
            (auth_image,),
        ),
        (
            f"images:\n  - name: {auth_image}\n    digest: {digest_a}\n",
            (auth_image,),
        ),
    ]
    for fixture_text, expected_images in image_set_cases:
        try:
            validate_image_set(fixture_text, expected_images)
        except ContractError:
            continue
        raise SystemExit("GitOps image-ref self-test accepted an out-of-section or malformed image entry.")
    try:
        resolve("auth-service", f"prod-v1.2.3-{'b' * 40}", source)
    except ContractError:
        pass
    else:
        raise SystemExit("GitOps image-ref self-test accepted a release/source SHA mismatch.")
    try:
        resolve("stockdividend", f"prod-v1.2.3-{source}", source)
    except ContractError:
        pass
    else:
        raise SystemExit("GitOps image-ref self-test accepted a retired app.")

    auth_web = AUTH_COMPONENT_IMAGES["web"]
    auth_pair = auth_fixture + f"- name: {auth_web}\n  newName: {auth_web}\n  digest: {digest_b}\n"
    release = f"prod-v1.2.3-{source}"
    with tempfile.TemporaryDirectory() as directory:
        manifest = Path(directory) / APP_IMAGES["auth-service"][0]
        manifest.parent.mkdir(parents=True)

        def resolve_auth(content: str, component: str | None, tag: str = release) -> list[tuple[str, str, str]]:
            manifest.write_text(content, encoding="utf-8")
            return resolve("auth-service", tag, source, Path(directory), component)

        require(resolve_auth(auth_pair, "auth") == [(auth_image, release, digest_a)], "Auth API release failed.")
        require(resolve_auth(auth_pair, "web", source) == [(auth_web, source, digest_b)], "Auth Web release failed.")
        for content, component, tag in (
            (auth_pair, None, release),
            (auth_pair, "release", release),
            (auth_fixture, "auth", release),
            (auth_pair.replace(f"digest: {digest_b}", "newTag: latest"), "auth", release),
            (auth_pair, "auth", source),
            (auth_pair, "web", release),
            (auth_pair, "web", "b" * 40),
        ):
            try:
                resolve_auth(content, component, tag)
            except ContractError:
                continue
            raise SystemExit("GitOps image-ref self-test accepted an invalid Auth component or image set.")

    print("GitOps ready image-ref self-tests passed (7 positive extraction, 1 section-scope isolation, 23 negative contract cases).")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--app")
    parser.add_argument("--component")
    parser.add_argument("--release")
    parser.add_argument("--source-commit")
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if not all((args.app, args.release, args.source_commit)):
        parser.error("--app, --release and --source-commit are required unless --self-test is used.")
    try:
        for image, tag, digest in resolve(
            args.app, args.release, args.source_commit, args.root, args.component
        ):
            print(f"{image}\t{tag}\t{digest}")
    except (OSError, ContractError) as exc:
        print(f"::error::GitOps-ready image reference validation failed: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
