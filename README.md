<p align="center">
  <img src="doc/logo.png" alt="hottest logo" width="180">
</p>

<h1 align="center">hottest</h1>

<p align="center">
  <strong>A faster, hot-reloading test runner for Flutter and Dart.</strong>
</p>

<p align="center">
  <img src="doc/race.gif" alt="Animation: the same 62 tests on four cores, hottest on top, flutter test below. hottest analyzes and compiles once, boots four warm workers, runs the longest file first and steals tests, finishing 2.1× sooner. flutter test boots a process and compiles for every file and leaves cores idle behind one long file. A counter shows how many tests each runner has run. Every test cell has the same width in both runs." width="880">
  <br>
  <sub>Illustration, not a measurement: every test takes exactly as long in both runs.
  hottest wins on everything around them.</sub>
</p>

Most of the time spent waiting on `flutter test` has nothing to do with your assertions. The runner boots a fresh `flutter_tester` process for every file, recompiles packages that did not change, re-bundles unchanged assets, and lets a single slow test file stall the rest of your CPU.

`hottest` is a drop-in replacement for `flutter test` and `dart test` that cuts out that overhead without touching your tests or `pubspec.yaml`. Across real open-source Flutter apps, reruns finish **3–6× faster**, and on a 50,000-test suite like `lotti`, a 26-minute run drops to **about 3.5 minutes** — with every test isolated in its own fresh engine.

```bash
# macOS & Linux
curl -fsSL https://raw.githubusercontent.com/passsy/hottest/main/install.sh | sh

# Windows (PowerShell)
irm https://raw.githubusercontent.com/passsy/hottest/main/install.ps1 | iex
```

```bash
cd my_flutter_app
hottest                             # run everything in test/
hottest --watch                     # hot-reload edits on every save
hottest --watch --name="checkout"   # fast loop on matching tests
```

> [!NOTE]
> `hottest` started as an experiment, but it is production-ready and built for real suites and CI today. The goal is to prove these ideas in practice so the Flutter and Dart teams can bring the best of them directly into `flutter test` and `dart test`.

---

## Real apps, real numbers

Micro-benchmarks are easy to game, so we measured `hottest` against `flutter test` on **five open-source Flutter apps** ranging from 2,200 to 49,761 tests, each on its own pinned Flutter version. A run only counts when every test passes and both runners produce the exact same result, test by test. ([benchmark/](benchmark/README.md) has the scripts and rules to reproduce it.)

- **One line changed:** a function added to the app's most-imported library file, then the whole suite (the edit-and-test loop).
- **Warm:** nothing changed since the last run (the rerun before a commit).
- **Cold:** a fresh checkout with no `build/` folder and no `hottest` caches.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="doc/benchmark-dark.png">
  <img alt="Bar chart of flutter test vs. hottest. After changing one line on an Apple M5 Max: lotti 26 min to 3 min 38 s (7.2x), plezy 5.8x, zulip 2.4x, mhabit 3.0x, wger 3.9x. On GitHub Actions with a cache: plezy 10 min 3 s to 2 min 18 s (4.4x), zulip 2.1x, mhabit 2.4x, wger 4.0x." src="doc/benchmark-light.png">
</picture>

