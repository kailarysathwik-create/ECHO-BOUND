"""Deterministic Sculta 0.4.7 asset pipeline for ECHOBOUND pure cel-shaded low-poly models.

Generates watertight (WT=ok, NM=0), LSCM UV-unwrapped, vertex-colored (COLOR_0)
GLB assets into EchoBoundGame/assets/ and renders preview sheets to scratch.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

ROOT = Path(r"S:\ECHO BOUND")
NODE_EXE = Path(r"C:\Program Files\nodejs\node.exe")
SCULTA_CLI = ROOT / "Tools" / "mcp" / "node_modules" / "sculta-3d" / "bin" / "sculta.mjs"
ASSETS = ROOT / "EchoBoundGame" / "assets"
VALIDATOR = ROOT / "Tools" / "asset_factory" / "validate_glb.py"
PYTHON_EXE = ROOT / ".venv" / "Scripts" / "python.exe"
PREVIEW_DIR = ROOT / "Models" / "sculta_previews"

SCULTA_SPECS: dict[str, tuple[Path, str]] = {
    "cyber_sedan": (
        ASSETS / "vehicles" / "cyber_sedan.glb",
        """
# 4.2m long (X), 1.9m wide (Y), 1.32m tall (Z) sleek cel-shaded low-poly cyber sedan
# Exported with --scene. Sculta is Z-up; glTF export converts to Y-up automatically.
_wheel = cyl(0.36, 0.28, segs=10, axis=y) | smooth(angle=25)
_hub = cyl(0.18, 0.30, segs=8, axis=y)

