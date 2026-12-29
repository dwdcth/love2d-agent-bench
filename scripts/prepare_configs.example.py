#!/usr/bin/env python3
"""Example isolated runtime config generator (NO secrets included).

Configure your own API gateway endpoint and keys via environment variables:
  export BENCH_BASE_URL="http://127.0.0.1:3425"
  export BENCH_API_KEY="your-key-here"
  export BENCH_MODEL="glm-5.3"
  export BENCH_EFFORT="low"
"""
import json
import os
import pathlib
import stat

BASE_URL = os.environ.get("BENCH_BASE_URL", "http://127.0.0.1:3425")
API_KEY = os.environ.get("BENCH_API_KEY", "")
MODEL = os.environ.get("BENCH_MODEL", "glm-5.3")
EFFORT = os.environ.get("BENCH_EFFORT", "low")
CFG_DIR = pathlib.Path(os.environ.get("BENCH_CFG_DIR", "./runs/configs"))


def write_private(path: pathlib.Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    os.chmod(path, stat.S_IRUSR | stat.S_IWUSR)


def main() -> None:
    if not API_KEY:
        raise SystemExit("Please set BENCH_API_KEY before generating runtime configs.")

    # 1. Claude Code (--safe-mode env)
    write_private(
        CFG_DIR / "claude.env",
        "\n".join([
            f"export ANTHROPIC_BASE_URL='{BASE_URL}'",
            f"export ANTHROPIC_AUTH_TOKEN='{API_KEY}'",
            "export CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC='1'",
            "export CLAUDE_CODE_ATTRIBUTION_HEADER='0'",
        ]) + "\n",
    )

    # 2. OpenCode (isolated XDG_CONFIG_HOME, zero MCP/skills/AGENTS.md, web denied)
    oc = {
        "$schema": "https://opencode.ai/config.json",
        "model": f"custom/{MODEL}",
        "providers": {
            "custom": {
                "name": "custom",
                "package": "aisdk:@ai-sdk/anthropic",
                "settings": {"baseURL": BASE_URL, "apiKey": API_KEY},
            }
        },
        "mcp": {},
        "permission": {"*": "allow", "webfetch": "deny", "websearch": "deny", "browser": "deny", "skill": "deny"},
    }
    write_private(CFG_DIR / "opencode-xdg" / "opencode" / "opencode.json", json.dumps(oc, indent=2) + "\n")

    # 3. omp (clean PI_CODING_AGENT_DIR, no SYSTEM.md / mcp.json / skills / extensions)
    write_private(
        CFG_DIR / "omp-agent" / "models.yml",
        f"providers:\n  custom:\n    baseUrl: {BASE_URL}\n    apiKey: {API_KEY}\n    api: anthropic-messages\n    models:\n      - id: {MODEL}\n        name: {MODEL}\n        input: [text]\n        contextWindow: 1000000\n        reasoning: true\n        maxTokens: 131072\n",
    )
    write_private(
        CFG_DIR / "omp-agent" / "config.yml",
        f"modelRoles:\n  default: custom/{MODEL}:{EFFORT}\n  smol: custom/{MODEL}:{EFFORT}\nupdate:\n  auto: false\n",
    )

    # 4. Factory Droid runtime settings overlay
    write_private(
        CFG_DIR / "droid-settings.json",
        json.dumps({"cloudSessionSync": False, "enabledPlugins": {}, "hooks": {}}, indent=2) + "\n",
    )

    # 5. DSH headless patch overlay (skills/web/mcp/hooks disabled)
    write_private(
        CFG_DIR / "dsh-bench.patch.yml",
        f"""- id: llm-pi-ai
  name: "@deepseek-ai/dsh-llm-pi-ai"
  config:
    providers:
      custom-anthropic:
        displayName: Custom Anthropic
        apiKeyEnv: BENCH_API_KEY
        api: anthropic-messages
        baseURL: {BASE_URL}
        models:
          - id: {MODEL}
            name: {MODEL}
            contextWindow: 1000000
            input: [text]
            reasoningEfforts:
              low: low
              high: high
              max: max
            compat:
              forceAdaptiveThinking: true
        streamIdleTimeoutMs: 600000
        defaultMaxTokens: 131072
- id: agent-default-model
  config:
    provider: custom-anthropic
    model: "{MODEL}"
    reasoningEffort: "{EFFORT}"
- id: sandbox-policy
  config:
    mode: danger-full-access
- id: approval
  config:
    policy: never
- id: agent-instructions
  disabled: true
- id: skill
  disabled: true
- id: skill-filesystem
  disabled: true
- id: tool-skill
  disabled: true
- id: upstream-skills
  disabled: true
- id: web
  disabled: true
- id: web-search-deepseek
  disabled: true
- id: web-deepseek-api
  disabled: true
- id: web-fetch-http
  disabled: true
- id: tool-web
  disabled: true
- id: mcp-resources
  disabled: true
- id: hooks-cc
  disabled: true
""",
    )
    print("Generated isolated configs under:", CFG_DIR)


if __name__ == "__main__":
    main()
