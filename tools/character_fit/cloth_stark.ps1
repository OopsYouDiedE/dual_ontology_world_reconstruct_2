param([switch]$Contact)
# Run from the repository root with an x64 MSVC environment or the lab toolchain.
$ErrorActionPreference = "Stop"
$lab=(Resolve-Path artifacts/figure_fit/lab).Path

if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)){
$vs=(Get-Item "$lab/vs/VC/Tools/MSVC/14.*").FullName
$sdk="$lab/winsdk"
$inc="$sdk/Include/10.0.26100.0"
$env:PATH="$vs/bin/Hostx64/x64;$sdk/bin/10.0.26100.0/x64;$env:PATH"
$env:INCLUDE="$vs/include;$inc/ucrt;$inc/um;$inc/shared;$inc/winrt"
$env:LIB="$vs/lib/x64;$sdk/ucrt/x64;$sdk/um/x64"
}
$cpp=(Resolve-Path tools/character_fit/cloth_stark.cpp).Path
$name=if($Contact){'starkBody'}else{'stark'}
$dst="$lab/clothTrial/$name"
$inc=((Select-String -Path "$lab/stark-build/build.ninja" -Pattern '  INCLUDES = ' | Select-Object -Last 1).Line -split ' = ')[1] -split ' '
Push-Location "$lab/stark-build"
try{
    & cl.exe /nologo /c /EHsc /MD /O2 /DNDEBUG /std:c++20 '/DSYMX_COMPILER_PATH="toolchain.bat"' '/DSYMX_CODEGEN_DIR="codegen"' @inc "$lab/stark/stark/extern/symx/src/compile/static_methods.cpp" *> compiler.log
    if($LASTEXITCODE){throw 'See compiler.log'}
    & cl.exe /nologo /EHsc /MD /O2 /DNDEBUG /std:c++20 /openmp /arch:AVX2 /DBSM_ENABLE_AVX2 /DSYMX_ENABLE_AVX2 /DSYMX_HESS_STORAGE_FLOAT=double /DTMCD_ENABLE_AVX2 @inc $cpp static_methods.obj /link "/out:$name.exe" /STACK:10480000 stark/stark.lib stark/extern/symx/symx.lib stark/extern/symx/extern/fmt/fmt.lib stark/extern/TriangleMeshCollisionDetection/TriangleMeshCollisionDetection.lib *> shirt-build.log
    if($LASTEXITCODE){throw 'See shirt-build.log'}
    Set-Location $dst
    Set-Content toolchain.bat "@where cl.exe" -Encoding ascii
    $env:OMP_NUM_THREADS="4"
    if($Contact){& "$lab/stark-build/$name.exe" contact *> run.log}
    else{& "$lab/stark-build/$name.exe" *> run.log}
    if($LASTEXITCODE -or !(Test-Path result.txt)){throw 'See run.log'}
}finally{Pop-Location}
