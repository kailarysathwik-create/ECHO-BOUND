# ECHOBOUND — Controls & Combinational Controls Sheet

Press **`H`** (Keyboard) or **`Back/Share/Touchpad`** (Xbox / PS4 / PS5 Controller) to open this interactive sheet anytime in-game. Configure Controller Layout (`AUTO / XBOX / PS4`), Stick Sensitivity, Deadzone, Y-Invert, and Vibration inside **`Pause Menu (Esc / Start)`**.

## Basic Controls (Keyboard + Xbox + PS4 / PS5)

| Action | Keyboard / Mouse | Xbox Controller | PS4 / PS5 Controller |
|---|---|---|---|
| Walk / Jog (`4.6 m/s`) | `W / A / S / D` | Left Stick | Left Stick |
| **Sprint (`9.0 m/s`)** | `Hold Shift + WASD` | `Hold RT` or `L3` | `Hold R2` or `L3` |
| Free 360° Camera | Mouse Move / Arrows (`RMB` fallback) | Right Stick | Right Stick |
| Jump / Double-Jump / Mantle / Climb | `Space` | `A` | `Cross` |
| Power Slide | `C` | `B` | `Circle` |
| Air Dash / Side Dash | `F` (or fresh `Shift` tap in air) | `X` | `Square` |
| Interact (Kai's Den Terminal / Corkboard / Bunk / Workbench) | `G` (or `F` inside Den) | `X` | `Square` |
| Side Flip / Wall Leap | `Q / E` | `LB / RB` | `L1 / R1` |
| Focus Slow-Motion (`Front Cam`) | `V` | `LT` | `L2` |
| Strafe Lock-On | `Tab` | `R3` | `R3` |
| Emotes (`Wave..Dance`) | `1 - 5` | `Y` (cycle), `D-Pad L/R` | `Triangle` (cycle), `D-Pad L/R` |
| Advance Day/Night Time (`+2.5h`) | `T` | `D-Pad Up` | `D-Pad Up` |
| Controls Sheet / Respawn / Pause | `H` / `R` / `Esc` | `View` / `D-Pad Down` / `Menu` | `Share/Touchpad` / `D-Pad Down` / `Options` |

## Combinational Controls & Health Impact

| Combo | Resulting Move & Effect |
|---|---|
| `Hold Sprint + Move` | Full-speed Sprint + wind speed-line streaks |
| `Sprint + Jump` (low barrier `< 1.3m`) | Auto Hurdle / Side Vault |
| `Sprint + Slide` | Low Power Slide (`0.9m` collider clearance under barriers) |
| `Jump` near Ledge (`1.0m - 2.55m`) | Rooftop Mantle (`mantle`) |
| `Tall Wall + Move + Jump` | Vertical Wall Climb (`wall_climb`) -> Auto-Mantle at top |
| `Wall Climb + Jump` | **Wall Leap Back** *(Bullet-Time Slow-Mo + Front Camera Arc)* |
| `Sprint + Jump` onto Side Wall | Wall Run (`wall_run` / `wall_run_left`) |
| `Wall Run + Jump / Dodge` | **Wall Leap Across / Wall Kick** *(Bullet-Time Slow-Mo + Front Cam)* |
| `Airborne + Jump` | **Double-Jump Flip** (`corkscrew` / `antigrav_flip` — *Slow-Mo Front Cam!*) |
| `Airborne + Dodge L/R` | **Side Flip** *(Bullet-Time Slow-Mo + Front Cam)* |
| `Airborne + Back + Jump` | **Back Flip** *(Bullet-Time Slow-Mo + Front Cam)* |
| `Airborne + Dash (+ L/R)` | **Air Dash / Lateral Dash** |
| `Drop > 12.5 m/s` Landing | **Impact Roll Landing** + Cyan Shockwave Ring |
| `Drop > 17.0 m/s` Hard Fall | **Fall Impact Health Damage** + Red Flash (`50%` less damage if Rolling/Sliding; passive heal after `4.5s`) |
