using LittleBloom.Application.Auth;
using LittleBloom.Application.Experiments;
using LittleBloom.Infrastructure.Persistence;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;

namespace LittleBloom.Tests.Integration;

/// <summary>
/// Runs the real API against a real, throwaway SQL Server database on LocalDB
/// ("(localdb)\MSSQLLocalDB", installed with Visual Studio). Each test run gets its own database
/// LittleBloom_Test_&lt;random&gt;: created with the migrations, seeded with the dev staff, deleted at the end.
/// Nothing touches the LittleBloom database used for development.
/// </summary>
public sealed class DbApiFactory : WebApplicationFactory<Program>, IAsyncLifetime
{
    public string DatabaseName { get; } = "LittleBloom_Test_" + Guid.NewGuid().ToString("N")[..12];

    public string ConnectionString =>
        $"Server=(localdb)\\MSSQLLocalDB;Database={DatabaseName};Trusted_Connection=True;TrustServerCertificate=True";

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.ConfigureTestServices(services =>
        {
            // Swap the database: remove the registration made from appsettings.json and add the test one.
            var old = services.Where(d =>
                    d.ServiceType == typeof(DbContextOptions<AppDbContext>) ||
                    (d.ServiceType.IsGenericType &&
                     d.ServiceType.Name.StartsWith("IDbContextOptionsConfiguration", StringComparison.Ordinal) &&
                     d.ServiceType.GenericTypeArguments[0] == typeof(AppDbContext)))
                .ToList();
            foreach (var descriptor in old) services.Remove(descriptor);
            services.AddDbContext<AppDbContext>(o => o.UseSqlServer(ConnectionString));

            // Dev sign-in code 000000 and the experiment endpoints, as in Development.
            // The tests sign in far more often than the 5 codes per 10 minutes a real phone may ask for.
            services.AddSingleton(new AuthOptions { AcceptDevCode = true, MaxOtpRequestsPer10Min = 10_000 });
            services.AddSingleton(new ExperimentOptions { Enabled = true });
        });
    }

    public async Task InitializeAsync()
    {
        using var scope = Services.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
        await db.Database.MigrateAsync();
        await DevDataSeeder.SeedAsync(db, NullLogger.Instance);
    }

    async Task IAsyncLifetime.DisposeAsync()
    {
        using (var scope = Services.CreateScope())
        {
            var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            await db.Database.EnsureDeletedAsync();
        }

        await base.DisposeAsync();
    }
}

/// <summary>
/// [Fact] that only runs on Windows, where LocalDB exists. Elsewhere (e.g. a Mac) it shows as skipped.
/// Set LITTLEBLOOM_SKIP_DB_TESTS=1 to skip them on Windows too.
/// </summary>
public sealed class DbFactAttribute : FactAttribute
{
    public DbFactAttribute()
    {
        if (!OperatingSystem.IsWindows())
            Skip = "Needs SQL Server LocalDB (Windows only).";
        else if (Environment.GetEnvironmentVariable("LITTLEBLOOM_SKIP_DB_TESTS") == "1")
            Skip = "LITTLEBLOOM_SKIP_DB_TESTS=1";
    }
}
