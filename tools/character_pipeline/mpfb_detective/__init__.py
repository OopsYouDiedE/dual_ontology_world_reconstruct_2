"""Detective build modules, also packaged as a Blender extension (MPFB sidebar panel, `ui.py`).

Scripts import the modules directly (`from mpfb_detective import anime_eyes`); Blender calls
`register()` when the extension is enabled (install with `install_mpfb_toolkit.py`).
"""


def register():
    from . import ui
    ui.register()


def unregister():
    from . import ui
    ui.unregister()
