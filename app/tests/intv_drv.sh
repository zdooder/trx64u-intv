# shellcheck shell=bash
# The driver table the native builds of the Intellivision app need. cores/intv/app/lib/intv_regs.h
# names the registers through drvtab.h, which the app's build makes from the core's TOML A and the
# base blocks its TOML B names (tools/app_build.py merge_a). Sourced with ROOT set.
#   intv_drv_dir DIR   makes DIR/drv/drvtab.h of the intv app.
intv_drv_dir() {
  python3 - "$ROOT" "$1" <<'PY' || return 1
import os, sys
root, out = sys.argv[1:]
sys.path.insert(0, os.path.join(root, "tools"))
import app_build, descrec
app = os.path.join(root, "cores", "intv", "app")
sdk = descrec.toml_loads(open(os.path.join(app, "sdk.toml")).read())["app"]
base = os.path.join(root, "coreapp", "gateware", sdk.get("base_toml_a", "shared.toml"))
app_build.merge_a({"toml-a": os.path.join(app, "gateware.toml"), "toml-b": os.path.join(app, "sdk.toml"),
                   "base-toml-a": base},
                  list(sdk["base_blocks"]), [os.path.join(root, "app", "sdkpkg", "maps")], out)
PY
}