After an edit, `hottest` recompiles only the libraries the change reaches and feeds the tests to warm workers, instead of a new process per file.
Even a completely cold run (no `build/` folder, no cache) finishes **2.0–3.7× faster** (and **7.4×** on `lotti`) once the combined kernel is compiled and tests run across warm workers.
On CI, caching `~/.cache/hottest` between jobs lets a run start where the previous one left off (see [On CI, with a cache](#on-ci-with-a-cache)).

<details>
<summary><strong>All numbers: warm, edit, cold, CI &amp; methodology</strong></summary>

### One line changed (`flutter test` → `hottest`)

| App | Edited file | M5 Max |
| --- | --- | ---: |
| lotti | `lib/features/design_system/theme/design_tokens.dart` | 1574 s → **218 s** · **7.2×** |
| plezy | `lib/services/settings_service.dart` | 136 s → **24 s** · **5.8×** |
| zulip | `lib/api/model/model.dart` | 30 s → **12 s** · **2.4×** |
| mhabit | `lib/common/consts.dart` | 61 s → **20 s** · **3.0×** |
| wger | `lib/core/consts.dart` | 40 s → **10 s** · **3.9×** |
| **All but lotti** | | **4.0×** |

### On a developer machine (`flutter test` → `hottest`)

| App | Tests | M5 Max, warm | M5 Max, cold |
| --- | ---: | ---: | ---: |
| [lotti](https://github.com/matthiasn/lotti) | 49,761 | 1550 s → **207 s** · **7.5×** | 1770 s → **240 s** · **7.4×** |
| [plezy](https://github.com/edde746/plezy) | 8,511 | 127 s → **19 s** · **6.6×** | 151 s → **40 s** · **3.7×** |
| [zulip](https://github.com/zulip/zulip-flutter) | 3,925 | 30 s → **11 s** · **2.8×** | 37 s → **18 s** · **2.0×** |
| [mhabit](https://github.com/FriesI23/mhabit) | 2,669 | 61 s → **18 s** · **3.5×** | 72 s → **30 s** · **2.4×** |
| [wger](https://github.com/wger-project/flutter) | 2,200 | 39 s → **8.0 s** · **4.9×** | 49 s → **17 s** · **2.9×** |
| **All but lotti** | | **4.6×** | **2.9×** |

### On CI (`flutter test` → `hottest`)

Caching `~/.cache/hottest` between jobs lets CI start where the previous run left off, even on standard 4-vCPU GitHub Actions runners (`ubuntu-latest`, where `flutter test` runs with concurrency 2 by default):

| App | GitHub Actions, cached | GitHub Actions, cold |
| --- | ---: | ---: |
| plezy | 603 s → **138 s** · **4.4×** | 599 s → **151 s** · **4.0×** |
| zulip | 173 s → **83 s** · **2.1×** | 176 s → **101 s** · **1.7×** |
| mhabit | 287 s → **117 s** · **2.4×** | 292 s → **140 s** · **2.1×** |
| wger | 222 s → **55 s** · **4.0×** | 228 s → **62 s** · **3.7×** |

*(See [On CI, with a cache](#on-ci-with-a-cache) for the caching setup.)*

### Methodology

- **Settings:** Default settings for both runners (`flutter test` and `hottest`, with per-test isolation and adaptive worker scaling). M5 Max numbers are the median of 2 runs (`lotti` 1 run); GitHub Actions numbers are 1 run.
- **Machines:** Apple M5 Max (18 logical CPUs, 64 GiB, macOS 26.5), GitHub Actions `ubuntu-latest` (4 vCPUs, 16 GiB).
- **hottest commits:** `d149d92` (GitHub Actions and M5 Max `plezy`, `zulip`, `mhabit`, `wger`, `lotti` `edit`/`cold`), `a317ebd` (M5 Max `lotti` `warm`, after updating [lotti.patch](benchmark/patches/lotti.patch)).
- **Apps & Flutter versions:** `lotti@f2218ea` on 3.47.9 (with `--exclude-tags=eval-live`, matching its CI), `plezy@b3d4e66` on 3.47.1, `zulip@c0bbf76` on its pinned commit `a29b620`, `mhabit@d54493c` on 3.47.9, `wger@6fc0158` on 3.50.1, installed via [puro2](https://puro2.phntm.xyz). Patches in [benchmark/patches/](benchmark/patches) fix tests that relied on state left behind by earlier tests in the same file and are applied identically to both runners.
- **Method:** [benchmark/run.dart](benchmark/run.dart), following [benchmark/README.md](benchmark/README.md). Runners alternate with nothing else running, and `hottest` starts from an empty cache directory.
- **Not included:** apps whose tests already flake under `flutter test` itself.

</details>

---

## How `hottest` cuts out the waiting

Instead of changing how you write tests, `hottest` changes how the runner spends its time:

### 1. Warm workers and work stealing
`flutter test` starts a new `flutter_tester` OS process for every single test file, leaving one long file stuck on one core while the rest of your machine sits idle.

`hottest` starts as a native executable (no `flutter` CLI boot lag), keeps a small pool of warm `flutter_tester` and Dart VM workers alive, and resets Flutter's test state between files. Using timings from earlier runs, it launches the **failed files first** (so you see red immediately), starts the **longest files first**, and **moves remaining tests off a slow running file onto any worker that finishes early**.

### 2. Incremental compilation and two-tier kernel caching
Instead of compiling each test file separately, `hottest` builds one combined entrypoint and compiles incrementally from the previous kernel, or skips compilation altogether when nothing changed. Test assets are bundled in parallel, and only when `pubspec.yaml`, `pubspec.lock`, or an asset changes.

Kernels live in `~/.cache/hottest`:
- **Per-checkout kernel** (`~/.cache/hottest/kernel`), keyed by checkout path, SDK, compile flags, and `pubspec.lock`. Files keep their real paths just like `flutter test`, so tests that inspect stack frames or `Platform.script` work as expected.
- **Per-package kernels** (`~/.cache/hottest/packages`), so a `pubspec.lock` update, a new `git worktree`, or a clone into a fresh folder still skips recompiling unchanged packages and compiles only your code.

### 3. Hot-reloading `--watch` mode
Keep `hottest --watch` running while you code. Both the compiler and the workers stay alive. Save a file in your project, a path dependency, the pub cache, or even the Flutter SDK, and `hottest` compiles just the diff and **hot-reloads it straight into the running workers**. If a change can't safely hot-reload (like a modified `final` initializer), the workers restart automatically.

---

## Isolation and shared state

By default, `hottest` runs every test in its own lightweight Flutter engine (`Spawn`) or Dart isolate (`Isolate.spawn`) inside warm workers, resetting `Directory.current` between tests. Each test starts with fresh Dart statics, singletons (like `GetIt`), and test bindings, so it passes or fails the same no matter which tests ran before it or which worker runs it, while sharing the compiled kernel and warm JIT.

- **`--isolation=file`:** Runs the tests of a file one after another in one engine or isolate, like `flutter test` and `dart test`. Faster for suites of thousands of tests that take a millisecond each, but a test can see state the tests before it left behind. Files stay isolated from each other.
- **`--isolate-fonts`:** `flutter_tester` shares its native `FontCollection` across spawned engines with no API to unload fonts ([flutter/flutter#78997](https://github.com/flutter/flutter/issues/78997), [flutter/flutter#186925](https://github.com/flutter/flutter/issues/186925), [passsy/hottest#39](https://github.com/passsy/hottest/issues/39)), so fonts loaded via `FontLoader` / `loadFontFromList` persist across tests by default to keep workers warm. Pass `--isolate-fonts` to recycle font-dirty Flutter workers at the active isolation boundary if a suite mixes custom font loading with tests that rely on Flutter's default square Ahem test font.

### A test passes with `flutter test` but fails with `hottest`

`flutter test` runs the tests of a file one after another in the same isolate.
A test can then pass only because an earlier test in its file left something behind: a static field, a singleton, a logged-in user, a mocked platform channel or a changed `view.physicalSize`.
`hottest` starts every test fresh, so that test fails, and it fails on every run, whichever worker runs it.

```dart
late final Database db;

void main() {
  test('opens the database', () async {
    db = await Database.open(); // only this test sets it
  });

  test('reads a user', () async {
    expect(await db.user(1), isNotNull); // fails with hottest: db was never set here
  });
}
```

Make each test set up what it needs and clean it up with `addTearDown`.
Until a test is fixed, `--isolation=file` runs the file like `flutter test` does.

### Compatibility

`hottest` supports `flutter_test_config.dart`, golden files, `@TestOn`, `@Timeout`, `@Skip`, `@Tags`, `dart_test.yaml`, pub workspaces, custom test bindings, and **macOS, Linux, and Windows**. It runs projects on **Flutter 3.19 / Dart 3.3 and newer**, compiling each project with the SDK its `pub get` ran with.

---

## Install

### Native executable (recommended)

On macOS and Linux:

```bash
curl -fsSL https://raw.githubusercontent.com/passsy/hottest/main/install.sh | sh
```

On Windows, in PowerShell:

```powershell
irm https://raw.githubusercontent.com/passsy/hottest/main/install.ps1 | iex
```

The installer downloads the native binary from the latest GitHub release into `~/.hottest/bin`, verifies it against `SHA256SUMS`, and adds it to your `PATH`.
Update with `hottest upgrade`, or go back to an earlier release with `hottest upgrade 0.2.0` (the installer takes `HOTTEST_VERSION=0.2.0` for the same).
Once a day, hottest checks GitHub for a new release and mentions it after a run.
It never updates itself, never checks on CI or without a terminal, and `HOTTEST_NO_UPDATE_CHECK=1` turns the check off.

### From a checkout (to hack on `hottest`)

Symlink `bin/hottest` so it compiles and caches a native executable in `~/.cache/hottest` (rebuilding automatically when you edit `hottest`):

```bash
dart pub get
ln -s "$PWD/bin/hottest" ~/.local/bin/hottest
```

*(Prefer this over `dart pub global activate --source path .`, which recompiles from source on every run and adds about 5 seconds per start.)*

### With `dart pub`

`dart pub global activate hottest` works on every platform Dart supports, including platforms without a prebuilt release binary like Windows on Arm.
Each invocation boots a Dart VM (~0.15 s): unnoticeable on CI, slightly noticeable in a local terminal.

### Running tests

No changes to your project's `pubspec.yaml` or tests are needed:

```bash
cd my_flutter_app

hottest                               # run all tests in test/
hottest --watch                       # hot-reload on every save
hottest --watch --name="checkout"     # only matching tests
hottest test/widgets test/a_test.dart # specific paths
hottest e2e                           # tests in another folder
```

Standard flags match `flutter test` and `dart test`: `--total-shards`, `--shard-index`, `--test-randomize-ordering-seed`, `--file-reporter=json:<path>`, `--file-reporter=junit:<path>`, `--coverage`, `--dart-define`, `--flutter-command="puro flutter"`, and more. Run `hottest --help` for the full list.

---

## On CI, with a cache

Without a cache, every CI job is a cold run. Cache `~/.cache/hottest` (or `$XDG_CACHE_HOME/hottest` if set) between runs to preserve the last compiled kernel, per-package kernels, and test timings. `hottest` prunes the cache automatically: it keeps the 4 newest project kernels, and drops the least recently used package kernels when the cache grows past 5 GB.
`hottest cache` shows its size, `hottest cache max-size 2GB` sets another limit, and `hottest cache clean` deletes it.
On Windows the cache is in `%LOCALAPPDATA%\hottest`. Per-file isolation history stays in `build/hottest` and isn't cached, so CI re-learns it on each run.

```yaml
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          flutter-version-file: pubspec.yaml  # reads environment: flutter:
          cache: true                         # the Flutter SDK and pub cache
      - run: flutter pub get
      - run: dart pub global activate hottest

      - uses: actions/cache/restore@v4
        with:
          path: ~/.cache/hottest
          key: hottest-${{ runner.os }}-${{ hashFiles('**/pubspec.lock') }}-${{ github.run_id }}
          restore-keys: |
            hottest-${{ runner.os }}-${{ hashFiles('**/pubspec.lock') }}-
            hottest-${{ runner.os }}-

      - run: hottest --file-reporter=junit:build/reports/tests.xml

      - uses: actions/cache/save@v4
        if: always() && github.ref == 'refs/heads/main'
        with:
          path: ~/.cache/hottest
          key: hottest-${{ runner.os }}-${{ hashFiles('**/pubspec.lock') }}-${{ github.run_id }}
```

<details>
<summary><strong>Why the GitHub Actions workflow is set up this way</strong></summary>

- **A fresh key per run (`github.run_id`):** GitHub cache entries can't be overwritten; a fixed key would freeze timings from the very first run forever. `restore-keys` always picks up the newest entry.
- **Separate `restore` and `save` steps with `if: always()`:** The combined `actions/cache` action skips saving on failed jobs, even though failed runs still have fresh kernels and timings.
- **Save only on `main`:** Pull requests restore the default branch's cache and compile only their diff, without filling your repository's 10 GB cache limit and evicting your pub cache.
- **Lockfile hash in the key:** Jobs restore a kernel with matching dependencies first, and fall back to the newest entry after a dependency change so unchanged package kernels still hit.
- **Using `--total-shards`?** Include the shard in both keys (e.g. `hottest-${{ runner.os }}-shard${{ matrix.shard }}-…`) so parallel shards don't race to save under the same key.
- **Checkout paths:** Kernels store absolute test paths like `flutter test`. GitHub runners reuse the same checkout path across jobs so the app kernel stays valid; runners that check out to a random path each time will still reuse the package kernels.

</details>

---

## Why this exists

Flutter developers spend far too much time watching `flutter test` boot processes, recompile unchanged packages, and wait on one long file running on a single core.

Warm workers, incremental kernel caches, and moving tests to idle workers shouldn't require a third-party test runner. **I'd love to see the best parts of `hottest` land in `flutter test` and `dart test`.** Until then, give it a spin on your suite and [open an issue](https://github.com/passsy/hottest/issues) with your numbers or ideas.
