# Run from the repository root with an x64 MSVC environment or the lab toolchain.
param([switch]$Atelier, [switch]$ReuseObjects, [switch]$Locked, [ValidateRange(0,64)][int]$Threads=0)
$ErrorActionPreference = "Stop"
if ($Locked) { $Atelier=$true }
$exe = if ($Locked) { "atelierFixed" } elseif ($Atelier) { "atelierSeams" } else { "localSeams" }
if ($Threads -gt 0) {
    if (-not $Locked) {throw 'Thread limits are only supported for the offline locked solver.'}
    $exe += [string]$Threads
}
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
    # Regenerate from the pinned source. Keep old solver executable intact.
    $src=Get-Content ext/IPC/mesh.cpp -Raw
    $src.Replace('return (adjacent || diffPatchFilter);','return (adjacent || filtered || diffPatchFilter);') | Set-Content meshLocal.cpp -Encoding utf8
    $s=Get-Content src/Solver/Solver.cpp -Raw
    $s=$s.Replace('//this->FilterSeamContacts();','this->FilterSeamContacts();')
    $s=$s.Replace('surfResolutions[i] / static_cast<Float>', '(surfResolutions[i]-2) / static_cast<Float>')
    if ($Atelier) {
        # [width A, height A, width B, height B]. For side B, using height A
        # as a row stride misses actual neighbours and can index outside its mesh.
        if (-not $s.Contains('y * surfTrigSizes[i] + x')) {throw 'Unknown contact indexing'}
        $s=$s.Replace('y * surfTrigSizes[i] + x', 'y * surfTrigSizes[2*i] + x')
        $s=$s.Replace('y, surfTrigSizes[i], x', 'y, surfTrigSizes[2*i], x')
    }
    foreach($j in 0,1){
        $s=$s.Replace("seamBorderTypes[$j]", "seamBorderTypes[2*i+$j]").Replace("linearParamStep[$j]", "linearParamStep[2*i+$j]")
    }
    # Placket buttons are interior seam samples. Both coordinate bounds are valid there.
    $s=$s.Replace('seamBorderTypes[2 * i] != BorderType::None || seamBorderTypes[2 * i + 1] != BorderType::None,','seamCoords[i][0] >= 0 && seamCoords[i][1] >= 0 && seamCoords[i][0] <= surfResolutions[2*i]-2 && seamCoords[i][1] <= surfResolutions[2*i+1]-2,')
    if ($Locked) {
        # In the seam branch, the KKT null space acts *after* zeroing the
        # pin gradients. Projecting through the seams can move a pin again.
        # Include the fixed-control increments in C so Z also fixes them.
        $hook='SpMatData seamConstraintCoeffData;'
        if (-not $s.Contains($hook)) {throw 'Unknown KKT assembly'}
        $pins=@"
            if (!seamSummedCoeffs.empty())
            {
                for (const BSTargetInfo& info : this->targets) {
                    const UInt base = info.bsVertIndexOffset.value();
                    for (const UInt index : this->config.surfacesInfo[info.index].fixedNodes) {
                        std::unordered_map<UInt, Float> row;
                        row.emplace(base + index, Float(1));
                        seamSummedCoeffs.emplace_back(std::move(row));
                    }
                }
            }
            SpMatData seamConstraintCoeffData;
"@
        $s=$s.Replace($hook,$pins)
        # Keep partition of unity on unevenly sampled material boundaries.
        $s=$s.Replace('if (std::abs(coeff) > 1e-4)','if (std::abs(coeff) > 1e-12)')
        $s=$s.Replace('UInt qrRank = lu.rank();','lu.setThreshold(1.e-9); UInt qrRank = lu.rank();')
        $s=$s.Replace('Float prodMax = prod.cwiseAbs().maxCoeff();','Float prodMax = prod.size() ? prod.cwiseAbs().maxCoeff() : 0.;')
    }
    # Include reverse edge-face ordering. Skip upstream diagnostic loops over all prior pairs.
    $start=$s.IndexOf('// [edge-trig]',$s.IndexOf('void Solver::FilterSeamContacts'))
    $stop=$s.IndexOf('void Solver::NormalizeSeamCoordinates',$start)
    if ($start -lt 0 -or $stop -lt $start){throw 'Unknown solver source'}
    $s=$s.Substring(0,$start)+@"
                for (int k=0;k<2;++k)
                    for (UInt edgeIdx : involvedSurfEdges[k])
                        for (UInt trigIdx : involvedSurfTrigs[1-k])
                            this->contactMesh.edgeTrigFilterSet.emplace(IPC::compressPair(edgeIdx, trigIdx));
            }
        }
        BSIPC_WARN("Seam filter pairs: {} / {} / {}", contactMesh.pointTrigFilterSet.size(),contactMesh.edgeEdgeFilterSet.size(),contactMesh.edgeTrigFilterSet.size());
    }
"@ + $s.Substring($stop)
    if ($Threads -gt 0) {
        # Limit only this offline executable, leave desktop capacity free.
        $entry='#include "Solver.h"'
        if (-not $s.Contains($entry)) {throw 'Unknown Solver.cpp header'}
        $header=@"
#include "Solver.h"
#include <oneapi/tbb/global_control.h>
static oneapi::tbb::global_control fitLimit(oneapi::tbb::global_control::max_allowed_parallelism, $Threads);
"@
        $s=$s.Replace($entry,$header)
    }
    $s | Set-Content SolverLocal.cpp -Encoding utf8
    $files=Get-ChildItem src,ext/IPC -Recurse -Filter *.cpp | Where-Object { $_.Name -notin 'mesh.cpp','Solver.cpp' } | ForEach-Object FullName
    $files+= 'meshLocal.cpp','SolverLocal.cpp'
    $buildFiles = if ($ReuseObjects) { 'meshLocal.cpp','SolverLocal.cpp' } else { $files }
    & cl.exe /Isrc/Solver /nologo /c /O2 /bigobj /MP4 /MD /std:c++20 /EHsc /utf-8 /DNDEBUG /DBSIPC_RELEASE /DBSIPC_DISABLE_RENDERER /DBSIPC_WINDOWS /DNOMINMAX /Iext /Isrc /Iext/IPC /Isrc/Geometry/BSpline @buildFiles *> compileLocal.log
    if ($LASTEXITCODE){throw 'Check compileLocal.log'}
    $objects=$files | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_)+'.obj' }
    & link.exe /nologo "/out:dll/$exe.exe" @objects /libpath:lib/tbb/intel64/vc14 /libpath:lib/suitesparse tbb.lib amd.lib camd.lib colamd.lib ccolamd.lib cholmod.lib openblas.lib suitesparseconfig.lib kernel32.lib user32.lib shell32.lib
    if ($LASTEXITCODE){throw 'Link failed'}
} finally {Pop-Location}
