# -*- coding: utf-8 -*-
"""Rhino 端簡易對話框：階層圖層選取（可捲動）。對齊 R2B。"""
from __future__ import annotations

from typing import Optional, Sequence

from foundation.export_cmd import use_rhino9_runtime
from rhino.layer_collect import top_level_layer_paths, top_level_of


def _pick_layer_listbox(
    layer_paths: Sequence[str],
    *,
    default_path: Optional[str],
    title: str,
    message: str,
) -> Optional[str]:
    """備援：縮排 ListBox（有捲軸；視覺階層）。"""
    import rhinoscriptsyntax as rs  # type: ignore

    display = []
    for path in layer_paths:
        parts = path.split("::")
        indent = "    " * (len(parts) - 1)
        display.append("{}{}".format(indent, parts[-1]))

    selected = rs.ListBox(display, message=message, title=title)
    if selected is None:
        return None
    try:
        idx = display.index(selected)
    except ValueError:
        return None
    return str(layer_paths[idx])


def dialog_button_row(ok, cancel):
    """OK／Cancel 維持系統按鈕高度，不跟著視窗被拉高。"""
    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore

    spacer = forms.Label()
    spacer.Text = ""
    row = forms.TableRow()
    row.ScaleHeight = False
    row.Cells.Add(forms.TableCell(spacer, True))
    row.Cells.Add(forms.TableCell(ok, False))
    row.Cells.Add(forms.TableCell(cancel, False))
    buttons = forms.TableLayout()
    buttons.Spacing = drawing.Size(8, 0)
    buttons.Rows.Add(row)
    return buttons


def show_centered_dialog(dialog) -> None:
    """視窗放在螢幕工作區正中，不把 Rhino 主視窗當 owner。"""
    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore

    def _place(sender, _event):
        try:
            area = forms.Screen.PrimaryScreen.WorkingArea
            width = int(getattr(sender, "Width", 0) or 0)
            height = int(getattr(sender, "Height", 0) or 0)
            if width <= 0:
                width = int(sender.ClientSize.Width)
            if height <= 0:
                height = int(sender.ClientSize.Height)
            sender.Location = drawing.Point(
                int(area.X + max(0, (area.Width - width) / 2)),
                int(area.Y + max(0, (area.Height - height) / 2)),
            )
        except Exception:
            pass

    try:
        dialog.Owner = None
    except Exception:
        pass
    try:
        dialog.Shown += _place
    except Exception:
        pass
    _place(dialog, None)
    dialog.ShowModal()


def _pick_layer_rhino9(
    layer_paths: Sequence[str],
    *,
    default_path: Optional[str],
    title: str,
    message: str,
) -> Optional[str]:
    """Rhino 9：只列最上層，視窗固定在畫面中央。"""
    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore
    from System.Collections.Generic import List as NetList  # type: ignore

    paths = list(top_level_layer_paths(layer_paths))
    if not paths:
        return None
    preferred = top_level_of(default_path or "")
    if preferred not in paths:
        preferred = paths[0]

    class RootLayerDialog(forms.Dialog):
        def __init__(self):
            forms.Dialog.__init__(self)
            self.Title = title
            self.Padding = drawing.Padding(8)
            self.Resizable = False
            self.ClientSize = drawing.Size(280, 360)
            self.selected_path = None

            label = forms.Label()
            label.Text = message
            store = NetList[str]()
            for name in paths:
                store.Add(name)
            listing = forms.ListBox()
            listing.DataStore = store
            listing.Height = 260
            listing.SelectedIndex = paths.index(preferred)
            self._listing = listing
            listing.MouseDoubleClick += self._on_double_click

            ok = forms.Button()
            ok.Text = "OK"
            cancel = forms.Button()
            cancel.Text = "Cancel"
            ok.Click += self._on_ok
            cancel.Click += self._on_cancel
            self.DefaultButton = ok
            self.AbortButton = cancel

            layout = forms.DynamicLayout()
            layout.DefaultSpacing = drawing.Size(4, 6)
            layout.AddRow(label)
            layout.Add(listing, yscale=True, xscale=True)
            layout.Add(dialog_button_row(ok, cancel), yscale=False)
            self.Content = layout

        def _selected(self):
            try:
                index = int(self._listing.SelectedIndex)
            except (TypeError, ValueError):
                return None
            if index < 0 or index >= len(paths):
                return None
            return paths[index]

        def _on_ok(self, sender, e):
            path = self._selected()
            if not path:
                return
            self.selected_path = path
            self.Close()

        def _on_cancel(self, sender, e):
            self.selected_path = None
            self.Close()

        def _on_double_click(self, sender, e):
            path = self._selected()
            if path:
                self.selected_path = path
                self.Close()

    dialog = RootLayerDialog()
    show_centered_dialog(dialog)
    return dialog.selected_path


