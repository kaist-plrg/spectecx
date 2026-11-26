# SpecTecX for VS Code

Syntax highlighting, parse and elaboration diagnostics, and debugging for SpecTecX specification files (`.spectec`).

## Install

Follow [Build from source](#build-from-source) to create `spectecx.vsix`, then run this command from the repository root:

```bash
code --install-extension editors/vscode/spectecx.vsix
```

For VSCodium, use `codium --install-extension editors/vscode/spectecx.vsix`.

## Build from source

Set up the OCaml toolchain following the root [README's Building the Project section](https://github.com/kaist-plrg/spectecx/blob/main/README.md#building-the-project), then run the following from the repository root with Node.js 22.13 or later in the 22.x series, or Node.js 24 or later installed:

```bash
make lsp
make vsix
```

The package is written to `editors/vscode/spectecx.vsix`. Packaging installs the locked JavaScript dependencies, including the language client. The server executable is built separately.

## Language server

In a trusted workspace, the extension looks for `spectecx-lsp` at an open workspace folder's root, then on `PATH`. Set `spectec.languageServer.path` to an executable path or command name to override discovery. Paths support `~` and `${workspaceFolder}`, using the first workspace folder for that substitution. An explicit path must resolve successfully.

Use **SpecTecX: Restart Language Server** after rebuilding the server. Set `spectec.languageServer.enable` to `false` to disable the server while retaining syntax highlighting. `spectec.languageServer.arguments` supplies command-line arguments, and `spectec.trace.server` controls protocol logging in the SpecTecX output channel.

The nearest ancestor directory containing a `*.spec` marker defines a spec, including its nested `.spectec` files. Without a marker, the server checks the file and its immediate `.spectec` siblings. It uses unsaved contents for every open file in that spec. Diagnostics are reported in the file that contains the error.

The server checks the whole spec synchronously after each edit. Large specs can delay diagnostic updates.

## Debugging

The extension runs SpecTecX's AL debugger as a VS Code debug adapter. Build the `spectecx` executable with `make exe`. The extension looks for it at an open workspace folder's root, then on `PATH`, unless `spectec.debugger.path` names it.

A `spectec` launch configuration names the target and task, as in `spectecx <target> debug <task>`, with the task's own arguments in `args`:

```json
{
  "type": "spectec",
  "request": "launch",
  "name": "Debug eval",
  "target": "miniml",
  "task": "eval",
  "args": ["--spec", "${workspaceFolder}/spectec/specs/miniml/spec.spectec", "-p", "${file}"]
}
```

The run can stop at an editor breakpoint only if it reads the file containing that breakpoint. To debug workspace files, pass `--spec` or `--spec-dir` under `${workspaceFolder}` in `args`, as in the example above. Without these options, the run reads the spec from `spectecx.config` or the target's default. The default is the spec installed with `spectecx`, which in a checkout is dune's copy under `_build`. The `cwd` option sets the run's starting directory and defaults to the workspace folder.

Breakpoints go on premises in `.spectec` files, or on a relation or rule by name as function breakpoints (`Rel` or `Rel/rule`). When the run stops, the Variables view shows each call's inputs and local bindings, and hovering a variable shows its value.

The run's own output, such as its result or an error, goes to the adapter's stderr and does not appear in VS Code yet.

## Tests

`make test-lsp` tests the server and its editor protocol. From this directory, `npm test` checks extension startup, configuration, shutdown and how debug runs start. `npm run test:host` checks multi-file diagnostics, editing recovery, server restart and startup cancellation in an isolated VS Code profile. It requires a built server and a VS Code executable on `PATH`, or the `VSCODE_EXECUTABLE` environment variable. It does not modify the normal editor profile. Successful runs remove their temporary profile, and failed runs retain it for inspection.

Run `npm ci --include=dev --ignore-scripts` to install the development tools. `npm run format` formats JavaScript and the package manifest. `npm run format:check` and `npm run lint` check the JavaScript conventions. CI runs these checks, the unit tests and extension packaging.
