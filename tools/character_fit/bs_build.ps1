# Run from the repository root with an x64 MSVC environment or the lab toolchain.
$ErrorActionPreference = "Stop"
$lab=(Resolve-Path artifacts/figure_fit/lab).Path
$root=Join-Path $lab "bscloth"
if ((git -C $root rev-parse HEAD) -ne "9ae0eddbea82fbf8a8be5405f0d9623deb871714") { throw "Check BS-Cloth revision" }
if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)){
$vs=(Get-Item "$lab/vs/VC/Tools/MSVC/14.*").FullName
$sdk="$lab/winsdk"
$inc="$sdk/Include/10.0.26100.0"
$env:PATH="$vs/bin/Hostx64/x64;$sdk/bin/10.0.26100.0/x64;$env:PATH"
$env:INCLUDE="$vs/include;$inc/ucrt;$inc/um;$inc/shared;$inc/winrt"
$env:LIB="$vs/lib/x64;$sdk/ucrt/x64;$sdk/um/x64"
}
Push-Location "$root/B-Spline-IPC"
try {
    # Activate upstream's garment filter in a generated translation unit.
    # Physics, quadrature, IPC body contacts and the Newton solver stay upstream.
    $src=Get-Content 'ext/IPC/mesh.cpp' -Raw
    if (!$src.Contains('bool diffPatchFilter = false;')) {throw 'Unexpected contact filter'}
    $src.Replace('bool diffPatchFilter = false;', 'bool diffPatchFilter = (patchIdxI != patchCnt - 1) && (patchIdxJ != patchCnt - 1) && (patchIdxI != patchIdxJ);') |Set-Content meshGarment.cpp -Encoding utf8
    $files=Get-ChildItem src,ext/IPC -Recurse -Filter *.cpp | Where-Object Name -ne mesh.cpp | ForEach-Object FullName
    $files+= (Resolve-Path meshGarment.cpp).Path
    & cl.exe /nologo /c /O2 /bigobj /MP4 /MD /std:c++20 /EHsc /utf-8 /DNDEBUG /DBSIPC_RELEASE /DBSIPC_DISABLE_RENDERER /DBSIPC_WINDOWS /DNOMINMAX /Iext /Isrc /Iext/IPC /Isrc/Geometry/BSpline @files *> compile.log
    if ($LASTEXITCODE){throw 'Check compile.log'}
    $objects=$files | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_)+'.obj' }
    & link.exe /nologo /out:dll/garment.exe @objects /libpath:lib/tbb/intel64/vc14 /libpath:lib/suitesparse tbb.lib amd.lib camd.lib colamd.lib ccolamd.lib cholmod.lib openblas.lib suitesparseconfig.lib kernel32.lib user32.lib shell32.lib
    if ($LASTEXITCODE){throw 'Link failed'}
} finally {Pop-Location}
