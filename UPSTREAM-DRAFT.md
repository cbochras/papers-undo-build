# Upstream draft (not posted)

Registration at gitlab.gnome.org was previously rejected for the user from this
network (datacenter/VPN detection). Registering or posting may need a different
network (for example the phone's mobile data) or a GNOME Foundation account
recovery request. Nothing below has been posted.

Review before posting: the "Tested" section must be true. At the time of writing
the patches were applied to 51.1 and to `main` (21bc97ae5) but not compiled or run.

## Issue: On-screen Undo/Redo buttons and a side-docked annotation toolbar for touch

**Title:** On-screen Undo/Redo buttons and a side-docked annotation toolbar for touch

**Labels (suggested):** 1. Feature, Annotations

### Problem

On a tablet without a keyboard there is no way to undo or redo an annotation
change. Papers 51.1 has undo and redo (`PpsUndoContext`, `doc.undo`, `doc.redo`)
but only through Ctrl+Z and Ctrl+Shift+Z, and the only on-screen undo is the
"Undo" button in the "Annotation deleted" toast for seven seconds. A mistake
while highlighting or drawing can only be reverted from a keyboard.

The annotation toolbar is a horizontal bar in the bottom right corner. On a
tablet held in landscape this is far from the hand holding it, and its buttons
are about 34 px.

### Environment

* Papers 51.1 (`papers-51.1-1.fc45`, `papers-libs-51.1-1.fc45`), Fedora 45
* Lenovo Yoga Book YB1-X91F: 10.1" touch tablet, 1920x1200 at 1.67 scale
  (about 1150x720 logical px), touch and stylus input, no hardware keyboard in use

### Related issues

* #357 (closed): undo for annotations, the base this builds on
* #483 (closed): no visual cue that undoing is possible
* #665 (open): annotation shortcuts for drawing
* #707 (open): crash on undo after removing an annotation
* #728 (open): undo and redo missing in the keyboard shortcuts dialog

### Proposal

1. Undo and Redo buttons in the annotation toolbar, wired to `doc.undo` and
   `doc.redo`, insensitive when the stacks are empty. The shortcuts stay.
2. Dock the annotation toolbar vertically on the right edge, centred, with
   buttons of at least 48 px; popovers open to the left; the zoom buttons step
   aside while the edit tools are open.
3. A small `can-undo` / `can-redo` property pair on `PpsUndoContext` so the UI
   can follow the stack state.

On #707: the crash is a `g_assert_not_reached()` in
`pdf_document_annotations_add_annotation()`, reached when undoing the removal of a
file-attachment annotation, since the backend has no case for
`PPS_ANNOTATION_TYPE_ATTACHMENT`. The series does not register an undo action
for removed attachment annotations (and hides the toast's Undo button for them).
A real re-add in the backend would be better but poppler-glib has no constructor
for file attachment annotations.

### Tested

* Applies cleanly to 51.1 and to `main` at 21bc97ae5.
* (Fill in after a real build:) compiled with meson on Fedora 45, tried on the
  tablet.

## Merge request description (short)

Title: `shell: Undo/Redo buttons and a vertical annotation toolbar for touch`

```
Add Undo and Redo buttons to the annotation toolbar and dock the toolbar on the
right edge, vertically centred, with 48 px buttons, so annotations can be edited
on a touch tablet without a keyboard.

* libview: PpsUndoContext gets read-only can-undo and can-redo properties.
* shell: doc.undo and doc.redo follow those properties; the buttons use the
  existing actions, icons and strings.
* shell: the toolbar is vertical, popovers open to the left, and the zoom
  buttons move aside while the tools are open.
* libview/shell: removing a file attachment annotation is no longer undoable,
  since the PDF backend cannot add it back (Closes #707).

Related: #357 #483 #665 #728.
Known limitation: the expanded toolbar needs about 520 px of window height.
```

Commits in the series: see `patches/`.
