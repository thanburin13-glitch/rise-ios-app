# Builds the Windows setup of op-burning-blood (no game code or data) from the vita-recomps engine and kit.
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$tp = "$here/third_party"
function Run { & $args[0] @($args[1..($args.Count - 1)]); if ($LASTEXITCODE) { throw "$($args -join ' '): exit $LASTEXITCODE" } }
function Get-Repo($name, $url, $commit) {
  Run git init -q "$tp/$name"
  Run git -C "$tp/$name" config core.autocrlf false
  Run git -C "$tp/$name" fetch -q --depth 1 $url $commit
  Run git -C "$tp/$name" checkout -q FETCH_HEAD
}
Run git config --global core.longpaths true
Get-Repo vita3k https://github.com/vita-recomps/vita3k.git 0214fff79f9b8b6e5b45768e2e147558fa4bec27
Get-Repo recomp https://github.com/vita-recomps/vita-recomp-kit.git a41d6644525b618dbbc323f856dcbf61c18e5acf
Run git -C "$tp/vita3k" apply "$here/../engine/ios.patch"
Run git -C "$tp/vita3k" submodule update -q --init --recursive --depth 1 --jobs 8
$tools = "$tp/recomp/tools"
$out = "$here/build/release/op-burning-blood"
Run python -I "$tools/make-setup.py" download "$tools/setup-windows.json" --out $out
Run python -I "$tools/build-vita3k.py" --project $here --games-only --target op-burning-blood
Run python -I "$tools/make-setup.py" build "$tools/setup-windows.json" --project $here `
  --bin "$here/build/vita3k-games/bin/RelWithDebInfo" --out $out
Copy-Item "$here/../engine/make_ios.py", "$here/../engine/make-ios.bat" $out
