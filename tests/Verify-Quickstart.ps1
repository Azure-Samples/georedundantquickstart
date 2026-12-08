# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

#Requires -Version 7.0
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $root 'src\GeoQuickstart'
$assembly = Join-Path $project 'bin\Verification\net10.0\GeoQuickstart.dll'
$instances = [System.Collections.Generic.List[object]]::new()
$checks = 0

function Assert-That([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw "FAIL: $Message" }
    $script:checks++
}

function Start-Sample(
    [AllowNull()][string] $Region,
    [switch] $Unconfigured,
    [string] $LegacyRegion,
    [string] $ConfigurationRegion
) {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $listener.Stop()

    $info = [System.Diagnostics.ProcessStartInfo]::new('dotnet')
    $info.WorkingDirectory = $project
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.ArgumentList.Add($assembly)
    $info.ArgumentList.Add('--urls')
    $info.ArgumentList.Add("http://127.0.0.1:$port")
    $info.Environment.Remove('Deployment__Region') | Out-Null
    $info.Environment.Remove('Deployment:Region') | Out-Null
    $info.Environment.Remove('REGION_NAME') | Out-Null
    if (-not $Unconfigured) { $info.Environment['REGION_NAME'] = $Region }
    if ($LegacyRegion) { $info.Environment['Deployment__Region'] = $LegacyRegion }
    if ($ConfigurationRegion) {
        $info.ArgumentList.Add('--REGION_NAME')
        $info.ArgumentList.Add($ConfigurationRegion)
    }
    $info.Environment['DOTNET_ENVIRONMENT'] = 'Production'
    $info.Environment['ASPNETCORE_ENVIRONMENT'] = 'Production'
    $info.Environment['Logging__LogLevel__Default'] = 'Warning'
    $info.Environment['Logging__LogLevel__Microsoft.Hosting.Lifetime'] = 'Warning'

    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $info
    if (-not $process.Start()) { throw 'Could not start sample.' }
    $instance = [pscustomobject]@{
        Process = $process
        Url = "http://127.0.0.1:$port"
        Output = $process.StandardOutput.ReadToEndAsync()
        Errors = $process.StandardError.ReadToEndAsync()
    }
    $instances.Add($instance)

    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        if ($process.HasExited) {
            throw "Sample exited: $($instance.Errors.GetAwaiter().GetResult()) $($instance.Output.GetAwaiter().GetResult())"
        }
        try {
            $response = Invoke-WebRequest $instance.Url -NoProxy -TimeoutSec 2
            if ($response.StatusCode -eq 200) { return $instance }
        }
        catch { Start-Sleep -Milliseconds 150 }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "Sample did not become responsive at $($instance.Url)."
}

