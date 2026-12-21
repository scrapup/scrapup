import os
import tempfile
import unittest
import zipfile
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO

from helpers import make_skill, skill_md

import package


def run(argv):
    with redirect_stdout(StringIO()), redirect_stderr(StringIO()):
        return package.main(argv)


class PackageTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = self.tmp.name
        self.out = os.path.join(self.base, "dist")

    def tearDown(self):
        self.tmp.cleanup()

    def test_creates_zip_with_single_top_folder(self):
        root = make_skill(self.base, files={"references/ref.md": "x", ".DS_Store": "x"})
        self.assertEqual(run([root, "--out", self.out]), 0)
        names = zipfile.ZipFile(os.path.join(self.out, "demo-skill.zip")).namelist()
        self.assertEqual(sorted(names), ["demo-skill/SKILL.md", "demo-skill/references/ref.md"])

    def test_refuses_invalid_skill(self):
        root = make_skill(self.base, md=skill_md(name="outro"))
        self.assertEqual(run([root, "--out", self.out]), 1)
        self.assertFalse(os.path.exists(os.path.join(self.out, "demo-skill.zip")))

    def test_refuses_existing_zip_without_force(self):
        root = make_skill(self.base)
        self.assertEqual(run([root, "--out", self.out]), 0)
        self.assertEqual(run([root, "--out", self.out]), 3)
        self.assertEqual(run([root, "--out", self.out, "--force"]), 0)

    def test_missing_dir(self):
        self.assertEqual(run([os.path.join(self.base, "nada"), "--out", self.out]), 2)


if __name__ == "__main__":
    unittest.main()