chassis = box(4.15, 1.84, 0.62, at=(0, 0, 0.56))
  | bevel(top_rim, 0.14, segs=1)
  | cut(cyl(0.44, 0.52, segs=10, axis=y), at=[(1.32, 0.78, 0.36), (1.32, -0.78, 0.36), (-1.32, 0.78, 0.36), (-1.32, -0.78, 0.36)])
  | vcolor(color=(0.90, 0.93, 0.98), sun=(0.4, 0.7, 0.8), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_VehicleBody", color=(0.88, 0.92, 0.96), roughness=0.45)

canopy = loft([
    (0.84, [(-1.35, -0.76), (1.05, -0.76), (1.05, 0.76), (-1.35, 0.76)]),
    (1.28, [(-0.88, -0.62), (0.38, -0.62), (0.38, 0.62), (-0.88, 0.62)])
  ])
  | bevel(top_rim, 0.08, segs=1)
  | vcolor(color=(0.14, 0.20, 0.34), sun=(0.3, 0.6, 0.9), ambient=0.48, steps=3, ao=0.25)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_VehicleGlass", color=(0.14, 0.20, 0.34), metallic=0.25, roughness=0.18)

wheels = union([_wheel | move(1.32, 0.78, 0.36), _wheel | move(1.32, -0.78, 0.36), _wheel | move(-1.32, 0.78, 0.36), _wheel | move(-1.32, -0.78, 0.36)])
  | vcolor(color=(0.12, 0.14, 0.18), ambient=0.55, steps=2, ao=0.3)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_VehicleTire", color=(0.12, 0.14, 0.18), roughness=0.8)

headlight = box(0.14, 1.48, 0.14, at=(2.05, 0, 0.54))
  | vcolor(color=(0.75, 0.97, 1.0))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Head", color=(0.75, 0.97, 1.0), emissive=(0.45, 0.95, 1.0))

taillight = box(0.14, 1.52, 0.14, at=(-2.05, 0, 0.58))
  | vcolor(color=(1.0, 0.22, 0.24))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Tail", color=(1.0, 0.22, 0.24), emissive=(1.0, 0.18, 0.20))
""",
    ),
    "maglev_train": (
        ASSETS / "vehicles" / "maglev_train.glb",
        """
# 9.6m streamlined Maglev Express coach along Y axis (coupled 2-car express in Godot)
body = loft([
    (0.00, [(-1.32, -4.1), (1.32, -4.1), (1.32, 4.1), (-1.32, 4.1)]),
    (0.88, [(-1.42, -4.8), (1.42, -4.8), (1.42, 4.8), (-1.42, 4.8)]),
    (2.15, [(-1.18, -3.7), (1.18, -3.7), (1.18, 3.7), (-1.18, 3.7)])
  ])
  | bevel(top_rim, 0.16, segs=1)
  | vcolor(color=(0.90, 0.94, 0.98), sun=(0.5, 0.4, 0.8), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_TrainBody", color=(0.90, 0.94, 0.98), roughness=0.38)

windows = box(2.68, 6.8, 0.56, at=(0, 0, 1.48))
  | vcolor(color=(0.12, 0.18, 0.30), ambient=0.6, steps=2)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_TrainGlass", color=(0.12, 0.18, 0.30), roughness=0.18)

stripe = box(2.90, 9.2, 0.24, at=(0, 0, 0.92))
  | vcolor(color=(0.14, 0.92, 1.0))
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_Emissive_TrainTrim", color=(0.14, 0.92, 1.0), emissive=(0.14, 0.92, 1.0))
""",
    ),
    "street_lamp": (
        ASSETS / "city" / "street_lamp.glb",
        """
# 6.2m stylized twin-arm avenue streetlamp (symmetrical & floor centered at Z=0)
pole = cyl(0.24, 0.55, segs=8, z0=0)
  | add(cyl(0.13, 5.75, segs=8, z0=0.45))
  | add(box(3.1, 0.22, 0.22, at=(0.0, 0, 5.95)))
  | bevel(sharp, 0.03, segs=1)
  | vcolor(color=(0.24, 0.28, 0.38), sun=(0.5, 0.5, 0.7), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_LampPole", color=(0.24, 0.28, 0.38), metallic=0.6, roughness=0.45)

head_glow = union([box(0.68, 0.34, 0.14, at=(-1.18, 0, 5.82)), box(0.68, 0.34, 0.14, at=(1.18, 0, 5.82))])
  | vcolor(color=(0.98, 0.90, 0.68))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Lamp", color=(0.98, 0.90, 0.68), emissive=(1.0, 0.88, 0.62))
""",
    ),
    "cyber_kiosk": (
        ASSETS / "city" / "cyber_kiosk.glb",
        """
# 2.8m stylized low-poly city holo-terminal kiosk (floor at Z=0)
kiosk_frame = box(2.1, 0.95, 0.35, z0=0)
  | add(box(1.9, 0.55, 2.35, z0=0.25) | bevel(vertical, 0.12, segs=1))
  | add(box(2.25, 0.85, 0.24, at=(0, -0.05, 2.66)))
  | vcolor(color=(0.20, 0.25, 0.34), sun=(0.4, 0.6, 0.7), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_KioskBody", color=(0.20, 0.25, 0.34), roughness=0.5)

screen = box(1.52, 0.62, 1.58, at=(0, 0, 1.52))
  | vcolor(color=(0.12, 0.92, 1.0))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Screen", color=(0.12, 0.92, 1.0), emissive=(0.12, 0.92, 1.0))
""",
    ),
    "rooftop_turbine": (
        ASSETS / "city" / "rooftop_turbine.glb",
        """
# 2.4m rooftop vent turbine + comms relay dome (floor at Z=0)
housing = box(2.4, 2.4, 0.36, z0=0)
  | add(cyl(0.95, 1.35, segs=8, z0=0.32))
  | cut(cyl(0.70, 0.45, segs=8, z0=1.28))
  | vcolor(color=(0.56, 0.60, 0.68), sun=(0.5, 0.5, 0.8), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_RooftopMetal", color=(0.56, 0.60, 0.68), metallic=0.4, roughness=0.5)

rotor = cyl(0.22, 0.38, segs=8, z0=1.25)
  | add([box(1.25, 0.14, 0.08, at=(0, 0, 1.44)) | rot(0, 0, i * 60) for i in range(3)])
  | vcolor(color=(0.24, 0.28, 0.36), ambient=0.5, steps=2)
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Rotor", color=(0.24, 0.28, 0.36), metallic=0.6, roughness=0.4)
""",
    ),
    "perimeter_pylon": (
        ASSETS / "city" / "perimeter_pylon.glb",
        """
# 6.2m Helios Quarantine Perimeter Barrier Pylon (floor at Z=0)
pylon = loft([
    (0.0, [(-0.85, -0.85), (0.85, -0.85), (0.85, 0.85), (-0.85, 0.85)]),
    (5.8, [(-0.42, -0.42), (0.42, -0.42), (0.42, 0.42), (-0.42, 0.42)])
  ])
  | bevel(vertical, 0.08, segs=1)
  | vcolor(color=(0.20, 0.23, 0.30), sun=(0.5, 0.5, 0.7), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_PylonFrame", color=(0.20, 0.23, 0.30), roughness=0.5)

beacon = box(0.96, 0.96, 0.42, at=(0, 0, 5.98))
  | vcolor(color=(1.0, 0.34, 0.22))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Pylon", color=(1.0, 0.34, 0.22), emissive=(1.0, 0.34, 0.22))
""",
    ),
    "courier_pack": (
        ASSETS / "characters" / "courier_pack.glb",
        """
# Sleek stylized courier cyber-backpack (grounded at Z=0, >=0.22m min extent)
pack = box(0.36, 0.22, 0.48, z0=0.0)
  | bevel(all, 0.04, segs=1)
  | vcolor(color=(0.14, 0.17, 0.24), sun=(0.4, 0.5, 0.8), ambient=0.48, steps=3, ao=0.3)
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_PackShell", color=(0.14, 0.17, 0.24), roughness=0.45)

core_strip = box(0.18, 0.05, 0.28, at=(0, 0.08, 0.24))
  | vcolor(color=(0.18, 0.94, 1.0))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_Pack", color=(0.18, 0.94, 1.0), emissive=(0.18, 0.94, 1.0))
""",
    ),
    "facility_bot": (
        ASSETS / "characters" / "facility_bot.glb",
        """
# Pure Sculta stylized low-poly Helios Lab Sentinel Bot (1.6m tall, floor at Z=0, centered)
base_ped = cyl(0.34, 0.14, segs=8, z0=0.0)
  | add(cyl(0.10, 0.72, segs=8, z0=0.10))
  | add(loft([
      (0.75, [(-0.28, -0.22), (0.28, -0.22), (0.28, 0.22), (-0.28, 0.22)]),
      (1.38, [(-0.38, -0.28), (0.38, -0.28), (0.38, 0.28), (-0.38, 0.28)])
    ]))
  | add(icosphere(0.24, subdiv=1) | move(0, 0, 1.56))
  | bevel(sharp, 0.025, segs=1)
  | vcolor(color=(0.86, 0.90, 0.96), sun=(0.5, 0.6, 0.8), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_BotShell", color=(0.86, 0.90, 0.96), roughness=0.35)

visor_eye = box(0.32, 0.14, 0.10, at=(0, -0.19, 1.56))
  | vcolor(color=(0.18, 0.96, 1.0))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_BotEye", color=(0.18, 0.96, 1.0), emissive=(0.18, 0.96, 1.0))
""",
    ),
    "echo_core": (
        ASSETS / "facility" / "echo_core.glb",
        """
# Phase E Sector-07 Echo Core Reactor Assembly (5.8m tall, floor at Z=0)
pedestal = cyl(2.6, 0.55, segs=12, z0=0.0)
  | add(cyl(1.8, 0.45, segs=12, z0=5.35))
  | add([box(0.55, 0.75, 5.4, at=(0, 0, 2.75)) | move(2.15, 0, 0) | rot(0, 0, i * 90) for i in range(4)])
  | vcolor(color=(0.18, 0.22, 0.30), sun=(0.5, 0.4, 0.8), ambient=0.45, steps=3, ao=0.35)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_ReactorFrame", color=(0.18, 0.22, 0.30), metallic=0.65, roughness=0.38)

outer_ring = torus(1.95, 0.16, segs=24, rings=8)
  | rot(24, 15, 0)
  | move(0, 0, 2.95)
  | vcolor(color=(0.76, 0.84, 0.94), ambient=0.5, steps=3)
  | unwrap(angle=45, margin=0.015)
  | flat()
  | mat("M_ReactorRing", color=(0.76, 0.84, 0.94), metallic=0.75, roughness=0.25)

core_orb = icosphere(1.05, subdiv=1)
  | move(0, 0, 2.95)
  | vcolor(color=(0.24, 0.96, 1.0))
  | unwrap(angle=45, margin=0.02)
  | flat()
  | mat("M_Emissive_EchoCore", color=(0.24, 0.96, 1.0), emissive=(0.24, 0.96, 1.0))
""",
    ),
}


def build_all() -> int:
    """Build, render preview PNGs, and validate every Sculta asset strictly."""
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    for name, (glb_path, script) in SCULTA_SPECS.items():
        glb_path.parent.mkdir(parents=True, exist_ok=True)
        png_path = PREVIEW_DIR / f"{name}.png"
        cmd = [
            str(NODE_EXE),
            str(SCULTA_CLI),
            "eval",
            "--strict",
            "--scene",
            "--out",
            str(glb_path),
            "--render",
            str(png_path),
        ]
        res = subprocess.run(cmd, input=script, text=True, capture_output=True)
        if res.returncode != 0:
            print(f"[FAIL] Sculta build failed for {name}:\n{res.stdout}\n{res.stderr}", file=sys.stderr)
            return 1
        first_line = res.stdout.strip().splitlines()[0] if res.stdout.strip() else "OK"
        print(f"[SCULTA] {name}: {first_line}")

        val_res = subprocess.run(
            [str(PYTHON_EXE), str(VALIDATOR), str(glb_path), "--max-tris", "15000"],
            text=True,
            capture_output=True,
        )
        if val_res.returncode != 0:
            print(f"[FAIL] validate_glb failed for {name}:\n{val_res.stdout}\n{val_res.stderr}", file=sys.stderr)
            return 1
        print(f"[VALID] {glb_path.name} passed validate_glb.py")
    return 0


if __name__ == "__main__":
    raise SystemExit(build_all())
