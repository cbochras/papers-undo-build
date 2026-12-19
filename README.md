# papers-undo-build

Patched build of GNOME Papers 51.1 for Fedora 45, for a touch tablet
(Lenovo Yoga Book YB1-X91F, x86_64). Nothing in this repository publishes or
installs anything by itself.

## What it changes
Current release: `51.1-1.fc45.yb4`, patches 0001 to 0006, applied in order to the
Papers 51.1 tarball.

| Patch | What it does |
|---|---|
| `0001-libview-Don-t-register-undo-...patch` | Guard for upstream #707 (crash on undo after removing an annotation): removing a file-attachment annotation is no longer undoable, and its "Annotation deleted" toast has no Undo button. Everything else is unchanged. |
| `0002-libview-Add-can-undo-and-can-redo-...patch` | Read-only `can-undo` and `can-redo` properties on `PpsUndoContext`. |
| `0003-shell-Add-undo-and-redo-buttons-...patch` | Undo and Redo buttons in the annotation toolbar, wired to `doc.undo` and `doc.redo`. They grey out when there is nothing to undo or redo. Ctrl+Z and Ctrl+Shift+Z still work. |
| `0004-shell-Make-the-annotation-toolbar-vertical-...patch` | Vertical toolbar docked on the right edge, vertically centred. Tool popovers open to the left. While the edit tools are open, the zoom buttons move left of the toolbar. |
| `0005-shell-Make-the-annotation-toolbar-freely-...patch` | Movable toolbar. Dragging the handle or any toolbar background that is not a button moves it. The position is kept in the `annot-toolbar-position` key of `org.gnome.Papers.Default` as fractions of the free space, so it is clamped on resize and rotation (an out-of-range value means the centre of the right edge). Popovers open left when the bar is on the right half, right otherwise. |
| `0006-shell-Let-the-user-reorder-the-annotation-toolbar-bu...patch` | Smaller 38 px buttons, a full-width drag handle, and the edit button on top under the handle. Long press (500 ms) a tool button to lift it, drag to a new place, release to drop; a tap still acts. The handle and edit button stay on top. Order is kept in the `annot-toolbar-order` key (empty means default). Separators show only in the default order. "Reset order": long press the edit button, right click an item, or press the Menu key. Alt+Up and Alt+Down move the focused button. |

## Screenshot
![Expanded vertical annotation toolbar on the right edge of a PDF page](docs/screenshot.png)

The image shows the expanded toolbar on the right edge of a PDF page. From top to
bottom: drag handle, close (x), Undo, Redo, highlighter, freehand pen, pen, text,
eraser, colour swatch. (`docs/screenshot.png` is added by the repository owner.)

## How the build works

`scripts/prepare.sh` builds an `rpmbuild` tree:

* Fedora dist-git `papers.spec` at commit
  `6e8b6e50a5ba87832b0ce7c355a4a1cffba251a9` (`papers-51.1-1.fc45`).
* `papers-51.1.tar.xz` from download.gnome.org, verified against sha256
  `ac0db229883b3d2aacbbda1700dc12aa69716664df201120926096f066e4796b` and
  against the sha512 in dist-git. The vendor tarball that the spec lists as
  `Source1` (unused on Fedora) is fetched from Fedora's lookaside cache and
  sha512-verified so that `rpmbuild` finds every source.
* Our patches are added as `Patch1001`..`Patch1006`. The spec uses
  `%autosetup -p1`, which applies every `PatchN:` line, so `%prep` is untouched.
