# Durai

![Durai from Final Fantasy Tactics: Ivalice Chronicles](./durai.webp)

Durai is a command-line utility designed to scan codebases for specific keywords in comments (like TODO and FIXME) and consolidate them into grouped lists.

### Installation

**For Non-Haxe Users (Standalone):**

1. Download the latest pre-compiled binary (e.g., `durai.exe` or `durai.n`) from the GitHub Releases page.
2. Place the file in a directory of your choice.
3. _(Optional)_ Add that directory to your system's `PATH` to run the `durai` command globally.

**For Haxe Users:**

```sh
haxelib install durai
```

Once installed, you can run it from anywhere using:
`haxelib run durai`. You can [view it on Haxelib](https://lib.haxe.org/p/durai).

#### Updating

To update Durai to the latest version via haxelib, run:

```sh
haxelib update durai
```

If you built the project from source, pull the latest changes from the repository and rebuild the executable:

```sh
git pull
haxe build.hxml
```

### Usage

The Durai CLI provides several commands to manage your keywords and run scans.

#### Scanning Code

To run the utility and scan the current directory (and its subdirectories) for keywords:

```sh
durai
```

_(or `durai run`)_

_(If you installed via haxelib, use `haxelib run durai`)_

The utility will recursively scan the current directory and its subdirectories, extracting any comments containing the tracked keywords (e.g., `TODO`, `FIXME`) and printing them to the console grouped by keyword.

**Example Output:**

```text
TODO
src/Main.hx:12 refactor this to use the new API
src/utils/Parser.hx:45 add support for edge cases

FIXME
src/Durai.hx:112 memory leak when loading large files
```

For a web based output you'll notice that a directory called `durai/` has been created within
your project. Inside is an `index.html` file with some simple tables showing your results.

![An example image of the web based results](/example-output.webp)

#### Managing Keywords

You can dynamically add or remove keywords that Durai tracks for your project without needing to modify the source code. These are saved in a local `.durai.json` file.

**Add a keyword:**

```sh
durai add <keyword>
```

Example: `durai add BUG`

**Remove a keyword:**

```sh
durai remove <keyword>
```

Example: `durai remove BUG`

**List current keywords:**

```sh
durai list
```

### Supported Languages

Durai is language-agnostic in its approach to parsing comments, but is specifically optimized to target the following languages out of the box:

- **Ruby** (`.rb`)
- **Python** (`.py`)
- **C/C++** (`.c`, `.cpp`, `.h`, `.hpp`, `.cc`, `.cxx`)
- **Go** (`.go`)
- **Rust** (`.rs`)
- **JavaScript / TypeScript** (`.js`, `.ts`, `.jsx`, `.tsx`)
- **Haxe** (`.hx`)

### Default Keywords

By default, Durai searches your codebase comments for the following keywords:

- `TODO`
- `FIXME`
- `NOTE`
- `BUG`

Any text following these keywords on the same line (including separators like `:` or `-`) will be cleanly extracted and included in the final grouped output.

### Adding Custom Keywords

If you want to track additional annotations (such as `NOTE`, `BUG`, or `HACK`), you can easily add them using the CLI:

```sh
durai add BUG
```

### Tests

This project uses `utest` for unit testing. To run the test suite, ensure you have the library installed:

```sh
haxelib install utest
```

Then, execute the tests using the provided Haxe build file:

```sh
haxe test.hxml
```
