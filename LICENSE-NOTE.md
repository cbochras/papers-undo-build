# License

GNOME Papers is free software. The upstream project is a mix of licenses
(mainly GPL-2.0-or-later, GPL-3.0-or-later, LGPL-2.0/2.1-or-later; see
`COPYING` in the Papers sources and the `License:` tag of Fedora's
`papers.spec`).

The patches in `patches/` modify files of Papers (`libview/` and `shell/`).
They are derivative works and inherit the license of the files they modify.
Contributions in this repository are offered under **GPL-3.0-or-later**, which
is compatible with the files they touch, and may be relicensed to match the
file they are merged into if they are submitted upstream.

`scripts/prepare.sh` and `.github/workflows/build.yml` are helper scripts
that contain no Papers code. They are also offered under GPL-3.0-or-later for
simplicity.

This repository does not contain the Papers sources or Fedora's spec file.
`scripts/prepare.sh` downloads them at build time from their official
locations (Fedora dist-git, download.gnome.org, Fedora's lookaside cache), and
they stay under their own licenses.
