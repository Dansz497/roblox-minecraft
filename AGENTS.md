# Project Rules & Token Saver

## Token Saver Mode
- Keep all responses terse, concise, and focused on code.
- Omit conversational filler, excessive explanations, and ceremonies.
- Output code blocks directly with minimal prose.
- Follow ASD-STE100 principles (max 20 words per sentence).

## Project Guidelines
- Engine: Roblox (Luau `--!strict`).
- Structure:
  - `src/shared/`: Shared modules, data models, math utilities.
  - `src/server/`: Server-authoritative logic (world gen, chunk management, inventory state).
  - `src/client/`: Rendering, input, local prediction, camera.
- Reference Source: Minecraft 1.21.1 decompiled at `C:\Users\sixsy\roblox-minecraft\minecraft-src-1.21.1\src`.
- Sync tool: Rojo 7.7.0 (`rojo serve`).
