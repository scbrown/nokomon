# /// script
# requires-python = ">=3.12"
# dependencies = ["mcp==2.4.1"]
# ///
"""Asks the MCP server of the workshop with the client of the MCP package, and prints what it saw.

Run by tests/test_live_workshop.py: mcp_client.py PYTHON nokomon-live HOME. The versions and hashes of all
packages are in mcp_client.py.lock; `uv lock --script tests/live/mcp_client.py` writes it.
"""
import asyncio
import base64
import json
import struct
import sys

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client


async def main(python, door, home):
    server = StdioServerParameters(command=python, args=[door, "mcp"], env={"NOKOMON_LIVE_HOME": home})
    async with stdio_client(server) as (reader, writer), ClientSession(reader, writer) as session:
        begun = await session.initialize()
        tools = await session.list_tools()
        drawn = await session.call_tool("live_draw", {"file": "puddle"})
        changed = await session.call_tool("live_set", {"file": "puddle", "property": "attack", "value": "11"})
        refused = await session.call_tool("live_draw", {"file": "VISION.md"})
        words, picture = drawn.content
        value = json.loads(changed.content[0].text)
        print(json.dumps({
            "server": begun.server_info.name,
            "tools": [tool.name for tool in tools.tools],
            "draw": {"drawn": len(json.loads(words.text)["drawn"]), "picture": struct.unpack(">II", base64.b64decode(picture.data)[16:24])},
            "set": [value["was"], value["now"]],
            "refused": refused.is_error,
        }))


asyncio.run(main(*sys.argv[1:]))