* `Release` becomes `1%{?dist}.yb4` (full version `51.1-1.fc45.yb4`). RPM
  compares `1.fc45` < `1.fc45.yb4` (the extra trailing segment wins), so this
  build is newer than Fedora's `51.1-1.fc45`. It is older than Fedora
  `51.1-2.fc45` and `51.2-1.fc45`, so those would replace it (see "Keep Fedora
  from replacing it").
* `%autorelease`/`%autochangelog` are replaced with a fixed Release and an
  explicit changelog entry (they need rpmautospec and git history).

`.github/workflows/build.yml` runs it in `registry.fedoraproject.org/fedora:45`.
It can only be started by hand (`workflow_dispatch`), has `contents: read`, and
uses no secrets. It runs `dnf builddep`, `rpmbuild -ba` (which also runs the
spec's `%check`, i.e. `meson test`), and uploads the RPMs, the SRPM and
`SHA256SUMS` as the artifact `papers-yb4-fc45`.

## Which RPMs to install

Install them together, from the same build:

* `papers` and `papers-libs`: required together. The patched `papers` binary reads
  a property that only the patched `libppsview` has, and the spec pins
  `papers-libs = %{version}-%{release}`.
* `papers-previewer` and `papers-thumbnailer`: `papers` requires them at the same
  version-release, so dnf pulls in these builds too.
* `papers-nautilus`, `papers-devel`, `papers-doc`: only if already installed. They
  require `papers-libs` at the exact version-release as well, so install the
  matching builds from the artifact, or dnf will refuse or remove them.
* Skip `*-debuginfo`, `*-debugsource` and the `.src.rpm`.

Do not install `papers` alone and do not mix builds.

## Install on the tablet

Download and unpack the artifact (see below), check the sums, then:

```
cd ~/papers-rpms
sha256sum -c SHA256SUMS
sudo dnf install ./papers-51.1-1.fc45.yb4.x86_64.rpm \
  ./papers-libs-51.1-1.fc45.yb4.x86_64.rpm \
  ./papers-previewer-51.1-1.fc45.yb4.x86_64.rpm \
  ./papers-thumbnailer-51.1-1.fc45.yb4.x86_64.rpm
```

(`sudo dnf install ./papers-*.rpm` also works if you first move the debuginfo,
debugsource and `.src.rpm` files out of the folder.) Check with
`rpm -q papers papers-libs`; both must show `51.1-1.fc45.yb4`.

The RPMs are unsigned. If dnf refuses them because of the signature, add
`--no-gpgchecks` to that one install command (only for files you downloaded from
your own artifact and checked with `SHA256SUMS`).

## Keep Fedora from replacing it

Fedora's `papers-51.1-1.fc45` is lower than ours, so it will not replace the build. A
Fedora rebuild such as `51.1-2.fc45` or a new `51.2-1.fc45` is higher and **will**
replace it on the next `dnf upgrade`, silently dropping the patches. To hold the
build on dnf5 (Fedora 45):

```
sudo dnf versionlock add papers papers-libs papers-previewer papers-thumbnailer
sudo dnf versionlock list
```

dnf5 has `versionlock` built in (lock file `/etc/dnf/versionlock.toml`), so there is
nothing to install. `python3-dnf-plugin-versionlock` and
`/etc/dnf/plugins/versionlock.list` belong to dnf4 and are ignored by dnf5. `add`
locks the installed version. Add `papers-nautilus` etc. to the command if installed.
While locked, security fixes to Papers are not installed either.
After every Fedora papers update you want, rebuild: change the pins in
`scripts/prepare.sh` (dist-git commit, tarball, checksums), re-run the workflow,
unlock, install the new RPMs, lock again.

## Roll back

```
sudo dnf versionlock delete papers papers-libs papers-previewer papers-thumbnailer
sudo dnf distro-sync papers papers-libs papers-previewer papers-thumbnailer
```

`distro-sync` moves the packages to the version in the enabled repositories, which
includes downgrading `51.1-1.fc45.yb4` to `51.1-1.fc45` (or to whatever Fedora has
now). Include `papers-nautilus` etc. if you installed them. Check with
`rpm -q papers papers-libs`.

## Build locally (any machine with rpm tools)

```
scripts/prepare.sh ./build
cd build/rpmbuild
sudo dnf builddep SPECS/papers.spec
rpmbuild -ba --define "_topdir $PWD" SPECS/papers.spec
```

## Risks

* The RPMs are unsigned and come from this repository, not from Fedora.
* Fedora updates replace the build unless locked (see above).
* `papers` and `papers-libs` have to match exactly (ABI/properties).
* The build is for Fedora 45 and Papers 51.1 only. It has been tried on one
  Lenovo Yoga Book YB1-X91F; other devices, Flatpak and RTL layouts are untested.

## Maintenance
Versionlock blocks Papers security updates from Fedora. For each Fedora Papers
update, rebuild the patches against the new version (update the pins in
`scripts/prepare.sh`, run the workflow, unlock, install, lock again), or roll back
to Fedora's package.

## Licensing
See `LICENSE-NOTE.md` for the licensing notes.
