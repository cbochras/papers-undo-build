# papers-undo-build

Patched build of GNOME Papers 51.1 for Fedora 45, for a touch tablet
(Lenovo Yoga Book YB1-X91F, x86_64). Nothing in this repository publishes or
installs anything by itself.

## What it changes

1. **Undo and Redo buttons** in the annotation toolbar (the pen/highlighter
   toolbar that opens with the edit button). Ctrl+Z and Ctrl+Shift+Z still work.
   Both buttons are greyed out when there is nothing to undo or redo.
2. **Vertical toolbar** docked on the right edge, vertically centred, with
   buttons of at least 48 px. Tool option popovers open to the left. While the
   edit tools are open, the zoom buttons move left of the toolbar.
3. **Crash guard for upstream issue #707** (crash on undo after removing an
   annotation): removing a file-attachment annotation is no longer undoable and
   its "Annotation deleted" toast has no Undo button. Everything else is
   unchanged. See `patches/0001-*.patch` for the reasoning.

Patches (apply in order to the 51.1 tag or the 51.1 tarball):

| File | Content |
|---|---|
| `0001-libview-Don-t-register-undo-...patch` | #707 guard |
| `0002-libview-Add-can-undo-and-can-redo-...patch` | `can-undo`/`can-redo` properties on `PpsUndoContext` |
| `0003-shell-Add-undo-and-redo-buttons-...patch` | the two buttons |
| `0004-shell-Make-the-annotation-toolbar-vertical-...patch` | vertical, 48 px layout |
| `0005-shell-Make-the-annotation-toolbar-freely-...patch` | draggable toolbar: grip at the top, position kept in the `annot-toolbar-position` key of `org.gnome.Papers.Default` (fractions of the free space, so it is clamped on resize/rotation; an out-of-range value means the centre of the right edge); tool popovers open left when the bar is on the right half, right otherwise |
| `0006-shell-Let-the-user-reorder-the-annotation-toolbar-bu...patch` | reorderable toolbar buttons: long press an item to lift it, drag up or down, release to drop (tap still acts). Handle and edit button stay on top. Order kept in the `annot-toolbar-order` key (empty = default). Separators show only in the default order. "Reset toolbar order": long press the edit button, right click an item, or Menu key. Alt+Up/Alt+Down moves the focused item. The four tools are now separate round buttons instead of one joined group |

## How the build works

`scripts/prepare.sh` builds an `rpmbuild` tree:

* Fedora dist-git `papers.spec` at commit
  `6e8b6e50a5ba87832b0ce7c355a4a1cffba251a9` (`papers-51.1-1.fc45`).
* `papers-51.1.tar.xz` from download.gnome.org, verified against sha256
  `ac0db229883b3d2aacbbda1700dc12aa69716664df201120926096f066e4796b` and
  against the sha512 in dist-git. The vendor tarball that the spec lists as
  `Source1` (unused on Fedora) is fetched from Fedora's lookaside cache and
  sha512-verified so that `rpmbuild` finds every source.
* Our patches are added as `Patch1001`..`Patch1005`. The spec uses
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
* The code was not compiled or run when this repository was prepared. See
  `papers-undo-report.md` in the parent folder for what was and was not verified.
