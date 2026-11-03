# Geo Quickstart — Hello World

A minimal, stateless ASP.NET Core **.NET 10 Razor Pages** sample. The homepage prominently
automatically reports the Azure App Service hosting region of the responding instance, not the visitor's
location. No database, JavaScript build, CDN, or third-party packages are required.

> **Intentional exception demonstration:** the homepage handler currently throws
> `InvalidOperationException`, preventing page rendering. In Production, GET and HEAD
> return HTTP 500 with empty bodies; startup and static assets remain functional.
> Normal homepage-success tests are expected to fail. Remove the intentional `throw`
> and its comment in `src\GeoQuickstart\Pages\Index.cshtml.cs` to restore normal behavior,
> then rebuild. This local change does not deploy anything.

## Run locally

Prerequisite: the .NET 10 SDK.

From the project root in PowerShell:

```powershell
dotnet run --project .\src\GeoQuickstart --no-launch-profile -- --urls http://localhost:5000
```

Open `http://localhost:5000`. Without Azure App Service's nonblank hosting-region metadata,
the page says **Region unavailable**. This means the region is unknown, not proof
that the app is running locally.

## Automatic Azure App Service hosting-region detection

**No manual region configuration is needed on Azure App Service.** The platform
supplies the read-only **`REGION_NAME`** runtime environment variable with the app's
region. The app reads it directly using `Environment.GetEnvironmentVariable`, not
ASP.NET Core configuration. JSON settings and command-line configuration cannot
override this lookup.

The exact platform value (for example, `westus2`) is displayed after trimming
surrounding whitespace; it is not mapped to an invented display name.
Missing/whitespace metadata produces **Region unavailable**. Razor HTML-encodes
the displayed value. This uses platform-provided hosting metadata, not a
manually authored per-region deployment label or visitor geolocation.

The legacy `Deployment:Region` / `Deployment__Region` setting is **ignored**, even
if it still says `East Asia`. Operators may remove that obsolete setting, but no
Azure setting change is required for this code. Deploy the updated application
to the intended target for the new behavior to take effect.

### Two independent local simulations

These process-specific variables only **simulate** App Service metadata locally.
They do not detect a local machine's geography or deploy anything to Azure.
On App Service, let Azure supply `REGION_NAME`; do not manually configure it.

Build once:

```powershell
dotnet build .\src\GeoQuickstart
```

In **terminal A**, from the project root:

```powershell
$env:REGION_NAME = "eastus"
dotnet run --project .\src\GeoQuickstart --no-build --no-launch-profile -- --urls http://localhost:5001
```

In **terminal B**, also from the project root:

```powershell
$env:REGION_NAME = "westus2"
dotnet run --project .\src\GeoQuickstart --no-build --no-launch-profile -- --urls http://localhost:5002
```

Visit each address to see a different simulated region. Stop each with Ctrl+C.
To clear the simulation in that terminal, run `Remove-Item Env:REGION_NAME`.

## Geo-redundancy boundaries

These local instances only demonstrate independent simulated metadata. Real geo redundancy
requires deploying instances in multiple regions behind suitable routing, with health
probes and failover policies configured in that infrastructure. **This application does
not implement routing, failover, or cloud infrastructure.** It keeps no application state.

The homepage returns `Cache-Control: no-store, no-cache` and `Pragma: no-cache`.
Keep response caching disabled for this page in your routing/CDN layer so a cached
response cannot misrepresent which origin served a request. A refresh does not
guarantee a different region: routing affinity and policy belong to your infrastructure.
The local commands use HTTP; configure production HTTPS at the appropriate hosting layer.

## Validate

Run the focused live-HTTP checks with **PowerShell 7** and the .NET 10 SDK:

```powershell
pwsh -File .\tests\Verify-Quickstart.ps1
```

The script builds the app, starts isolated local processes on available loopback ports,
and checks absent/whitespace platform metadata, trimming, two simultaneous simulated
regions with conflicting legacy settings, legacy-only fallback, HTML escaping,
no-store headers (including HEAD), and the local stylesheet. It stops every process it
starts, including on failure. No test packages are installed.

## Microsoft references

- [Azure App Service app environment metadata (`REGION_NAME`)](https://learn.microsoft.com/en-us/azure/app-service/reference-app-settings#app-environment)
- [ASP.NET Core configuration (.NET 10)](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/configuration/?view=aspnetcore-10.0)
- [ASP.NET Core runtime environments (.NET 10)](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/environments?view=aspnetcore-10.0)
- [Response caching and cache-control headers](https://learn.microsoft.com/en-us/aspnet/core/performance/caching/response?view=aspnetcore-10.0)
