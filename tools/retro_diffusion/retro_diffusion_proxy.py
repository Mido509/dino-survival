"""Retro Diffusion relay for ComfyUI (Survival Dino project).

Adds two HTTP routes to the ComfyUI server so that a page served by ComfyUI
(same origin, no CORS problem) can use the Retro Diffusion API:

  POST /rd/generate   body = Retro Diffusion request (prompt, prompt_style, width, height, num_images, ...)
                      -> waits for the task, saves every image under output/retro_diffusion/
                      -> {"files": [...], "cost": .., "remaining": ..} or {"error": ...}
  POST /rd/cost       same body -> {"cost": ..} without generating anything (check_cost)

The API key is read from the RD_API_KEY environment variable, or from a .env file
next to the ComfyUI folder (RD_API_KEY=rdpk-...). The key never leaves this machine.
No ComfyUI node is added; this file only registers the routes.
"""
import asyncio
import base64
import json
import os
import time
import urllib.request

from aiohttp import web
from server import PromptServer
import folder_paths

API = "https://api.retrodiffusion.ai/v2/inferences"
NODE_CLASS_MAPPINGS = {}
NODE_DISPLAY_NAME_MAPPINGS = {}


def _key():
    k = os.environ.get("RD_API_KEY", "").strip()
    if k:
        return k
    base = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    for folder in (base, os.path.dirname(base)):
        env = os.path.join(folder, ".env")
        if os.path.exists(env):
            for line in open(env, encoding="utf-8"):
                if line.strip().startswith("RD_API_KEY="):
                    return line.split("=", 1)[1].strip().strip('"')
    return ""


def _call(method, url, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"X-RD-Token": _key(), "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read().decode())


def _run(body):
    if not _key():
        return {"error": "RD_API_KEY manquante (.env à la racine de ComfyUI)"}
    body = dict(body)
    body["async"] = True
    task = _call("POST", API, body)
    tid = task.get("task_id")
    if not tid:
        return {"error": "réponse inattendue", "raw": task}
    for _ in range(240):
        time.sleep(2)
        st = _call("GET", f"{API}/tasks/{tid}")
        status = st.get("status")
        if status == "succeeded":
            res = st.get("result", {})
            out_dir = os.path.join(folder_paths.get_output_directory(), "retro_diffusion")
            os.makedirs(out_dir, exist_ok=True)
            files = []
            stamp = time.strftime("%Y%m%d_%H%M%S")
            prefix = "".join(ch for ch in body.get("name", "rd") if ch.isalnum() or ch in "-_")[:40] or "rd"
            for i, b64 in enumerate(res.get("base64_images", [])):
                name = f"{prefix}_{stamp}_{i}.png"
                with open(os.path.join(out_dir, name), "wb") as f:
                    f.write(base64.b64decode(b64))
                files.append(name)
            return {"files": files, "cost": res.get("balance_cost"), "remaining": res.get("remaining_balance")}
        if status == "failed":
            return {"error": "génération échouée (remboursée)", "raw": st}
    return {"error": "délai dépassé", "task_id": tid}


@PromptServer.instance.routes.post("/rd/generate")
async def rd_generate(request):
    body = await request.json()
    try:
        return web.json_response(await asyncio.to_thread(_run, body))
    except Exception as e:  # network or API error: report it to the caller
        return web.json_response({"error": str(e)}, status=500)


@PromptServer.instance.routes.post("/rd/cost")
async def rd_cost(request):
    body = dict(await request.json())
    body["check_cost"] = True
    try:
        return web.json_response(await asyncio.to_thread(_call, "POST", API, body))
    except Exception as e:
        return web.json_response({"error": str(e)}, status=500)
