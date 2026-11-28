# Excalidraw canvas for planning (optional)

A live [Excalidraw](https://excalidraw.com) whiteboard that Claude and you edit
together: Claude draws on a canvas open in your browser, you move things by
hand, and Claude reads your changes back. It is built on
[`yctimlin/mcp_excalidraw`](https://github.com/yctimlin/mcp_excalidraw) and
does nothing unless the canvas is running.

| Piece | Where |
|---|---|
| Canvas web UI and element store | A container on port 3000 |
| MCP server | `.mcp.json` (`mcp-excalidraw-server@1.0.7`, `EXPRESS_SERVER_URL=http://localhost:3000`) |
| Skill | `.claude/skills/excalidraw-skill/` |

## Use it

1. Start the canvas:

   ```bash
   docker run -d --name excalidraw-canvas -p 3000:3000 \
     ghcr.io/yctimlin/mcp_excalidraw-canvas:latest
   ```

2. Open <http://localhost:3000>.
3. Start Claude Code in this repo. The `excalidraw` MCP server connects to the
   canvas.

Check that the canvas answers:

```bash
curl -s -m5 -o /dev/null -w '%{http_code}\n' http://localhost:3000   # expect 200
```

## Stop or remove it

```bash
docker stop excalidraw-canvas && docker rm excalidraw-canvas
```

To remove it from the repo, delete `.mcp.json`, this file and
`.claude/skills/excalidraw-skill/`, then restart Claude Code. Leaving
`.mcp.json` without a running canvas is harmless: the server reports that it
cannot connect.
