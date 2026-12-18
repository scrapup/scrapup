import json
import os
import subprocess
import sys
import tempfile
import unittest
import warnings
import zipfile

from helpers import SCRIPTS_DIR, error_rules, make_skill, skill_md, warning_rules

import validate as v


class FrontmatterTest(unittest.TestCase):
    def test_parses_scalars_and_metadata(self):
        text = ("---\nname: x\ndescription: \"a: b\"\nlicense: MIT\nmetadata:\n"
                "  author: marco\n  tags:\n    - a\n    - b\n---\ncorpo")
        fm, body = v.parse_frontmatter(text)
        self.assertEqual(fm["description"], "a: b")
        self.assertEqual(fm["metadata"], {"author": "marco", "tags": ["a", "b"]})
        self.assertEqual(body, "corpo")

    def test_inline_list(self):
        fm, _ = v.parse_frontmatter("---\nmetadata:\n  tags: [a, b]\n---\n")
        self.assertEqual(fm["metadata"]["tags"], ["a", "b"])

    def test_top_level_list(self):
        fm, _ = v.parse_frontmatter("---\npaths:\n  - a/**\n---\n")
        self.assertEqual(fm["paths"], ["a/**"])

    def test_must_start_on_first_line(self):
        with self.assertRaises(v.FrontmatterError):
            v.parse_frontmatter("\n---\nname: x\n---\n")

    def test_requires_closing(self):
        with self.assertRaises(v.FrontmatterError):
            v.parse_frontmatter("---\nname: x\n")

    def test_block_scalar_rejected(self):
        with self.assertRaises(v.FrontmatterError):
            v.parse_frontmatter("---\ndescription: >\n  texto\n---\n")

    def test_nested_map_beyond_two_levels_rejected(self):
        with self.assertRaises(v.FrontmatterError):
            v.parse_frontmatter("---\nmetadata:\n  a:\n    b: c\n---\n")


class ValidateDirTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def test_valid_skill_has_no_errors(self):
        root = make_skill(self.base, files={"references/ref.md": "```bash\necho oi\n```\n",
                                            "assets/t.txt": "y"})
        report = v.validate(root)
        self.assertEqual(report.errors, [])
        self.assertTrue(report.ok)

    def test_name_invalid_format(self):
        root = make_skill(self.base, md=skill_md(name="Demo--Skill"))
        self.assertIn("E-NAME-FORMAT", error_rules(v.validate(root)))

    def test_name_leading_hyphen(self):
        root = make_skill(self.base, folder="-demo", md=skill_md(name="-demo"))
        self.assertIn("E-NAME-FORMAT", error_rules(v.validate(root)))

    def test_name_over_64(self):
        name = "a" * 65
        root = make_skill(self.base, folder=name, md=skill_md(name=name))
        self.assertIn("E-NAME-FORMAT", error_rules(v.validate(root)))

    def test_name_must_match_folder(self):
        root = make_skill(self.base, md=skill_md(name="outro-nome"))
        self.assertIn("E-NAME-FOLDER", error_rules(v.validate(root)))

    def test_description_missing(self):
        root = make_skill(self.base, md="---\nname: demo-skill\n---\ncorpo")
        self.assertIn("E-DESCRIPTION-MISSING", error_rules(v.validate(root)))

    def test_description_at_limit_is_valid(self):
        root = make_skill(self.base, md=skill_md(description="d" * 1024))
        self.assertTrue(v.validate(root).ok)

    def test_description_over_limit(self):
        root = make_skill(self.base, md=skill_md(description="d" * 1025))
        self.assertIn("E-DESCRIPTION-LENGTH", error_rules(v.validate(root)))

    def test_frontmatter_not_on_first_line(self):
        root = make_skill(self.base, md="\n" + skill_md())
        self.assertIn("E-FRONTMATTER", error_rules(v.validate(root)))

    def test_license_empty(self):
        root = make_skill(self.base, md=skill_md(extra="license: \"\"\n"))
        self.assertIn("E-LICENSE-EMPTY", error_rules(v.validate(root)))

    def test_metadata_list_of_strings_is_valid(self):
        root = make_skill(self.base, md=skill_md(extra="metadata:\n  author: x\n  tags:\n    - a\n"))
        self.assertTrue(v.validate(root).ok)

    def test_metadata_must_be_map(self):
        root = make_skill(self.base, md=skill_md(extra="metadata: texto\n"))
        self.assertIn("E-METADATA-TYPE", error_rules(v.validate(root)))

    def test_body_over_limit(self):
        root = make_skill(self.base, md=skill_md(body="x" * 500_001))
        self.assertIn("E-BODY-LENGTH", error_rules(v.validate(root)))

    def test_two_skill_md(self):
        root = make_skill(self.base, files={"references/SKILL.md": skill_md()})
        self.assertIn("E-SKILLMD-COUNT", error_rules(v.validate(root)))

    def test_skill_md_missing_at_root(self):
        root = os.path.join(self.base, "demo-skill")
        os.makedirs(os.path.join(root, "sub"))
        with open(os.path.join(root, "sub", "SKILL.md"), "w", encoding="utf-8") as fh:
            fh.write(skill_md())
        self.assertIn("E-SKILLMD-LOCATION", error_rules(v.validate(root)))

    def test_file_count_at_limit_is_valid(self):
        files = {f"assets/f{i}.txt": "x" for i in range(99)}
        self.assertTrue(v.validate(make_skill(self.base, files=files)).ok)

    def test_file_count_over_limit(self):
        files = {f"assets/f{i}.txt": "x" for i in range(100)}
        self.assertIn("E-FILE-COUNT", error_rules(v.validate(make_skill(self.base, files=files))))

    def test_depth_over_limit(self):
        deep = "references/" + "/".join(f"d{i}" for i in range(10)) + "/f.md"
        self.assertIn("E-DEPTH", error_rules(v.validate(make_skill(self.base, files={deep: "x"}))))

    def test_depth_at_limit_is_valid(self):
        deep = "references/" + "/".join(f"d{i}" for i in range(9)) + "/f.md"
        self.assertTrue(v.validate(make_skill(self.base, files={deep: "x"})).ok)

    def test_code_file_in_scripts_rejected(self):
        root = make_skill(self.base, files={"scripts/run.py": "print(1)\n"})
        self.assertIn("E-CODE-FILE", error_rules(v.validate(root)))

    def test_code_file_outside_scripts_rejected(self):
        root = make_skill(self.base, files={"assets/tool.py": "print(1)\n"})
        self.assertIn("E-CODE-FILE", error_rules(v.validate(root)))

    def test_code_extension_case_insensitive(self):
        root = make_skill(self.base, files={"references/run.SH": "echo oi\n"})
        self.assertIn("E-CODE-FILE", error_rules(v.validate(root)))

    def test_other_code_extensions_rejected(self):
        for rel in ("assets/a.js", "assets/b.ts", "assets/c.rb", "assets/d.ps1", "assets/e.exe"):
            with self.subTest(rel=rel):
                base = tempfile.mkdtemp(dir=self.base)
                root = make_skill(base, files={rel: "x"})
                self.assertIn("E-CODE-FILE", error_rules(v.validate(root)))

    def test_shebang_in_text_file_warns(self):
        root = make_skill(self.base, files={"assets/run.txt": "#!/bin/bash\necho oi\n"})
        report = v.validate(root)
        self.assertTrue(report.ok)
        self.assertIn("W-SHEBANG", warning_rules(report))

    def test_data_files_allowed(self):
        root = make_skill(self.base, files={"assets/t.json": "{}", "assets/t.csv": "a,b",
                                            "references/s.yaml": "a: 1"})
        self.assertTrue(v.validate(root).ok)

    def test_symlink_rejected(self):
        root = make_skill(self.base, files={"references/a.md": "x"})
        os.symlink(os.path.join(root, "references", "a.md"), os.path.join(root, "references", "b.md"))
        self.assertIn("E-SYMLINK", error_rules(v.validate(root)))

    def test_junk_files_ignored(self):
        root = make_skill(self.base, files={".DS_Store": "x", "assets/__pycache__/a.pyc": "x"})
        self.assertTrue(v.validate(root).ok)

    def test_claude_keys_warn_without_error(self):
        root = make_skill(self.base, md=skill_md(extra="user-invocable: true\n"))
        report = v.validate(root)
        self.assertTrue(report.ok)
        self.assertIn("W-CLAUDE-KEY", warning_rules(report))

    def test_unknown_key_warns(self):
        root = make_skill(self.base, md=skill_md(extra="version: 1\n"))
        self.assertIn("W-UNKNOWN-KEY", warning_rules(v.validate(root)))

    def test_scrapforge_reference_warns(self):
        root = make_skill(self.base, md=skill_md(body="\nUse /scrapforge:cnv\n"))
        self.assertIn("W-CLAUDE-REF", warning_rules(v.validate(root)))


class ValidateZipTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.base = self.tmp.name

    def tearDown(self):
        self.tmp.cleanup()

    def _zip(self, members):
        path = os.path.join(self.base, "s.zip")
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            with zipfile.ZipFile(path, "w") as zf:
                for name, content in members:
                    zf.writestr(name, content)
        return path

    def test_top_folder_ok(self):
        self.assertTrue(v.validate(self._zip([("demo-skill/SKILL.md", skill_md())])).ok)

    def test_root_skill_md_ok(self):
        self.assertTrue(v.validate(self._zip([("SKILL.md", skill_md())])).ok)

    def test_folder_mismatch(self):
        report = v.validate(self._zip([("outra/SKILL.md", skill_md())]))
        self.assertIn("E-NAME-FOLDER", error_rules(report))

    def test_parent_reference_rejected(self):
        report = v.validate(self._zip([("demo-skill/SKILL.md", skill_md()),
                                       ("demo-skill/../evil.txt", "x")]))
        self.assertIn("E-PATH", error_rules(report))

    def test_duplicate_rejected(self):
        report = v.validate(self._zip([("demo-skill/SKILL.md", skill_md()),
                                       ("demo-skill/a.md", "x"), ("demo-skill/a.md", "y")]))
        self.assertIn("E-DUPLICATE", error_rules(report))

    def test_target_not_dir_nor_zip(self):
        path = os.path.join(self.base, "x.txt")
        with open(path, "w") as fh:
            fh.write("x")
        self.assertIn("E-TARGET", error_rules(v.validate(path)))


class CliTest(unittest.TestCase):
    def test_exit_codes_and_json(self):
        with tempfile.TemporaryDirectory() as base:
            good = make_skill(base)
            bad = make_skill(base, folder="bad-skill", md=skill_md(name="outro"))
            script = os.path.join(SCRIPTS_DIR, "validate.py")
            ok = subprocess.run([sys.executable, script, good], capture_output=True, text=True)
            ko = subprocess.run([sys.executable, script, bad], capture_output=True, text=True)
            usage = subprocess.run([sys.executable, script], capture_output=True, text=True)
        self.assertEqual(ok.returncode, 0)
        self.assertTrue(json.loads(ok.stdout)["ok"])
        self.assertEqual(ko.returncode, 1)
        self.assertFalse(json.loads(ko.stdout)["ok"])
        self.assertEqual(usage.returncode, 2)


if __name__ == "__main__":
    unittest.main()
