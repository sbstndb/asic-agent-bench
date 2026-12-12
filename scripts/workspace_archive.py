"""Safe extraction of workspace snapshots outside the guest."""
import os
from pathlib import PurePosixPath
import tarfile


def workspace_filter(member, destination):
    """Relocate absolute guest workspace links before applying data_filter."""
    if member.issym() and member.linkname.startswith("/workspace/"):
        name = PurePosixPath(member.name)
        target = PurePosixPath(member.linkname).relative_to("/workspace")
        if not name.is_absolute() and ".." not in name.parts + target.parts:
            member = member.replace(linkname=os.path.relpath(target, name.parent))
    return tarfile.data_filter(member, destination)