def check_layer_paths(
    layer_paths: Sequence[str],
    *,
    checked: Sequence[str] = (),
    title: str,
    message: str,
) -> Optional[list]:
    """縮排的勾選清單，可捲動、可多選。取消回 None。TreeGridView 在 Rhino 9 會閃退，不使用。"""
    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore

    paths = [str(path) for path in layer_paths]
    before = set(checked)

    class CheckLayersDialog(forms.Dialog):
        def __init__(self):
            forms.Dialog.__init__(self)
            self.Title = title
            self.Padding = drawing.Padding(8)
            self.Resizable = True
            self.ClientSize = drawing.Size(340, 420)
            self.MinimumSize = drawing.Size(260, 240)
            self.chosen = None
            self._boxes = []

            label = forms.Label()
            label.Text = message
            rows = forms.DynamicLayout()
            rows.Padding = drawing.Padding(6)
            rows.DefaultSpacing = drawing.Size(0, 4)
            for path in paths:
                parts = path.split("::")
                box = forms.CheckBox()
                box.Text = parts[-1]
                box.ToolTip = path
                box.Checked = path in before
                self._boxes.append(box)
                holder = forms.Panel()
                holder.Padding = drawing.Padding(20 * (len(parts) - 1), 0, 0, 0)
                holder.Content = box
                rows.AddRow(holder)
            rows.Add(None, yscale=True)
            listing = forms.Scrollable()
            listing.Content = rows
            listing.ExpandContentWidth = True
            listing.ExpandContentHeight = False

            ok = forms.Button()
            ok.Text = "OK"
            cancel = forms.Button()
            cancel.Text = "Cancel"
            ok.Click += self._on_ok
            cancel.Click += self._on_cancel
            self.DefaultButton = ok
            self.AbortButton = cancel

            layout = forms.DynamicLayout()
            layout.DefaultSpacing = drawing.Size(4, 6)
            layout.AddRow(label)
            layout.Add(listing, yscale=True, xscale=True)
            layout.Add(dialog_button_row(ok, cancel), yscale=False)
            self.Content = layout

        def _on_ok(self, sender, e):
            self.chosen = [path for path, box in zip(paths, self._boxes) if box.Checked]
            self.Close()

        def _on_cancel(self, sender, e):
            self.chosen = None
            self.Close()

    dialog = CheckLayersDialog()
    show_centered_dialog(dialog)
    return dialog.chosen


def show_text_report(*, title: str, message: str, text: str, open_path: Optional[str] = None) -> None:
    """可捲動、可複製的唯讀清單。open_path 有給時多一個開啟紀錄檔的按鈕。"""
    import os

    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore

    class ReportDialog(forms.Dialog):
        def __init__(self):
            forms.Dialog.__init__(self)
            self.Title = title
            self.Padding = drawing.Padding(8)
            self.Resizable = True
            self.ClientSize = drawing.Size(620, 460)
            self.MinimumSize = drawing.Size(360, 260)

            label = forms.Label()
            label.Text = message
            label.Wrap = forms.WrapMode.Word
            area = forms.TextArea()
            area.ReadOnly = True
            area.Wrap = False
            area.Text = text
            open_log = forms.Button()
            open_log.Text = "Open Log"
            open_log.Enabled = bool(open_path)
            open_log.Click += self._on_open
            ok = forms.Button()
            ok.Text = "OK"
            ok.Click += self._on_ok
            self.DefaultButton = ok
            self.AbortButton = ok
            self._area = area
            self.Shown += self._on_shown

            layout = forms.DynamicLayout()
            layout.DefaultSpacing = drawing.Size(4, 6)
            layout.AddRow(label)
            layout.Add(area, yscale=True, xscale=True)
            layout.Add(dialog_button_row(open_log, ok), yscale=False)
            self.Content = layout

        def _on_shown(self, sender, e):
            self._area.ScrollToStart()  # 預設停在最後一行，會看不到排在前面的項目

        def _on_open(self, sender, e):
            try:
                os.startfile(open_path)
            except Exception as exc:
                print("Could not open the log: {}".format(exc))

        def _on_ok(self, sender, e):
            self.Close()

    show_centered_dialog(ReportDialog())


def _rhino_major() -> int:
    try:
        import Rhino  # type: ignore

        return int(Rhino.RhinoApp.Version.Major)
    except Exception:
        return 0


