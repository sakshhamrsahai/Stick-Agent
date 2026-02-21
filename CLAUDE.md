# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Stick Agent is an iOS app built with SwiftUI, targeting iOS 26.2. It supports iPhone and iPad.

- **Bundle ID:** `stickLLC.Stick-Agent`
- **Development Team:** `22U2494ZB5`
- **Scheme:** `Stick Agent`

## Build & Run

Build and run on simulator via XcodeBuildMCP tools (preferred) or xcodebuild:

```bash
# Build for simulator
xcodebuild -project "Stick Agent.xcodeproj" -scheme "Stick Agent" -sdk iphonesimulator -configuration Debug build

# Run tests (when test target exists)
xcodebuild -project "Stick Agent.xcodeproj" -scheme "Stick Agent" -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## Swift Configuration

- **Swift 6 concurrency model:** `SWIFT_APPROACHABLE_CONCURRENCY = YES` and `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` are enabled. All types default to `@MainActor` isolation. Mark non-UI code explicitly with `nonisolated` or other actors.
- **Member import visibility:** `SWIFT_UPCOMING_FEATURE_MEMBER_IMPORT_VISIBILITY` is enabled — imports must be explicit.

## Architecture

- **App entry point:** `Stick_AgentApp.swift` — standard SwiftUI `@main` App struct
- **Source directory:** `Stick Agent/` — uses Xcode's file system synchronized groups (files added to the directory automatically appear in the project)
- No SPM dependencies or test targets yet

## Documentation

Use **Notion** for all project documentation. Organize pages under the "Stick Agent" project in Notion. Use the Notion MCP tools (`notion-search`, `notion-fetch`, `notion-create-pages`, etc.) to read and write documentation.
Update notion with milestones and progress, any errors or bugs encountered. make sure to keep this updated, not just creating new documents every time. Organize yourself.

## Code Style & Principles

- **No fallbacks or defaults.** Never use placeholder values, fallback logic, or default implementations unless the user explicitly asks for them. If something is missing, ask — don't assume.
- **Simplify everything.** Keep code minimal and readable. Remove unnecessary complexity. Fewer lines > more lines.
- **Abstract properly.** Extract reusable logic into clean abstractions. Avoid duplication. Prefer protocols and small, focused types.
- **Best practices always.** Follow Swift/SwiftUI conventions, use proper access control, prefer value types, and write intent-revealing names.
