"""Set up the disk image without launching Finder or accessing user settings."""
import sys
from pathlib import Path

from ds_store import DSStore

folder, app = sys.argv[1:]
with DSStore.open(str(Path(folder) / ".DS_Store"), "w+") as store:
    root = store["."]
    root["vSrn"] = ("long", 1)
    root["vstl"] = ("type", b"icnv")
    root["bwsp"] = {
        "ShowSidebar": False,
        "ShowToolbar": False,
        "ShowTabView": False,
        "ShowPathbar": False,
        "ShowStatusBar": False,
        "WindowBounds": "{{240, 190}, {540, 270}}",
    }
    root["icvp"] = {
        "viewOptionsVersion": 1,
        "backgroundType": 0,
        "arrangeBy": "none",
        "iconSize": 112.0,
        "textSize": 14.0,
        "showItemInfo": False,
        "showIconPreview": False,
        "labelOnBottom": True,
        "scrollPositionX": 0.0,
        "scrollPositionY": 0.0,
    }
    store[app]["Iloc"] = (144, 120)
    store["Applications"]["Iloc"] = (396, 120)
