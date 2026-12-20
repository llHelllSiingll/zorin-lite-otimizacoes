#!/usr/bin/env python3
"""
Organizador Automático Leve de Janelas para XFCE (X11 / xfwm4)
- Abre qualquer janela normal de aplicativo automaticamente maximizada (tela cheia).
- Quando houver 2 ou mais janelas em tamanho menor (não maximizadas) na área de
  trabalho atual, reorganiza automaticamente lado a lado respeitando o painel.
- Nunca briga com o mouse enquanto o usuário arrasta janelas para as bordas/cantos.
"""

import os
import signal
import sys

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
gi.require_version("Wnck", "3.0")
from gi.repository import Gdk, GLib, Gtk, Wnck

# Classes de janelas utilitárias/pequenas que NÃO devem ser maximizadas nem reorganizadas
IGNORED_CLASSES = {
    "xfce4-appfinder",
    "xfce4-notifyd",
    "xfce4-panel",
    "xfdesktop",
    "wrapper-2.0",
    "polkit-mate-authentication-agent-1",
    "polkit-gnome-authentication-agent-1",
    "nm-connection-editor",
    "pavucontrol",
    "blueman-manager",
    "galculator",
    "gnome-calculator",
    "zenity",
    "yad",
    "pinentry-gtk-2",
    "pinentry-gnome3",
    "xfrun4",
    "whiskermenu",
    "plank",
    "conky",
    "onboard",
}

GAP = 4  # Espaçamento discreto em pixels ao organizar lado a lado


