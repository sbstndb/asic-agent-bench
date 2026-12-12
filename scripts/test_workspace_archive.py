import tarfile
import tempfile
import unittest

from workspace_archive import workspace_filter


class WorkspaceArchiveTest(unittest.TestCase):
    def link(self, target):
        member = tarfile.TarInfo("./char/model.hpp")
        member.type = tarfile.SYMTYPE
        member.linkname = target
        with tempfile.TemporaryDirectory() as directory:
            return workspace_filter(member, directory).linkname

    def test_guest_path(self):
        self.assertEqual(self.link("/workspace/model.hpp"), "../model.hpp")
        self.assertEqual(self.link("model.hpp"), "model.hpp")

    def test_outside_workspace(self):
        for target in ("/tmp/file", "/workspace/../file", "../../file", "/workspace2/file"):
            with self.subTest(target=target), self.assertRaises(tarfile.FilterError):
                self.link(target)
