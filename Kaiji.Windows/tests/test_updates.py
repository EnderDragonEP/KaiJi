"""Tests for the update check: python -m unittest discover tests"""
import io
import json
import os
import sys
import unittest
import urllib.error
from unittest import mock

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from kaiji_app import updates  # noqa: E402


class UpdateTests(unittest.TestCase):
    def test_versions_compare_as_numbers(self):
        self.assertEqual(updates.version_key("v1.2"), (1, 2, 0))
        self.assertEqual(updates.version_key("1.10.0+3"), (1, 10, 0))
        self.assertTrue(updates.newer("v1.10.0", "1.9.9"))
        self.assertTrue(updates.newer("1.1.1", "1.1.0"))
        self.assertFalse(updates.newer("v1.1.0", "1.1.0"))
        self.assertFalse(updates.newer("1.0.9", "1.1.0"))

    def test_the_latest_release_and_its_page(self):
        answer = io.BytesIO(json.dumps({
            "tag_name": "v1.2.0",
            "html_url": "https://github.com/EnderDragonEP/KaiJi/releases/tag/v1.2.0"}).encode())
        with mock.patch("urllib.request.urlopen", return_value=answer) as urlopen:
            self.assertEqual(updates.latest(), (
                "1.2.0", "https://github.com/EnderDragonEP/KaiJi/releases/tag/v1.2.0"))
        self.assertEqual(urlopen.call_args[0][0].full_url, updates.LATEST)

    def test_no_release_yet_is_not_an_error(self):
        missing = urllib.error.HTTPError(updates.LATEST, 404, "Not Found", {}, None)
        with mock.patch("urllib.request.urlopen", side_effect=missing):
            self.assertIsNone(updates.latest())

    def test_github_out_of_reach_is_an_error(self):
        with mock.patch("urllib.request.urlopen", side_effect=urllib.error.URLError("offline")):
            with self.assertRaises(OSError):
                updates.latest()


if __name__ == "__main__":
    unittest.main()
