---

name: parkour-physics-guard

description: Enforces Godot 4 architecture, physics tick safety, state machine isolation, and headless verification for 3D parkour movement, physics-driven powers, and rigid-body interactions. Activate whenever creating, modifying, or debugging player controllers, abilities, parkour detectors, or physics tests.

---

# 3D Parkour, Powers & Physics Guardrails (Godot 4)

## 1. Physics & Frame Loop Discipline

- **Physics Tick Only:** All `velocity` mutations, gravity accumulation, external impulses, `move_and_slide()` calls, and physics space queries (`PhysicsDirectSpaceState3D`) MUST execute inside `_physics_process(delta)`. Never modify physics state inside `_process(delta)`.

- **Frame-Rate Independence:** Scale all accelerations, friction/damping, and spring/camera interpolations with `delta` (using exponential decay `1.0 - exp(-speed * delta)` for smooth damping rather than raw `lerp(a, b, weight)`).

- **CharacterBody3D vs. RigidBody3D:**

  - Never disable `move_and_slide()` collision layers blindly; manage layer/mask bits explicitly.

  - When applying forces/impulses from `CharacterBody3D` or powers onto `RigidBody3D` props, use `apply_impulse(impulse, position)` or `apply_central_impulse(impulse)`—never directly overwrite `linear_velocity` on active rigid bodies unless initializing a projectile.

  - Enable `continuous_cd` (Continuous Collision Detection) on high-speed physics projectiles, thrown props, or fast-moving ability hitboxes to prevent tunneling.

## 2. Parkour Detection & State Machine Architecture

- **No Boolean Spaghetti:** Do NOT add `is_wall_running`, `is_vaulting`, `is_sliding`, or `is_dashing` flags to the base player script. All movement modes MUST be isolated `Node` or `Resource` states managed by a Finite/Hierarchical State Machine (`StateMachine`).

- **Sweep/Ray Queries Over Area3D:** For high-speed wall-runs, ledge mantles, and vault checks, use `ShapeCast3D`, `RayCast3D`, or direct `PhysicsRayQueryParameters3D` / `PhysicsShapeQueryParameters3D` with explicit `collision_mask` bitmasks. Avoid `Area3D.body_entered` for fast traversal checks due to single-frame miss risk.

- **Surface Normal Validation:** Wall-run and ledge checks MUST validate surface angles using `get_wall_normal()` / hit normals via dot products against `Vector3.UP` (e.g., rejecting slopes too flat to wall-run or ceilings too steep to mantle).

- **Feel & Forgiveness:** Preserve input buffering (e.g., jump buffer `0.1s–0.15s`) and coyote time (`0.1s–0.15s`) inside state transition evaluators so parkour chains feel responsive.

## 3. Modular Powers & Ability System

- **Decoupled Components:** Each power (dash, shockwave, telekinesis, grapple, ground-slam) MUST live in its own self-contained `Node` or `Resource` component under an `AbilityManager`.

- **Shared Impulse/Modifier Interface:** Powers must interact with the player controller through a clean method or signal API (e.g., `player.apply_external_impulse(vec)`, `player.request_state_override("AirDash")`) rather than mutating internal state variables directly.

- **Cooldowns & Resource Costs:** Manage cooldowns via `SceneTreeTimer` or explicit `delta` countdowns inside the ability component, emitting `ability_started`, `ability_cooldown_updated`, and `ability_ready` signals for UI/VFX hooks.

## 4. GDScript / C# Code Standards

- **Strict Static Typing:** Always use explicit type annotations on variables, parameters, and return types (e.g., `var wall_normal: Vector3 = Vector3.ZERO`, `func calculate_launch_velocity() -> Vector3:`).

- **Safe Node References:** Cache child nodes with `@onready` or `@export` variables; avoid fragile hardcoded string paths like `get_node("../../../../Camera3D")`.

## 5. Mandatory Verification Workflow (After Every Edit)

Before concluding any task that touches scripts or scenes:

1. **Headless Parse Check:** Run `godot --headless --quit` via terminal to verify zero GDScript/C# compilation errors, missing UIDs, or broken `NodePath` references.

2. **Automated Physics/State Tests:** If a test suite (GdUnit4 or GUT) exists in `res://test/`, execute the relevant headless test command to confirm state transitions, velocity vectors, and cooldown assertions pass.

3. **Live MCP Inspection (When Available):** If the Godot Antigravity MCP server is connected and behavior requires tuning, inspect live node properties (`velocity`, `current_state`, raycast hit normals) rather than guessing values.

