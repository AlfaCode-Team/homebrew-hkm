# alfacode-team/hkm — Homebrew tap

The Homebrew formula for the [HKM kernel](https://github.com/AlfaCode-Team/hkm-kernel),
a modular PHP service platform.

```bash
brew tap alfacode-team/hkm
brew trust alfacode-team/hkm
brew install hkm
hkm doctor
```

`brew trust` is not optional. Homebrew 6 refuses to load a formula from a
third-party tap until you say you trust it, and it refuses at `brew install`
rather than at `brew tap` — so without that line the tap appears to succeed and
the install then fails with *"Refusing to load formula … from untrusted tap"*.

## Moving from the old tap

The formula used to live in the kernel repository, tapped by URL. If you set it
up that way, re-point it once:

```bash
brew untap alfacode-team/hkm
brew tap alfacode-team/hkm
brew trust alfacode-team/hkm
```

Your installed `hkm` is untouched by this; only where Homebrew looks for the
formula changes. The old two-argument form stops working because the formula is
no longer in that repository.

## macOS only

The release asset is a universal Mach-O (arm64 + x86_64) in an `.app` bundle, so
the formula declares `depends_on :macos`. On Linux use the `.deb` or `install.sh`
from the [kernel's releases](https://github.com/AlfaCode-Team/hkm-kernel/releases).

## How the pin is kept current

`Formula/hkm.rb` pins one exact tarball by digest, so it goes stale the moment a
release ships — and a stale formula does not fail loudly, it installs the
previous version and looks like it worked.

[`.github/workflows/bump.yml`](.github/workflows/bump.yml) watches the kernel's
releases and rewrites `url` and `sha256` via [`tools/bump.sh`](tools/bump.sh).
**Do not hand-edit those two lines** — they are the one thing here a human is
never expected to paste in. To pin a release by hand anyway, or to test a build
before a release exists:

```bash
./tools/bump.sh                        # the latest published release
./tools/bump.sh 1.24.2                 # a specific one
./tools/bump.sh 1.24.2 dist/x.tar.gz   # sha256 from a local file
```

The bump runs here rather than in the kernel repository because the kernel's
`main` requires a pull request and its organisation withholds
*"Allow GitHub Actions to create and approve pull requests"*, so the release job
could neither push the pin nor open a PR for it. This repository's own
`GITHUB_TOKEN` can push to this repository, so no cross-repository credential
exists anywhere in the chain.
