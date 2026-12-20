#!/usr/bin/env python3
"""Patch a local web export so it also runs over plain http (LAN / phone).

Only for local preview: Godot's loader insists on a Secure Context (HTTPS) and
AudioWorklet needs one too. The real deployment is HTTPS and needs none of this.
"""
import pathlib, sys

index = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "build/web/index.js")
s = index.read_text()
before = s

s = s.replace(
    "if (!Features.isSecureContext()) {\n\t\t\tmissing.push('Secure Context - Check web server configuration (use HTTPS)');\n\t\t}",
    "if (false && !Features.isSecureContext()) { missing.push('Secure Context'); }",
)
s = s.replace(
    "GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet.addModule(path);",
    "GodotAudio.audioPositionWorkletPromise=Promise.resolve();",
)
s = s.replace(
    "GodotAudioWorklet.promise=GodotAudio.ctx.audioWorklet.addModule(path).then(function(){",
    "GodotAudioWorklet.promise=Promise.reject(new Error('no audioWorklet')).catch(function(){",
)

if s == before:
    print("nothing patched (already patched, or the shell changed)")
    sys.exit(0)
index.write_text(s)
print(f"patched {index} for plain-http preview")
