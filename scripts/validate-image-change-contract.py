#!/usr/bin/env python3
"""Fail closed when a PR introduces mutable production image references.

This guard deliberately checks changed lines only. Existing legacy references remain
visible as deployment blockers in the readiness tracker until a verified promotion
can replace them; unrelated documentation changes do not make validation impossible.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

FULL_SHA = re.compile(r"^[0-9a-f]{40}$")
DIGEST = re.compile(r"^sha256:[0-9a-f]{64}$")
TCE_DIGEST = re.compile(
    r"^ghcr\.io/phanthienquoc/tce-dashboard/(?:web|service)@sha256:[0-9a-f]{64}$"
)
MICROFE_TAG = re.compile(
    r"^ghcr\.io/phanthienquoc/microfe-(?:shell|ws):[0-9a-f]{40}$"
)
MICROFE_DIGEST = re.compile(
    r"^ghcr\.io/phanthienquoc/microfe-(?:shell|ws)@sha256:[0-9a-f]{64}$"
)


AUTH_WEB_TAG = re.compile(r"^ghcr\.io/phanthienquoc/auth-service/web:[0-9a-f]{40}$")
AUTH_WEB_DIGEST = re.compile(r"^ghcr\.io/phanthienquoc/auth-service/web@sha256:[0-9a-f]{64}$")


def scalar(value: str) -> str:
    return value.strip().split("#", 1)[0].strip().strip('"').strip("'")


def validate_diff(diff: str) -> tuple[list[str], int]:
    errors: list[str] = []
    inspected = 0
    path = ""

    for raw in diff.splitlines():
        if raw.startswith("+++ b/"):
            path = raw[6:]
            continue
        if raw.startswith("+++"):
            path = ""
            continue
        if not raw.startswith("+") or raw.startswith("+++"):
            continue

        line = raw[1:].strip()
        if path.startswith("apps/tce-dashboard/"):
            if line.startswith("newTag:"):
                tag = scalar(line.split(":", 1)[1])
                inspected += 1
                errors.append(f"{path}: TCE production image changes must use registry digests, not tags; got {tag!r}")
            elif line.startswith("digest:"):
                digest = scalar(line.split(":", 1)[1])
                inspected += 1
                if not DIGEST.fullmatch(digest):
                    errors.append(f"{path}: TCE image digest must be sha256:<64 lowercase hex>, got {digest!r}")
            elif line.startswith("image:"):
                image = scalar(line.split(":", 1)[1])
                if image.startswith("ghcr.io/phanthienquoc/tce-dashboard/"):
                    inspected += 1
                    if not TCE_DIGEST.fullmatch(image):
                        errors.append(f"{path}: TCE image must use a sha256 digest, got {image!r}")

        if path.startswith("apps/blue-xchange/") and line.startswith(("newTag:", "digest:")):
            field, value = line.split(":", 1)
            inspected += 1
            if field != "digest" or not DIGEST.fullmatch(scalar(value)):
                errors.append(f"{path}: Blue image must be pinned by sha256 digest, got {line!r}")

        if path.startswith("apps/doc-truyen/") and line.startswith(("newTag:", "digest:")):
            field, value = line.split(":", 1)
            inspected += 1
            if field != "digest" or not DIGEST.fullmatch(scalar(value)):
                errors.append(f"{path}: Doc Truyen image must be pinned by sha256 digest, got {line!r}")

        if path.startswith("platform/microfe/"):
            if line.startswith("newTag:"):
                tag = scalar(line.split(":", 1)[1])
                inspected += 1
                if not FULL_SHA.fullmatch(tag):
                    errors.append(
                        f"{path}: MicroFE newTag must be a full 40-character lowercase "
                        f"source SHA; digest promotion should use a digest field, "
                        f"got {tag!r}"
                    )
            elif line.startswith("digest:"):
                digest = scalar(line.split(":", 1)[1])
                inspected += 1
                if not DIGEST.fullmatch(digest):
                    errors.append(
                        f"{path}: MicroFE image digest must be sha256:<64 lowercase hex>, "
                        f"got {digest!r}"
                    )
            elif line.startswith("image:"):
                image = scalar(line.split(":", 1)[1])
                if image.startswith("ghcr.io/phanthienquoc/microfe-shell") or image.startswith(
                    "ghcr.io/phanthienquoc/microfe-ws"
                ):
                    inspected += 1
                    if not (MICROFE_TAG.fullmatch(image) or MICROFE_DIGEST.fullmatch(image)):
                        errors.append(
                            f"{path}: MicroFE image must use a full source SHA or sha256 "
                            f"digest; placeholder/mutable references are forbidden, "
                            f"got {image!r}"
                        )
                elif image.startswith("ghcr.io/phanthienquoc/auth-service/web"):
                    inspected += 1
                    if not (AUTH_WEB_TAG.fullmatch(image) or AUTH_WEB_DIGEST.fullmatch(image)):
                        errors.append(
                            f"{path}: Auth Web image must use a full source SHA or sha256 digest; "
                            f"placeholder/mutable references are forbidden, got {image!r}"
                        )

    return errors, inspected


def self_test() -> None:
    sha = "a" * 40
    digest = "sha256:" + "b" * 64
    fixtures = [
        (
            "valid TCE paired digest promotion",
            f"+++ b/apps/tce-dashboard/overlays/prod/kustomization.yaml\n+  digest: {digest}\n",
            True,
        ),
        (
            "invalid TCE full-SHA tag promotion",
            f"+++ b/apps/tce-dashboard/overlays/prod/kustomization.yaml\n+  newTag: prod-v0.1.0-{sha}\n",
            False,
        ),
        (
            "invalid TCE abbreviated tag promotion",
            "+++ b/apps/tce-dashboard/overlays/prod/kustomization.yaml\n+  newTag: prod-v0.1.0-e75e338\n",
            False,
        ),
        (
            "invalid TCE image tag",
            "+++ b/apps/tce-dashboard/overlays/prod/kustomization.yaml\n+          image: ghcr.io/phanthienquoc/tce-dashboard/web:prod-v0.1.0-e75e338\n",
            False,
        ),
        (
            "valid TCE digest image",
            f"+++ b/apps/tce-dashboard/overlays/prod/kustomization.yaml\n+          image: ghcr.io/phanthienquoc/tce-dashboard/web@{digest}\n",
            True,
        ),
        (
            "valid Blue digest promotion",
            f"+++ b/apps/blue-xchange/overlays/prod/kustomization.yaml\n+  digest: {digest}\n",
            True,
        ),
        (
            "invalid Blue tag promotion",
            f"+++ b/apps/blue-xchange/overlays/prod/kustomization.yaml\n+  newTag: prod-v0.1.0-{sha}\n",
            False,
        ),
        (
            "valid Doc Truyen digest promotion",
            f"+++ b/apps/doc-truyen/overlays/prod/kustomization.yaml\n+  digest: {digest}\n",
            True,
        ),
        (
            "invalid Doc Truyen tag promotion",
            f"+++ b/apps/doc-truyen/overlays/prod/kustomization.yaml\n+  newTag: prod-v0.1.0-{sha}\n",
            False,
        ),
        (
            "valid MicroFE digest promotion",
            f"+++ b/platform/microfe/kustomization.yaml\n+  digest: {digest}\n",
            True,
        ),
        (
            "invalid MicroFE placeholder tag",
            "+++ b/platform/microfe/kustomization.yaml\n+  newTag: RELEASE_SHA\n",
            False,
        ),
        (
            "invalid MicroFE mutable tag",
            "+++ b/platform/microfe/shell/deployment.yaml\n+          image: ghcr.io/phanthienquoc/microfe-shell:0.1.0\n",
            False,
        ),
        (
            "valid MicroFE digest image",
            f"+++ b/platform/microfe/shell/deployment.yaml\n+          image: ghcr.io/phanthienquoc/microfe-shell@{digest}\n",
            True,
        ),
        (
            "valid Auth Web source SHA image",
            f"+++ b/platform/microfe/auth-web.yaml\n+          image: ghcr.io/phanthienquoc/auth-service/web:{sha}\n",
            True,
        ),
        (
            "invalid Auth Web mutable image",
            "+++ b/platform/microfe/auth-web.yaml\n+          image: ghcr.io/phanthienquoc/auth-service/web:latest\n",
            False,
        ),
        (
            "valid Auth Web digest image",
            f"+++ b/platform/microfe/auth-web.yaml\n+          image: ghcr.io/phanthienquoc/auth-service/web@{digest}\n",
            True,
        ),
    ]

    for name, diff, should_pass in fixtures:
        errors, inspected = validate_diff(diff)
        passed = not errors and inspected > 0
        if passed != should_pass:
            detail = "; ".join(errors) if errors else f"inspected={inspected}"
            raise SystemExit(f"Image-change contract self-test failed ({name}): {detail}")

    print(f"Image-change contract self-tests passed ({len(fixtures)} fixtures).")


def main(argv: list[str]) -> int:
    if argv == ["--self-test"]:
        self_test()
        return 0
    if len(argv) != 2:
        print(
            "Usage: validate-image-change-contract.py --self-test | <base-sha> <head-sha>",
            file=sys.stderr,
        )
        return 2

    base, head = argv
    result = subprocess.run(
        [
            "git",
            "diff",
            "--no-ext-diff",
            "--unified=0",
            base,
            head,
            "--",
            "apps/tce-dashboard",
            "apps/blue-xchange",
            "apps/doc-truyen",
            "platform/microfe",
        ],
        check=False,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        print(result.stderr, file=sys.stderr)
        return result.returncode

    errors, inspected = validate_diff(result.stdout)
    if errors:
        for error in errors:
            print(f"::error::{error}")
        return 1

    print(
        f"Validated {inspected} changed TCE/Blue/Doc Truyen/MicroFE image reference(s); "
        "no abbreviated, mutable, or placeholder references were introduced."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
