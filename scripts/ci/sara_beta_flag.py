#!/usr/bin/env python3
"""Resolve the Sara preview build flag consistently for every release platform.

A beta tag enables it. Manual beta builds may explicitly opt out. Non-beta
builds and unrecognized events always leave it disabled.
"""
import os
import re


def enabled(event: str, ref_name: str, version_name: str, manual_choice: str) -> bool:
    if event == "push":
        version = ref_name
        choice = True
    elif event == "workflow_dispatch":
        version = version_name
        choice = manual_choice.lower() == "true"
    else:
        return False
    return choice and re.search(r"(?:^|[-.])beta(?:$|[-.0-9])", version, re.I) is not None


if __name__ == "__main__":
    value = enabled(
        os.environ.get("GITHUB_EVENT_NAME", ""),
        os.environ.get("GITHUB_REF_NAME", ""),
        os.environ.get("INPUT_VERSION_NAME", ""),
        os.environ.get("INPUT_FACE_TO_FACE_BETA", ""),
    )
    print(str(value).lower())