class WindowOrganizer:
    def __init__(self):
        self.screen = Wnck.Screen.get_default()
        self.known_xids = set()
        self.tile_timer_id = None
        self.internal_action = False

        self.screen.force_update()
        # Registra janelas já abertas antes do daemon iniciar (não mexe nelas imediatamente)
        for win in self.screen.get_windows():
            self.known_xids.add(win.get_xid())
            self._hook_window(win)

        self.screen.connect("window-opened", self.on_window_opened)
        self.screen.connect("window-closed", self.on_window_closed)

    def _is_manageable(self, win):
        if win is None:
            return False
        try:
            if win.get_window_type() != Wnck.WindowType.NORMAL:
                return False
            if win.is_skip_tasklist() or win.is_skip_pager():
                return False
            if win.get_transient() is not None:
                return False

            cls_group = (win.get_class_group_name() or "").lower()
            cls_inst = (win.get_class_instance_name() or "").lower()
            if cls_group in IGNORED_CLASSES or cls_inst in IGNORED_CLASSES:
                return False

            actions = win.get_actions()
            can_max = bool(
                actions & Wnck.WindowActions.MAXIMIZE
                or (
                    actions & Wnck.WindowActions.MAXIMIZE_HORIZONTALLY
                    and actions & Wnck.WindowActions.MAXIMIZE_VERTICALLY
                )
            )
            if not can_max:
                return False
            return True
        except Exception:
            return False

    def _is_pointer_button_pressed(self):
        try:
            display = Gdk.Display.get_default()
            if not display:
                return False
            seat = display.get_default_seat()
            if not seat:
                return False
            pointer = seat.get_pointer()
            if not pointer:
                return False
            root = Gdk.get_default_root_window()
            if not root:
                return False
            _, _, _, state = root.get_device_position(pointer)
            return bool(state & (Gdk.ModifierType.BUTTON1_MASK | Gdk.ModifierType.BUTTON3_MASK))
        except Exception:
            return False

    def _hook_window(self, win):
        win.connect("state-changed", self.on_state_changed)

    def on_window_opened(self, _screen, win):
        xid = win.get_xid()
        if xid in self.known_xids:
            return
        self.known_xids.add(xid)
        self._hook_window(win)
        # Pequeno atraso para a janela finalizar hints/tipo antes de maximizar
        GLib.timeout_add(140, self._maximize_new_window, win)

    def on_window_closed(self, _screen, win):
        self.known_xids.discard(win.get_xid())

    def _maximize_new_window(self, win):
        if not self._is_manageable(win):
            return False
        if win.is_minimized() or win.is_fullscreen() or win.is_maximized():
            return False
        # Se a janela já abriu encaixada na metade da tela, respeita
        if win.is_maximized_vertically() or win.is_maximized_horizontally():
            return False

        self.internal_action = True
        try:
            win.maximize()
        finally:
            GLib.timeout_add(200, self._clear_internal_flag)
        return False

    def _clear_internal_flag(self):
        self.internal_action = False
        return False

    def on_state_changed(self, win, changed_mask, new_state):
        if self.internal_action:
            return
        if not self._is_manageable(win):
            return

        # Dispara organização apenas quando uma janela deixa de estar maximizada (fica menor)
        max_bits = (
            Wnck.WindowState.MAXIMIZED_HORIZONTALLY
            | Wnck.WindowState.MAXIMIZED_VERTICALLY
        )
        if not (changed_mask & max_bits):
            return
        if new_state & (Wnck.WindowState.MINIMIZED | Wnck.WindowState.FULLSCREEN):
            return

        # Se ficou completamente solta (nem maximizada total nem colada em meia-tela pelo usuário)
        is_horiz = bool(new_state & Wnck.WindowState.MAXIMIZED_HORIZONTALLY)
        is_vert = bool(new_state & Wnck.WindowState.MAXIMIZED_VERTICALLY)
        if not is_horiz and not is_vert:
            self._schedule_tile(retries=0)

    def _schedule_tile(self, retries=0):
        if self.tile_timer_id is not None:
            GLib.source_remove(self.tile_timer_id)
        self.tile_timer_id = GLib.timeout_add(220, self._try_tile_floating, retries)

    def _get_workarea_for_window(self, win):
        display = Gdk.Display.get_default()
        if display:
            try:
                gx, gy, gw, gh = win.get_geometry()
                cx = gx + max(gw // 2, 1)
                cy = gy + max(gh // 2, 1)
                mon = display.get_monitor_at_point(cx, cy) or display.get_primary_monitor() or display.get_monitor(0)
                if mon:
                    wa = mon.get_workarea()
                    return wa.x, wa.y, wa.width, wa.height
            except Exception:
                pass
        return 0, 0, self.screen.get_width(), self.screen.get_height()

    def _try_tile_floating(self, retries):
        self.tile_timer_id = None

        # Se o usuário ainda está segurando o mouse (arrastando para o canto), aguarda soltar
        if self._is_pointer_button_pressed():
            if retries < 40:
                self._schedule_tile(retries=retries + 1)
            return False

        ws = self.screen.get_active_workspace()
        if ws is None:
            return False

        # Seleciona janelas normais visíveis e em tamanho menor (não maximizadas, não minimizadas)
        floating = []
        for w in self.screen.get_windows_stacked():
            if not self._is_manageable(w):
                continue
            if not w.is_on_workspace(ws):
                continue
            if w.is_minimized() or w.is_shaded() or w.is_fullscreen():
                continue
            if w.is_maximized():
                continue
            # Se o usuário encaixou manualmente na lateral (tile_on_move do xfwm4), respeita!
            if w.is_maximized_vertically() or w.is_maximized_horizontally():
                continue
            floating.append(w)

        if len(floating) < 2:
            return False

        # Mantém ordem mais recente primeiro (janelas no topo da pilha ficam em destaque)
        floating.reverse()
        target_windows = floating[:4]
        wx, wy, ww, wh = self._get_workarea_for_window(target_windows[0])

        rects = []
        count = len(target_windows)
        if count == 2:
            half_w = (ww - 3 * GAP) // 2
            rects = [
                (wx + GAP, wy + GAP, half_w, wh - 2 * GAP),
                (wx + 2 * GAP + half_w, wy + GAP, ww - 3 * GAP - half_w, wh - 2 * GAP),
            ]
        elif count == 3:
            half_w = (ww - 3 * GAP) // 2
            half_h = (wh - 3 * GAP) // 2
            rects = [
                (wx + GAP, wy + GAP, half_w, wh - 2 * GAP),
                (wx + 2 * GAP + half_w, wy + GAP, ww - 3 * GAP - half_w, half_h),
                (wx + 2 * GAP + half_w, wy + 2 * GAP + half_h, ww - 3 * GAP - half_w, wh - 3 * GAP - half_h),
            ]
        else:
            half_w = (ww - 3 * GAP) // 2
            half_h = (wh - 3 * GAP) // 2
            rects = [
                (wx + GAP, wy + GAP, half_w, half_h),
                (wx + 2 * GAP + half_w, wy + GAP, ww - 3 * GAP - half_w, half_h),
                (wx + GAP, wy + 2 * GAP + half_h, half_w, wh - 3 * GAP - half_h),
                (wx + 2 * GAP + half_w, wy + 2 * GAP + half_h, ww - 3 * GAP - half_w, wh - 3 * GAP - half_h),
            ]

        mask = (
            Wnck.WindowMoveResizeMask.X
            | Wnck.WindowMoveResizeMask.Y
            | Wnck.WindowMoveResizeMask.WIDTH
            | Wnck.WindowMoveResizeMask.HEIGHT
        )

        self.internal_action = True
        try:
            for w, (x, y, width, height) in zip(target_windows, rects):
                w.set_geometry(Wnck.WindowGravity.NORTHWEST, mask, x, y, width, height)
        finally:
            GLib.timeout_add(250, self._clear_internal_flag)

        return False


def main():
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    signal.signal(signal.SIGTERM, signal.SIG_DFL)
    Gtk.init(sys.argv)
    WindowOrganizer()
    Gtk.main()


if __name__ == "__main__":
    main()
