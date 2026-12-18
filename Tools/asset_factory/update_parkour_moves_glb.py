"""Append missing parkour and emote animation clips from Parkour_move_set HTML JSON into parkour_moves.glb."""

from __future__ import annotations

import argparse
import json
import math
import shutil
import struct
from pathlib import Path

import pygltflib

ROTATED_BONE_INDICES = [1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 14, 15, 17, 18, 19]
HIPS_NODE_INDEX = 1


def _normalize_quat(q: list[float]) -> tuple[float, float, float, float]:
    x, y, z, w = float(q[0]), float(q[1]), float(q[2]), float(q[3])
    mag = math.sqrt(x * x + y * y + z * z + w * w)
    if mag <= 1e-8:
        return (0.0, 0.0, 0.0, 1.0)
    inv = 1.0 / mag
    return (x * inv, y * inv, z * inv, w * inv)


def _append_accessor(
    gltf: pygltflib.GLTF2,
    blob: bytearray,
    raw_bytes: bytes,
    acc_type: str,
    count: int,
    min_vals: list[float] | None = None,
    max_vals: list[float] | None = None,
) -> int:
    while len(blob) % 4 != 0:
        blob.append(0)
    offset = len(blob)
    blob.extend(raw_bytes)

    bv_index = len(gltf.bufferViews)
    gltf.bufferViews.append(
        pygltflib.BufferView(
            buffer=0,
            byteOffset=offset,
            byteLength=len(raw_bytes),
        )
    )

    acc_index = len(gltf.accessors)
    acc = pygltflib.Accessor(
        bufferView=bv_index,
        byteOffset=0,
        componentType=pygltflib.FLOAT,
        count=count,
        type=acc_type,
        min=min_vals,
        max=max_vals,
    )
    gltf.accessors.append(acc)
    return acc_index


def append_clips(
    src_glb: Path,
    dataset_json: Path,
    out_glb: Path,
    archive_glb: Path | None = None,
) -> list[str]:
    """Append any missing clips from dataset_json into src_glb and write out_glb."""
    dataset = json.loads(dataset_json.read_text(encoding="utf-8"))
    clips: dict = dataset["clips"]

    gltf = pygltflib.GLTF2().load(str(src_glb))
    blob = bytearray(gltf.binary_blob() or b"")
    existing = {anim.name for anim in gltf.animations}
    added: list[str] = []

    for clip_name, clip in clips.items():
        if clip_name in existing:
            continue

        heights: list[float] = clip["h"]
        quats: list[list[list[float]]] = clip["q"]
        dur = float(clip["dur"])
        n_frames = len(heights)
        if n_frames < 2 or len(quats) != n_frames:
            raise ValueError(f"Invalid frame count in clip {clip_name}: h={len(heights)} q={len(quats)}")

        times = [float(i) * dur / float(n_frames - 1) for i in range(n_frames)]
        time_bytes = struct.pack(f"<{n_frames}f", *times)
        time_acc = _append_accessor(
            gltf,
            blob,
            time_bytes,
            pygltflib.SCALAR,
            n_frames,
            min_vals=[float(times[0])],
            max_vals=[float(times[-1])],
        )

        samplers: list[pygltflib.AnimationSampler] = []
        channels: list[pygltflib.AnimationChannel] = []

        for node_idx in ROTATED_BONE_INDICES:
            q_flat: list[float] = []
            for fi in range(n_frames):
                qx, qy, qz, qw = _normalize_quat(quats[fi][node_idx])
                q_flat.extend((qx, qy, qz, qw))
            rot_bytes = struct.pack(f"<{n_frames * 4}f", *q_flat)
            rot_acc = _append_accessor(gltf, blob, rot_bytes, pygltflib.VEC4, n_frames)
            sampler_idx = len(samplers)
            samplers.append(
                pygltflib.AnimationSampler(
                    input=time_acc,
                    output=rot_acc,
                    interpolation="LINEAR",
                )
            )
            channels.append(
                pygltflib.AnimationChannel(
                    sampler=sampler_idx,
                    target=pygltflib.AnimationChannelTarget(node=node_idx, path="rotation"),
                )
            )

        h_flat: list[float] = []
        for fi in range(n_frames):
            h_flat.extend((0.0, float(heights[fi]), 0.0))
        tr_bytes = struct.pack(f"<{n_frames * 3}f", *h_flat)
        tr_acc = _append_accessor(gltf, blob, tr_bytes, pygltflib.VEC3, n_frames)
        tr_sampler_idx = len(samplers)
        samplers.append(
            pygltflib.AnimationSampler(
                input=time_acc,
                output=tr_acc,
                interpolation="LINEAR",
            )
        )
        channels.append(
            pygltflib.AnimationChannel(
                sampler=tr_sampler_idx,
                target=pygltflib.AnimationChannelTarget(node=HIPS_NODE_INDEX, path="translation"),
            )
        )

        gltf.animations.append(
            pygltflib.Animation(name=clip_name, channels=channels, samplers=samplers)
        )
        added.append(clip_name)

    while len(blob) % 4 != 0:
        blob.append(0)
    gltf.buffers[0].byteLength = len(blob)
    gltf.set_binary_blob(bytes(blob))

    out_glb.parent.mkdir(parents=True, exist_ok=True)
    gltf.save(str(out_glb))
    if archive_glb is not None and archive_glb.resolve() != out_glb.resolve():
        archive_glb.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(out_glb, archive_glb)
    return added


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--src",
        type=Path,
        default=Path(r"S:\ECHO BOUND\Models\characters\sources\parkour_moves_28_orig.glb"),
    )
    parser.add_argument(
        "--dataset",
        type=Path,
        default=Path(
            r"C:\Users\GOPI GUNDLAPLLI\.gemini\antigravity\brain\2bdd3b49-6e40-4f90-ab6c-d04d077d61ca\scratch\parkour_moves_dataset.json"
        ),
    )
    parser.add_argument(
        "--out",
        type=Path,
        default=Path(r"S:\ECHO BOUND\EchoBoundGame\entities\player\parkour_moves.glb"),
    )
    parser.add_argument(
        "--archive",
        type=Path,
        default=Path(r"S:\ECHO BOUND\Models\characters\sources\parkour_moves.glb"),
    )
    args = parser.parse_args()

    added = append_clips(args.src, args.dataset, args.out, args.archive)
    check = pygltflib.GLTF2().load(str(args.out))
    print(f"ADDED_CLIPS ({len(added)}): {added}")
    print(f"TOTAL_GLB_ANIMS: {len(check.animations)}")


if __name__ == "__main__":
    main()
