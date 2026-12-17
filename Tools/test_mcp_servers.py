"""Live stdio MCP verification harness for ECHOBOUND Studio.

Uses the official Python MCP SDK (`mcp`) to spawn the configured stdio MCP
servers, verify JSON-RPC initialize + tools/list handshakes, and run harmless
read-only probe operations.
"""
import asyncio
import json
import os
import socket
import sys
import traceback
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client


def format_exc(exc: BaseException) -> str:
    return "".join(traceback.format_exception(type(exc), exc, exc.__traceback__))


PROJECT_ROOT = Path(__file__).resolve().parent.parent
WORKSPACE_MCP_CFG = PROJECT_ROOT / ".agents" / "mcp_config.json"
PLUGIN_MCP_CFG = PROJECT_ROOT / ".agents" / "plugins" / "echobound-studio" / "mcp_config.json"
GLOBAL_MCP_CFG = Path.home() / ".gemini" / "config" / "mcp_config.json"
GODOT_PROJECT = PROJECT_ROOT / "EchoBoundGame"


def check_port(host: str, port: int, timeout: float = 0.75) -> bool:
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return True
    except OSError:
        return False


async def verify_godot_mcp(cfg_path: Path) -> dict:
    data = json.loads(cfg_path.read_text(encoding="utf-8"))
    srv = data["mcpServers"]["godot"]
    env = dict(os.environ)
    env.update(srv.get("env", {}))
    params = StdioServerParameters(command=srv["command"], args=srv["args"], env=env)

    result = {
        "name": "godot",
        "config": str(cfg_path),
        "handshake": False,
        "tools": [],
        "catalog_summary": None,
        "godot_version": None,
        "project_info": None,
        "error": None,
    }
    try:
        async with stdio_client(params) as (read, write):
            async with ClientSession(read, write) as session:
                init = await asyncio.wait_for(session.initialize(), timeout=20.0)
                result["handshake"] = True
                result["serverInfo"] = str(init.server_info)

                tools_resp = await asyncio.wait_for(session.list_tools(), timeout=15.0)
                result["tools"] = [t.name for t in tools_resp.tools]

                cat_resp = await asyncio.wait_for(
                    session.call_tool("godot_catalog", {}), timeout=15.0
                )
                result["catalog_summary"] = "".join(
                    getattr(c, "text", str(c)) for c in cat_resp.content
                )

                ver_resp = await asyncio.wait_for(
                    session.call_tool("godot_call", {"op": "get_godot_version", "params": {}}),
                    timeout=15.0,
                )
                result["godot_version"] = "".join(
                    getattr(c, "text", str(c)) for c in ver_resp.content
                )

                info_resp = await asyncio.wait_for(
                    session.call_tool(
                        "godot_call",
                        {
                            "op": "get_project_info",
                            "params": {"projectPath": str(GODOT_PROJECT)},
                        },
                    ),
                    timeout=20.0,
                )
                result["project_info"] = "".join(
                    getattr(c, "text", str(c)) for c in info_resp.content
                )
    except BaseException as exc:
        result["error"] = format_exc(exc)
    return result


async def verify_blender_mcp(cfg_path: Path) -> dict:
    result = {
        "name": "blender",
        "config": str(cfg_path),
        "handshake": False,
        "tools": [],
        "addon_status": None,
        "port_9876_open": check_port("127.0.0.1", 9876),
        "error": None,
    }
    if not cfg_path.exists():
        result["error"] = f"Global MCP config not found: {cfg_path}"
        return result

    data = json.loads(cfg_path.read_text(encoding="utf-8"))
    srv = data.get("mcpServers", {}).get("blender")
    if not srv:
        result["error"] = "No 'blender' entry in global mcp_config.json"
        return result

    params = StdioServerParameters(
        command=srv["command"],
        args=srv.get("args", []),
        env=dict(os.environ, **(srv.get("env") or {})),
    )
    try:
        async with stdio_client(params) as (read, write):
            async with ClientSession(read, write) as session:
                init = await asyncio.wait_for(session.initialize(), timeout=20.0)
                result["handshake"] = True
                result["serverInfo"] = str(init.server_info)

                tools_resp = await asyncio.wait_for(session.list_tools(), timeout=15.0)
                result["tools"] = [t.name for t in tools_resp.tools]

                if "get_addon_status" in result["tools"]:
                    status_resp = await asyncio.wait_for(
                        session.call_tool("get_addon_status", {}), timeout=10.0
                    )
                    result["addon_status"] = "".join(
                        getattr(c, "text", str(c)) for c in status_resp.content
                    )
    except BaseException as exc:
        result["error"] = format_exc(exc)
    return result


async def main() -> int:
    assert WORKSPACE_MCP_CFG.exists(), f"Missing {WORKSPACE_MCP_CFG}"
    assert PLUGIN_MCP_CFG.exists(), f"Missing {PLUGIN_MCP_CFG}"
    # Confirm both configs stay synchronized
    assert json.loads(WORKSPACE_MCP_CFG.read_text(encoding="utf-8")) == json.loads(
        PLUGIN_MCP_CFG.read_text(encoding="utf-8")
    ), "Workspace and plugin mcp_config.json differ!"

    godot_res = await verify_godot_mcp(WORKSPACE_MCP_CFG)
    blender_res = await verify_blender_mcp(GLOBAL_MCP_CFG)

    report = {
        "godot": godot_res,
        "blender": blender_res,
    }
    print(json.dumps(report, indent=2))

    # Godot MCP handshake + test call must succeed; Blender stdio handshake + tools/list must succeed
    if not godot_res["handshake"] or godot_res["error"]:
        return 1
    if not blender_res["handshake"] or blender_res["error"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
