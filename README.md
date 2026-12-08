# Geo Quickstart — Hello World

A minimal, stateless ASP.NET Core **.NET 10 Razor Pages** sample. The homepage prominently
automatically reports the Azure App Service hosting region of the responding instance, not the visitor's
location. No database, JavaScript build, CDN, or third-party packages are required.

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

## Contributing

This project welcomes contributions and suggestions.  Most contributions require you to agree to a
Contributor License Agreement (CLA) declaring that you have the right to, and actually do, grant us
the rights to use your contribution. For details, visit [Contributor License Agreements](https://cla.opensource.microsoft.com).

When you submit a pull request, a CLA bot will automatically determine whether you need to provide
a CLA and decorate the PR appropriately (e.g., status check, comment). Simply follow the instructions
provided by the bot. You will only need to do this once across all repos using our CLA.

This project has adopted the [Microsoft Open Source Code of Conduct](https://opensource.microsoft.com/codeofconduct/).
For more information see the [Code of Conduct FAQ](https://opensource.microsoft.com/codeofconduct/faq/) or
contact [opencode@microsoft.com](mailto:opencode@microsoft.com) with any additional questions or comments.
    
## Trademarks

This project may contain trademarks or logos for projects, products, or services. Authorized use of Microsoft trademarks or logos is subject to and must follow [Microsoft's Trademark & Brand Guidelines](https://www.microsoft.com/en-us/legal/intellectualproperty/trademarks/usage/general). Use of Microsoft trademarks or logos in modified versions of this project must not cause confusion or imply Microsoft sponsorship. Any use of third-party trademarks or logos are subject to those third-party's policies.