# iOS build of the vita-recomps engine

`ios.patch` changes https://github.com/vita-recomps/vita3k (a fork of Vita3K) so that it builds for iOS.
Like Vita3K it is under the GNU GPL, version 2 or later. `build-engine.sh` downloads the engine at a fixed
commit, applies the patch and builds it without a JIT. There is no game code, game data or firmware here.