function Assert-Page($Instance, [string] $ExpectedRegion) {
    $response = Invoke-WebRequest $Instance.Url -NoProxy -TimeoutSec 5
    Assert-That ($response.StatusCode -eq 200) "$($Instance.Url) returns HTTP 200"
    Assert-That (($response.Headers['Content-Type'] -join ',') -like 'text/html*') 'Homepage is HTML'
    Assert-That ($response.Content.Contains('<h1 id="hello-heading">Hello World')) 'Homepage greets the visitor'
    Assert-That ($response.Content.Contains("<p id=`"serving-region`" class=`"region-value`">$ExpectedRegion</p>")) "Rendered serving region is $ExpectedRegion"
    Assert-That ($response.Content.Contains("<p class=`"intro`">Good morning $ExpectedRegion</p>")) "Morning greeting uses the rendered hosting region: $ExpectedRegion"
    $cacheControl = $response.Headers['Cache-Control'] -join ','
    Assert-That ($cacheControl -match '\bno-store\b') 'Homepage forbids storage'
    Assert-That ($cacheControl -match '\bno-cache\b') 'Homepage forbids cache reuse'
    Assert-That (($response.Headers['Pragma'] -join ',') -match 'no-cache') 'Legacy cache header is set'
    return $response.Content
}

try {
    dotnet build (Join-Path $project 'GeoQuickstart.csproj') --output (Split-Path $assembly -Parent) --nologo --verbosity quiet
    if ($LASTEXITCODE -ne 0) { throw 'dotnet build failed.' }

    $fallback = Start-Sample -Unconfigured -ConfigurationRegion 'Not platform metadata'
    $html = Assert-Page $fallback 'Region unavailable'
    Assert-That ($html.Contains('hosting-region metadata is unavailable. No location is assumed')) 'Missing metadata is explained honestly'
    Assert-That (-not $html.Contains('Local / region not configured')) 'Fallback does not claim local hosting'
    Write-Host 'PASS: missing region fallback'

    $blank = Start-Sample -Region '   ' -LegacyRegion 'East Asia'
    $null = Assert-Page $blank 'Region unavailable'
    Write-Host 'PASS: whitespace region fallback'

    $legacy = Start-Sample -Unconfigured -LegacyRegion 'East Asia'
    $null = Assert-Page $legacy 'Region unavailable'
    Write-Host 'PASS: legacy setting alone cannot supply a location'

    $east = Start-Sample -Region ' eastus ' -LegacyRegion 'East Asia'
    $west = Start-Sample -Region ' westus2 ' -LegacyRegion 'East Asia' -ConfigurationRegion 'Not platform metadata'
    $eastHtml = Assert-Page $east 'eastus'
    $westHtml = Assert-Page $west 'westus2'
    Assert-That (-not $eastHtml.Contains('>westus2</p>')) 'East response is independent of West metadata'
    Assert-That (-not $westHtml.Contains('>eastus</p>')) 'West response is independent of East metadata'
    Assert-That (-not $eastHtml.Contains('East Asia') -and -not $westHtml.Contains('East Asia')) 'Both instances ignore the conflicting legacy setting'
    Assert-That ($westHtml.Contains('Hosting region reported automatically by Azure App Service through platform-provided')) 'Platform metadata is explained'
    Write-Host "PASS: simultaneous simulated instances at $($east.Url) (eastus) and $($west.Url) (westus2), trimmed and ignoring legacy/configuration overrides"

    $payload = '<script>alert("region")</script> & <b>West</b>'
    $escaped = Start-Sample -Region $payload
    $encoded = '&lt;script&gt;alert(&quot;region&quot;)&lt;/script&gt; &amp; &lt;b&gt;West&lt;/b&gt;'
    $html = Assert-Page $escaped $encoded
    Assert-That (-not $html.Contains($payload)) 'Raw region markup cannot become HTML'
    Assert-That (-not $html.Contains('<script>')) 'Region cannot inject a script element'
    Write-Host 'PASS: Razor HTML escaping'

    $head = Invoke-WebRequest $east.Url -Method Head -NoProxy -TimeoutSec 5
    Assert-That ($head.StatusCode -eq 200) 'HEAD succeeds'
    Assert-That (($head.Headers['Cache-Control'] -join ',') -match '\bno-store\b') 'HEAD also forbids storage'
    Assert-That (($head.Headers['Cache-Control'] -join ',') -match '\bno-cache\b') 'HEAD also forbids cache reuse'
    Assert-That (($head.Headers['Pragma'] -join ',') -match 'no-cache') 'HEAD legacy cache header is set'
    $stylesheet = [regex]::Match($eastHtml, '<link rel="stylesheet" href="([^"]+)"')
    Assert-That ($stylesheet.Success) 'Homepage references a stylesheet'
    $cssUrl = [Uri]::new([Uri]$east.Url, $stylesheet.Groups[1].Value).AbsoluteUri
    $css = Invoke-WebRequest $cssUrl -NoProxy -TimeoutSec 5
    Assert-That ($css.StatusCode -eq 200 -and $css.Content -match '\.region-card') 'Local stylesheet is served'
    Assert-That (($css.Headers['Content-Type'] -join ',') -like 'text/css*') 'Stylesheet has CSS content type'
    Write-Host "PASS: $checks assertions; build, response content, no-store GET/HEAD, and local CSS."
}
finally {
    foreach ($instance in $instances) {
        $process = $instance.Process
        if (-not $process.HasExited) {
            Stop-Process -Id $process.Id -Force
            $process.WaitForExit()
        }
        $process.Dispose()
    }
    Write-Host "Cleaned up $($instances.Count) sample processes."
}
