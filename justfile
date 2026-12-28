[private]
default:
    @just --list

# sync omp, then serve a model from llm.toml on llama.cpp (env PORT/CTX override)
serve name="": (omp-sync name)
    #!/usr/bin/env python3
    import os, tomllib
    cfg = tomllib.load(open("{{justfile_directory()}}/llm.toml", "rb"))
    name = "{{name}}" or cfg["default"]
    m = cfg["models"][name]
    port = os.environ.get("PORT", m.get("port", cfg["port"]))
    ctx = os.environ.get("CTX", m.get("ctx", cfg["ctx"]))
    os.execvp("llama-server", ["llama-server", "-hf", m["hf"], "--host", cfg["host"],
        "--port", str(port), "-c", str(ctx), "-ngl", "99", "-fa", "on", "--jinja",
        *m.get("args", [])])

# serve Qwen3.8-27B 4-bit
q27b: (serve "q27b")

# serve Qwen3.6-35B-A3B 4-bit
q35b: (serve "q35b")

# serve Qwen4-35B-A3B, bits=3|4
qwen4-35b-a3b bits="4": (serve "qwen4-35b-a3b-" + bits)

# serve Qwen4-35B-A3B 4-bit with vision (image input in omp)
qwen4-35b-a3b-v: (serve "qwen4-35b-a3b-v")

# serve Muse-Glimmer-1.5-30B, bits=4|6 (4bit also works)
glimmer bits="6": (serve "glimmer-" + trim_end_match(bits, "bit"))

# serve NemoChonk-Nano-95B-A7B 2.5-bit
nemochonk: (serve "nemochonk")

# serve Ternary-Bonsai-2-27B
bonsai: (serve "bonsai")

# serve a model's `mlx` repo from llm.toml on oMLX, model id = name (env PORT override)
omlx name="":
    #!/usr/bin/env python3
    import glob, json, os, tomllib
    cfg = tomllib.load(open("{{justfile_directory()}}/llm.toml", "rb"))
    name = "{{name}}" or cfg["default"]
    repo = cfg["models"][name]["mlx"]
    snap = glob.glob(os.path.expanduser(f"~/.cache/huggingface/hub/models--{repo.replace('/', '--')}/snapshots/*"))
    assert snap, f"{repo} not in HF cache: hf download {repo}"
    # dir with only this model so oMLX serves just it
    mdir = os.path.expanduser(f"~/.omlx/just/{name}")
    os.makedirs(mdir, exist_ok=True)
    link = f"{mdir}/{name}"
    if os.path.islink(link):
        os.remove(link)
    os.symlink(snap[0], link)
    port = os.environ.get("PORT", cfg["port"])

    # point pi's omlx provider + default model at this server
    pi = os.path.expanduser("~/.pi/agent")
    models = json.load(open(f"{pi}/models.json"))
    p = models["providers"].setdefault("omlx", {"api": "openai-completions", "apiKey": "omlx", "authHeader": True})
    p["baseUrl"] = f"http://{cfg['host']}:{port}/v1"
    p["models"] = [{"id": name, "name": name, "reasoning": False, "input": ["text"],
        "contextWindow": cfg["models"][name].get("ctx", cfg["ctx"]), "maxTokens": 32768}]
    json.dump(models, open(f"{pi}/models.json", "w"), indent=2)
    settings = json.load(open(f"{pi}/settings.json"))
    settings |= {"defaultProvider": "omlx", "defaultModel": name}
    json.dump(settings, open(f"{pi}/settings.json", "w"), indent=2)
    print("pi default -> omlx/" + name, flush=True)

    # brew bin: /opt/homebrew/bin/omlx is the oMLX.app wrapper
    os.execv("/opt/homebrew/opt/omlx/bin/omlx", ["omlx", "serve", "--model-dir", mdir, "--no-hf-cache",
        "--host", cfg["host"], "--port", str(port), "--max-concurrent-requests", "1"])

# write llm.toml models + default (or given model) into omp (models.yml, config.yml)
omp-sync name="":
    #!/usr/bin/env python3
    import os, tomllib
    cfg = tomllib.load(open("{{justfile_directory()}}/llm.toml", "rb"))
    omp = os.path.expanduser("~/.omp/agent")

    def rewrite(path, header, block):
        lines = open(path).read().split("\n")
        if header in lines:
            i = lines.index(header)
            j = i + 1
            while j < len(lines) and (lines[j] == "" or lines[j].startswith("    ")):
                j += 1
            lines[i:j] = block
        else:
            lines[1:1] = block
        open(path, "w").write("\n".join(lines))

    models = [f"      - id: {m.get('id', m['hf'])}\n        contextWindow: {m.get('ctx', cfg['ctx'])}"
              + ("\n        input: [text, image]" if m.get("vision") else "")
              for m in cfg["models"].values()]
    rewrite(f"{omp}/models.yml", "  llamacpp:", [
        "  llamacpp:",
        f"    baseUrl: http://{cfg['host']}:{cfg['port']}/v1",
        "    api: openai-completions",
        "    auth: apiKey",
        "    apiKey: local",
        "    models:",
        *models,
    ])

    m = cfg["models"]["{{name}}" or cfg["default"]]
    default = "llamacpp/" + m.get("id", m["hf"])
    path = f"{omp}/config.yml"
    lines = open(path).read().split("\n")
    i = lines.index("modelRoles:")
    j = next(k for k in range(i + 1, len(lines)) if lines[k].startswith("  default:"))
    lines[j] = f"  default: {default}"
    open(path, "w").write("\n".join(lines))
    print("default ->", default)

    # claude-mem plugin update in 2nd profile skips deps; copy from main profile, same version
    import filecmp, glob, shutil
    for dst in glob.glob(os.path.expanduser("~/.claude-avilpage/plugins/cache/thedotmack/claude-mem/*/")):
        src = dst.replace("/.claude-avilpage/", "/.claude/")
        if (not os.path.exists(dst + "node_modules") and os.path.isdir(src + "node_modules")
                and filecmp.cmp(src + "package.json", dst + "package.json", shallow=False)):
            shutil.copytree(src + "node_modules", dst + "node_modules", symlinks=True)
            print("claude-mem node_modules ->", dst)
