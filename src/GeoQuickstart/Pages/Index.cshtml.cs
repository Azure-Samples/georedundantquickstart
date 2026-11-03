using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;

namespace GeoQuickstart.Pages;

[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public class IndexModel : PageModel
{
    public string Region { get; private set; } = "Region unavailable";
    public bool IsRegionAvailable { get; private set; }

    public void OnGet()
    {
        var hostingRegion = Environment.GetEnvironmentVariable("REGION_NAME");
        IsRegionAvailable = !string.IsNullOrWhiteSpace(hostingRegion);
        if (IsRegionAvailable)
        {
            Region = hostingRegion!.Trim();
        }

        // Intentional request-handler exception for the failure demonstration.
        throw new InvalidOperationException("Intentional homepage exception for failure demonstration.");
    }
}
