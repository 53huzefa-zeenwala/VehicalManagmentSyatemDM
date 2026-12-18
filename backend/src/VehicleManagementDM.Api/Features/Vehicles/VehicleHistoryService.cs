using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Features.Vehicles;

/// <summary>
/// One vehicle's history, newest first (VEH-05): its trips and admin changes to it (status, location, details) from
/// the audit log (D-045).
/// </summary>
public sealed class VehicleHistoryService(AppDbContext db, TimeProvider timeProvider)
{
    public async Task<PagedResult<VehicleHistoryEntry>> HistoryAsync(int vehicleId, PageQuery page, CancellationToken cancellationToken)
    {
        if (!await db.Vehicles.AnyAsync(v => v.Id == vehicleId, cancellationToken))
        {
            throw new NotFoundException("Vehicle not found.");
        }

        var now = timeProvider.GetUtcNow().UtcDateTime;
        var trips = await db.Trips.AsNoTracking()
            .Where(t => t.VehicleId == vehicleId)
            .Select(t => new
            {
                t.Id,
                t.StartedAtUtc,
                t.EndedAtUtc,
                Origin = t.OriginLot.Name,
                t.MovedToOrigin,
                MovedFrom = t.MovedFromLot == null ? null : t.MovedFromLot.Name,
                StartedBy = t.StartedBy.FullName,
                EndedBy = t.EndedBy == null ? null : t.EndedBy.FullName,
                EndedByAdmin = t.EndedBy != null && t.EndedBy.Role == UserRole.Admin,
                Return = t.ReturnLot == null ? null : t.ReturnLot.Name,
            })
            .ToListAsync(cancellationToken);
        var changes = await db.AuditLogs.AsNoTracking()
            .Where(a => a.EntityType == "Vehicle" && a.EntityId == vehicleId)
            .Join(db.Users, a => a.UserId, u => u.Id, (a, u) => new { a.Action, a.AtUtc, a.AfterJson, Admin = u.FullName })
            .ToListAsync(cancellationToken);
        var lotNames = await db.ParkingLots.AsNoTracking().ToDictionaryAsync(l => l.Id, l => l.Name, cancellationToken);

        var entries = trips
            .Select(t => new VehicleHistoryEntry(
                t.StartedAtUtc,
                t.EndedAtUtc,
                "Trip",
                TripText(t.Origin, t.MovedToOrigin, t.MovedFrom, t.StartedBy, t.EndedBy, t.EndedByAdmin, t.Return),
                (long)((t.EndedAtUtc ?? now) - t.StartedAtUtc).TotalSeconds,
                t.Id))
            .Concat(changes.Select(c => new VehicleHistoryEntry(
                c.AtUtc,
                null,
                c.Action,
                DescribeChange(c.Action, c.Admin, c.AfterJson, lotNames),
                null,
                null)))
            .OrderByDescending(e => e.AtUtc)
            .ToList();

        return new PagedResult<VehicleHistoryEntry>(
            entries.Skip((page.Page - 1) * page.PageSize).Take(page.PageSize).ToList(),
            page.Page,
            page.PageSize,
            entries.Count);
    }

    /// <summary>
    /// "Out from Karama Lot by Ravi Sharma (moved from Al Qusais Lot) · in at Jebel Ali Lot by Omar Rashid", or
    /// "(still out)" while the trip is open.
    /// </summary>
    internal static string TripText(
        string origin, bool moved, string? movedFrom, string startedBy, string? endedBy, bool endedByAdmin, string? returnLot)
    {
        var text = $"Out from {origin} by {startedBy}";
        if (moved)
        {
            text += movedFrom is null ? " (was not at a lot)" : $" (moved from {movedFrom})";
        }

        if (endedBy is null)
        {
            return text + " (still out)";
        }

        var where = returnLot is null ? "not at a lot" : $"at {returnLot}";
        return endedByAdmin
            ? $"{text} · ended by admin {endedBy}, recorded {where}"
            : $"{text} · in {where} by {endedBy}";
    }

    /// <summary>
    /// Readable line for an admin change, from the audit entry's changed values (never the raw JSON: it would show
    /// internal fields such as the QR token).
    /// </summary>
    internal static string DescribeChange(string action, string admin, string? afterJson, IReadOnlyDictionary<int, string> lotNames)
    {
        var after = afterJson is null ? null : JsonNode.Parse(afterJson) as JsonObject;
        var status = after?["status"]?.GetValue<string>();
        var lotId = after?["currentLotId"]?.GetValue<int?>();
        var lotName = lotId.HasValue && lotNames.TryGetValue(lotId.Value, out var name) ? name : null;
        switch (action)
        {
            case "Create":
                return $"Added by {admin}";
            case "Delete":
                return $"Deleted by {admin}";
            case "StatusChange" when status is not null:
                return $"Status set to {Humanize(status).ToLowerInvariant()} by {admin}";
            case "LocationResolve":
                return lotName is null ? $"Location changed by {admin}" : $"Placed at {lotName} by {admin}";
            case "Update" when after is { Count: 1 } && after.ContainsKey("photoFileName"):
                return $"Photo changed by {admin}";
            case "Update" when after is { Count: > 0 }:
                var fields = after.Select(p => Humanize(p.Key).ToLowerInvariant()).Where(f => f != "qr token" && f != "photo file name");
                var list = string.Join(", ", fields);
                return list.Length == 0 ? $"Edited by {admin}" : $"Edited by {admin}: {list}";
            default:
                return $"{Humanize(action)} by {admin}";
        }
    }

    /// <summary>"UnderMaintenance" / "registrationNumber" → "Under maintenance" / "Registration number".</summary>
    private static string Humanize(string name)
    {
        var spaced = Regex.Replace(name, "(?<=[a-z])(?=[A-Z])", " ");
        return spaced.Length == 0 ? spaced : char.ToUpperInvariant(spaced[0]) + spaced[1..].ToLowerInvariant();
    }
}

/// <summary>
/// One history line. Kind: Trip, or an audit action (Create, Update, StatusChange, LocationResolve, Delete).
/// </summary>
public sealed record VehicleHistoryEntry(
    DateTime AtUtc,
    DateTime? EndedAtUtc,
    string Kind,
    string Description,
    long? DurationSeconds,
    int? TripId);
