import importlib.util
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("sara_beta_flag", ROOT / "scripts/ci/sara_beta_flag.py")
policy = importlib.util.module_from_spec(spec)
spec.loader.exec_module(policy)


class SaraBetaFlagTests(unittest.TestCase):
    def test_manual_beta_and_explicit_opt_out(self):
        self.assertTrue(policy.enabled("workflow_dispatch", "branch", "1.41.1-beta.3", "true"))
        self.assertFalse(policy.enabled("workflow_dispatch", "branch", "1.41.1-beta.3", "false"))
        self.assertFalse(policy.enabled("workflow_dispatch", "branch", "1.41.1-beta.3", ""))

    def test_tags_and_stable_builds(self):
        for tag in ["1.41.1-beta.2", "1.40.0-Beta", "1.40.5-beta-diagnostic"]:
            self.assertTrue(policy.enabled("push", tag, "", ""), tag)
        for tag in ["1.41.1", "1.41.1-rc.1", "alphabetatest"]:
            self.assertFalse(policy.enabled("push", tag, "", ""), tag)
            self.assertFalse(policy.enabled("workflow_dispatch", "branch", tag, "true"), tag)
        self.assertFalse(policy.enabled("pull_request", "1.41.1-beta.2", "", "true"))

    def test_all_release_platforms_use_the_same_policy(self):
        text = (ROOT / ".github/workflows/build_final_complete.yml").read_text()
        for name in ["Build APK (arm64-v8a only — IN4-73)", "Build Linux Release", "Build Windows Release", "Build iOS (no codesign) Release"]:
            step = text.split("      - name: " + name + "\n", 1)[1].split("\n      - name:", 1)[0]
            self.assertIn("FACE_TO_FACE_BETA=$(python3 scripts/ci/sara_beta_flag.py)", step, name)
            self.assertIn("--dart-define=IN4UP_FACE_TO_FACE_BETA=$FACE_TO_FACE_BETA", step, name)
            self.assertIn("INPUT_VERSION_NAME: ${{ inputs.version_name }}", step, name)
            self.assertIn("INPUT_FACE_TO_FACE_BETA: ${{ inputs.face_to_face_beta }}", step, name)
        choice = text.split("      face_to_face_beta:\n", 1)[1].split("      build_android:", 1)[0]
        self.assertIn("default: true", choice)


if __name__ == "__main__":
    unittest.main()
