using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Transfers;
using VehicleManagementDM.Api.Features.Trips;

namespace VehicleManagementDM.Api.Features.Accounts;

/// <summary>
/// Profiles (roadmap part 6): the account, when the person last used their app and which version, their activity this
/// GST month and all time, and their latest trips and transfers. What counts as activity depends on the role
/// (<see cref="ProfileStats"/>).
/// </summary>
public sealed class ProfileService(AppDbContext db, TripQueries trips, TransferService transfers, TimeProvider timeProvider)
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
            .Where(u => u.Id == id && (role == null || u.Role == role))
            .Select(u => new
            {
                u.Id,
                u.LoginId,
                u.Role,
                u.FullName,
                u.Mobile,
                u.Email,
                u.LicenceNumber,
                u.PhotoFileName,
                u.IsActive,
                u.CreatedAtUtc,
                u.FailedLoginCount,
                u.LockoutEndUtc,
                Seen = db.UserAppVersions.Where(v => v.UserId == u.Id).Select(v => new { v.Version, v.SeenAtUtc }).FirstOrDefault(),
                IsBusy = db.BusyStaffIds().Contains(u.Id),
            })
            .SingleOrDefaultAsync(cancellationToken)
            ?? throw new NotFoundException(role switch
            {
                UserRole.Staff => "Staff member not found.",
                UserRole.Admin => "Admin not found.",
                _ => "Your account was not found.",
            });

        var (monthStart, monthEnd) = trips.CurrentMonthUtc();
        var isStaff = user.Role == UserRole.Staff;
        var thisMonth = isStaff
            ? await StaffStatsAsync(id, monthStart, monthEnd, cancellationToken)
            : await AdminStatsAsync(id, monthStart, monthEnd, cancellationToken);
        var allTime = isStaff
            ? await StaffStatsAsync(id, DateTime.MinValue, DateTime.MaxValue, cancellationToken)
            : await AdminStatsAsync(id, DateTime.MinValue, DateTime.MaxValue, cancellationToken);
        var recentTrips = isStaff
            ? await trips.LatestAsync(t => t.Segments.Any(s => s.StaffId == id), RecentCount, cancellationToken)
            : await trips.LatestAsync(t => t.EndedByUserId == id, RecentCount, cancellationToken, byEnd: true);
        var recentTransfers = isStaff
            ? await transfers.LatestAsync(t => t.DriverId == id, RecentCount, cancellationToken)
            : await transfers.LatestAsync(t => t.CreatedByUserId == id, RecentCount, cancellationToken);

        var now = timeProvider.GetUtcNow().UtcDateTime;
        return new ProfileResponse(
            user.Id,
            user.LoginId,
            user.Role,
            user.FullName,
            user.Mobile,
            user.Email,
            user.LicenceNumber,
            user.PhotoFileName is null ? null : FileStore.Url(FileKind.StaffPhoto, user.PhotoFileName),
            user.IsActive,
            isStaff && user.IsBusy,
            user.CreatedAtUtc,
            user.Seen?.SeenAtUtc,
            user.Seen?.Version,
            withLockout ? new AccountLockout(user.FailedLoginCount, user.LockoutEndUtc > now ? user.LockoutEndUtc : null) : null,
            thisMonth,
            allTime,
            recentTrips,
            recentTransfers);
    }

    /// <summary>Trips and transfers count when they overlap [start, end), as hours do (BR-06).</summary>
    private async Task<ProfileStats> StaffStatsAsync(int id, DateTime start, DateTime end, CancellationToken cancellationToken)
    {
        var tripCount = await db.TripSegments
            .Where(s => s.StaffId == id && s.StartedAtUtc < end && (s.EndedAtUtc == null || s.EndedAtUtc > start))
            .Select(s => s.TripId)
            .Distinct()
            .CountAsync(cancellationToken);
        var transferCount = await db.Transfers.CountAsync(
            t => t.DepartedByUserId == id && t.DepartedAtUtc < end && (t.ArrivedAtUtc == null || t.ArrivedAtUtc > start),
            cancellationToken);
        var seconds = await trips.SegmentSecondsAsync(id, start, end, cancellationToken);
        var requests = await db.TripRequests.CountAsync(
            r => r.RequestedByUserId == id && r.CreatedAtUtc >= start && r.CreatedAtUtc < end,
            cancellationToken);
        return new ProfileStats(tripCount, transferCount, seconds, requests);
    }

    /// <summary>Requests closed because their trip ended are not counted: the admin didn't act on them.</summary>
    private async Task<ProfileStats> AdminStatsAsync(int id, DateTime start, DateTime end, CancellationToken cancellationToken)
    {
        var tripCount = await db.Trips.CountAsync(
            t => t.EndedByUserId == id && t.EndedAtUtc >= start && t.EndedAtUtc < end,
            cancellationToken);
        var transferCount = await db.Transfers.CountAsync(
            t => t.CreatedByUserId == id && t.CreatedAtUtc >= start && t.CreatedAtUtc < end,
            cancellationToken);
        var requests = await db.TripRequests.CountAsync(
            r => r.HandledByUserId == id
                && (r.Status == TripRequestStatus.Done || r.Status == TripRequestStatus.Dismissed)
                && r.HandledAtUtc >= start && r.HandledAtUtc < end,
            cancellationToken);
        return new ProfileStats(tripCount, transferCount, 0, requests);
    }
}