def pick_layer_path(
    layer_paths: Sequence[str],
    *,
    default_path: Optional[str] = None,
    title: str = "R2O Models",
    message: str = "Select the model layer (includes sublayers)",
) -> Optional[str]:
    """Rhino 9 用縮排 ListBox。Rhino 8 優先 Eto TreeGridView，失敗再改 ListBox。"""
    paths = [str(p) for p in layer_paths if p]
    if not paths:
        return None

    # TreeGridView 在 Rhino 9 選列時會閃退，例外接不到，所以不要先打開樹。
    if use_rhino9_runtime(_rhino_major()):
        try:
            return _pick_layer_rhino9(
                paths, default_path=default_path, title=title, message=message
            )
        except Exception:
            roots = list(top_level_layer_paths(paths)) or paths
            return _pick_layer_listbox(
                roots, default_path=top_level_of(default_path or ""), title=title, message=message
            )

    try:
        return _pick_layer_eto(paths, default_path=default_path, title=title, message=message)
    except Exception:
        return _pick_layer_listbox(
            paths, default_path=default_path, title=title, message=message
        )


def _pick_layer_eto(
    paths,
    *,
    default_path: Optional[str],
    title: str,
    message: str,
) -> Optional[str]:
    import Eto.Drawing as drawing  # type: ignore
    import Eto.Forms as forms  # type: ignore
    import Rhino.UI  # type: ignore

    class LayerTreeDialog(forms.Dialog):
        def __init__(self):
            forms.Dialog.__init__(self)
            self.Title = title
            self.Padding = drawing.Padding(8)
            self.Resizable = True
            self.ClientSize = drawing.Size(220, 260)
            self.MinimumSize = drawing.Size(200, 200)
            self.selected_path = None

            label = forms.Label()
            label.Text = message

            tree = forms.TreeGridView()
            tree.ShowHeader = False
            tree.AllowMultipleSelection = False
            col = forms.GridColumn()
            col.DataCell = forms.TextBoxCell(0)
            col.Editable = False
            col.Expand = True
            tree.Columns.Add(col)

            self._tree = tree
            root_items = forms.TreeGridItemCollection()
            nodes = {}

            for path in paths:
                parts = path.split("::")
                for depth in range(len(parts)):
                    full = "::".join(parts[: depth + 1])
                    if full in nodes:
                        continue
                    item = forms.TreeGridItem()
                    item.Values = [parts[depth], full]
                    item.Expanded = False
                    nodes[full] = item
                    if depth == 0:
                        root_items.Add(item)
                    else:
                        parent_full = "::".join(parts[:depth])
                        nodes[parent_full].Children.Add(item)

            tree.DataStore = root_items
            if default_path and default_path in nodes:
                parts = default_path.split("::")
                for depth in range(len(parts) - 1):
                    ancestor = "::".join(parts[: depth + 1])
                    if ancestor in nodes:
                        nodes[ancestor].Expanded = True
                try:
                    tree.SelectedItem = nodes[default_path]
                    self.selected_path = default_path
                except Exception:
                    pass

            tree.SelectedItemChanged += self._on_selection_changed
            tree.CellDoubleClick += self._on_double_click

            ok = forms.Button()
            ok.Text = "OK"
            cancel = forms.Button()
            cancel.Text = "Cancel"
            ok.Click += self._on_ok
            cancel.Click += self._on_cancel
            self.DefaultButton = ok
            self.AbortButton = cancel

            buttons = forms.DynamicLayout()
            buttons.DefaultSpacing = drawing.Size(8, 0)
            buttons.AddRow(None, ok, cancel)

            layout = forms.DynamicLayout()
            layout.DefaultSpacing = drawing.Size(4, 6)
            layout.AddRow(label)
            layout.Add(tree, yscale=True, xscale=True)
            layout.AddRow(buttons)
            self.Content = layout

        def _path_from_item(self, item):
            if item is None:
                return None
            try:
                values = item.Values
                if values is not None and len(values) >= 2 and values[1]:
                    return str(values[1])
            except Exception:
                pass
            return None

        def _current_path(self):
            try:
                return self._path_from_item(self._tree.SelectedItem)
            except Exception:
                return None

        def _on_selection_changed(self, sender, e):
            path = self._current_path()
            if path:
                self.selected_path = path

        def _on_ok(self, sender, e):
            path = self._current_path() or self.selected_path
            if not path:
                return
            self.selected_path = path
            self.Close()

        def _on_cancel(self, sender, e):
            self.selected_path = None
            self.Close()

        def _on_double_click(self, sender, e):
            path = None
            try:
                if e is not None and getattr(e, "Item", None) is not None:
                    path = self._path_from_item(e.Item)
            except Exception:
                path = None
            if not path:
                path = self._current_path() or self.selected_path
            if path:
                self.selected_path = path
                self.Close()

    dialog = LayerTreeDialog()
    parent = None
    try:
        parent = Rhino.UI.RhinoEtoApp.MainWindow
    except Exception:
        parent = None
    dialog.ShowModal(parent)
    return dialog.selected_path
