---
name: code-format
description: Format TypeScript code and organize imports with Biome. Use immediately after editing .ts or .tsx files, when user mentions formatting, code style, or before commits/PRs. Ensures consistent code style following project conventions.
---

# Code Formatting Skill

This skill formats the project codebase, an Expo app in TypeScript, with Biome. The formatter settings live in
`biome.json`.

## When to Use This Skill

Use this skill when you need to:
- Format code after editing TypeScript, JavaScript or JSON files
- Check if code meets formatting standards
- Ensure code formatting compliance before commits

## Available Commands

### Format the Code
```bash
just fmt
```
Formats every file Biome covers and organizes imports. This is the primary formatting command.

### Format Specific Files
```bash
just fmt-file <FILES...>
```
Formats only the given files, for a small edit.

### Check Formatting
```bash
just fmt-check
```
Checks the format and import order without changing files. CI runs this.

## Notes

### Format Before Checks/Commit
Format code when you finish a coherent chunk of work and before running checks or committing.

- Do not skip formatting before checks/commit
- Run formatting before any check or test commands

### Example Workflows

**Single file edit:**
1. Edit a file: `src/app/index.tsx`
2. When ready to validate, run: `just fmt-file src/app/index.tsx`
3. Then run checks

**Multiple files edit (3+):**
1. Edit several files across `src/`
2. When ready to validate, run: `just fmt`
3. Then run checks

## Common Mistakes to Avoid

### ❌ Anti-patterns
- **Never run `biome` or `prettier` directly** - Use `just fmt`
- **Never skip formatting before checks/commit** - Even "minor" edits need formatting

### ✅ Best Practices
- Format before running checks/tests or before committing
- Run `just fmt-check` to verify formatting before commits

## Next Steps

After formatting your code:
1. **Type-check and lint** → Use `/code-check`
2. **Run targeted tests when warranted** → Use `/code-test`
