using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;
using VehicleManagementDM.Api.Features.Trips;

namespace VehicleManagementDM.Api.Features.Accounts;

/// <summary>
/// Profiles (roadmap part 6): the account, the guard's lot, when the person last used their app and which version,
/// their activity this GST month and all time, and their latest trips (<see cref="ProfileStats"/>).
/// </summary>
public sealed class ProfileService(AppDbContext db, TripQueries trips, TimeProvider timeProvider)
{
    private const int RecentCount = 5;

    /// <summary>The caller's own profile; no lock-out details (they are signed in).</summary>
    public Task<ProfileResponse> GetOwnAsync(int userId, CancellationToken cancellationToken) =>
        LoadAsync(userId, role: null, withLockout: false, cancellationToken);

    /// <summary>Someone's profile for an admin, with their lock-out state (not when the admin opens their own).</summary>
    public Task<ProfileResponse> GetAsync(int id, UserRole role, int viewerId, CancellationToken cancellationToken) =>
        LoadAsync(id, role, withLockout: id != viewerId, cancellationToken);

    private async Task<ProfileResponse> LoadAsync(int id, UserRole? role, bool withLockout, CancellationToken cancellationToken)
    {
        var user = await db.Users.AsNoTracking()
            .Where(u => u.Id == id && u.DeletedAtUtc == null && (role == null || u.Role == role))
            .Select(u => new
            {
                u.Id,
                u.LoginId,
                u.Role,
                u.FullName,
                u.Mobile,
                u.Email,
                u.PhotoFileName,
                Lot = u.Lot == null ? null : new LotRef(u.Lot.Id, u.Lot.Code, u.Lot.Name),
                u.IsActive,
                u.CreatedAtUtc,
                u.FailedLoginCount,
                u.LockoutEndUtc,
                Seen = db.UserAppVersions.Where(v => v.UserId == u.Id).Select(v => new { v.Version, v.SeenAtUtc }).FirstOrDefault(),
            })
            .SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(role switch
            {
                UserRole.Guard => "Guard not found.",
                UserRole.Admin => "Admin not found.",
                _ => "Your account was not found.",
            });

        var (monthStart, monthEnd) = trips.CurrentMonthUtc();
        var recentTrips = user.Role == UserRole.Guard
            ? await trips.LatestAsync(t => t.StartedByUserId == id || t.EndedByUserId == id, RecentCount, cancellationToken)
            : await trips.LatestAsync(t => t.EndedByUserId == id, RecentCount, cancellationToken, byEnd: true);

        var now = timeProvider.GetUtcNow().UtcDateTime;
        return new ProfileResponse(
            user.Id,
            user.LoginId,
            user.Role,
            user.FullName,
            user.Mobile,
            user.Email,
            user.PhotoFileName is null ? null : FileStore.Url(FileKind.PersonPhoto, user.PhotoFileName),
            user.Lot,
            user.IsActive,
            user.CreatedAtUtc,
            user.Seen?.SeenAtUtc,
            user.Seen?.Version,
            withLockout ? new AccountLockout(user.FailedLoginCount, user.LockoutEndUtc > now ? user.LockoutEndUtc : null) : null,
            await StatsAsync(id, monthStart, monthEnd, cancellationToken),
            await StatsAsync(id, DateTime.MinValue, DateTime.MaxValue, cancellationToken),
            recentTrips);
    }

    /// <summary>Trips started, and trips ended, by the person within [start, end).</summary>
    private async Task<ProfileStats> StatsAsync(int id, DateTime start, DateTime end, CancellationToken cancellationToken) =>
        new(
            await db.Trips.CountAsync(t => t.StartedByUserId == id && t.StartedAtUtc >= start && t.StartedAtUtc < end, cancellationToken),
            await db.Trips.CountAsync(t => t.EndedByUserId == id && t.EndedAtUtc >= start && t.EndedAtUtc < end, cancellationToken));
}
