using System.Linq.Expressions;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Database;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Paging;
using VehicleManagementDM.Api.Common.Storage;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Features.Lots.Dtos;

namespace VehicleManagementDM.Api.Features.Accounts;

/// <summary>
/// Guard and admin accounts (STF-01..02, AUTH-03..07, D-072). Deleted accounts (D-082) keep their row, so trips and the
/// audit log still name them, but are left out of everything here. Deactivation, deletion and password resets rotate
/// the security stamp, which ends every session at once (AUTH-07).
/// </summary>
public sealed class AccountService(
    AppDbContext db,
    LoginIdGenerator loginIdGenerator,
    FileStore fileStore,
    TimeProvider timeProvider)
{
    private static readonly Expression<Func<User, GuardResponse>> ToGuard = u => new GuardResponse(
        u.Id,
        u.LoginId,
        u.FullName,
        u.Mobile,
        u.Email,
        u.PhotoFileName == null ? null : FileStore.Url(FileKind.PersonPhoto, u.PhotoFileName),
        u.Lot == null ? null : new LotRef(u.Lot.Id, u.Lot.Code, u.Lot.Name),
        u.IsActive,
        u.CreatedAtUtc,
        u.RowVersion);

    private static readonly Expression<Func<User, AdminResponse>> ToAdmin = u => new AdminResponse(
        u.Id,
        u.LoginId,
        u.FullName,
        u.Mobile,
        u.Email,
        u.PhotoFileName == null ? null : FileStore.Url(FileKind.PersonPhoto, u.PhotoFileName),
        u.IsActive,
        u.CreatedAtUtc,
        u.RowVersion);

    // ----- Guards -----

    public Task<PagedResult<GuardResponse>> ListGuardsAsync(GuardQuery query, CancellationToken cancellationToken)
    {
        var guards = db.Users.AsNoTracking().Where(u => u.Role == UserRole.Guard && u.DeletedAtUtc == null);
        if (!string.IsNullOrWhiteSpace(query.Search))
        {
            var text = query.Search.Trim();
            guards = guards.Where(u => u.FullName.Contains(text) || u.LoginId.Contains(text) || u.Mobile.Contains(text));
        }

        if (query.IsActive is { } isActive)
        {
            guards = guards.Where(u => u.IsActive == isActive);
        }

        if (query.LotId is { } lotId)
        {
            guards = guards.Where(u => u.LotId == lotId);
        }

        return guards.OrderBy(u => u.FullName).ThenBy(u => u.LoginId).Select(ToGuard).ToPageAsync(query, cancellationToken);
    }

    public async Task<GuardResponse> GetGuardAsync(int id, CancellationToken cancellationToken) =>
        await db.Users.AsNoTracking().Where(u => u.Id == id && u.Role == UserRole.Guard && u.DeletedAtUtc == null).Select(ToGuard).SingleOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Guard not found.");

    public async Task<GuardResponse> CreateGuardAsync(CreateGuardRequest request, CancellationToken cancellationToken)
    {
        var user = new User { Role = UserRole.Guard };
        await ApplyGuardAsync(user, request, cancellationToken);
        await CreateAsync(user, request.Password, cancellationToken);
        return await GetGuardAsync(user.Id, cancellationToken);
    }

    public async Task<GuardResponse> UpdateGuardAsync(int id, UpdateGuardRequest request, CancellationToken cancellationToken)
    {
        var user = await FindAsync(id, UserRole.Guard, cancellationToken);
        db.ExpectRowVersion(user, request.RowVersion);
        await ApplyGuardAsync(user, request, cancellationToken);
        await db.SaveChangesAsync(cancellationToken);
        return await GetGuardAsync(id, cancellationToken);
    }

    // ----- Admins -----

    public async Task<IReadOnlyList<AdminResponse>> ListAdminsAsync(CancellationToken cancellationToken) =>
        await db.Users.AsNoTracking()
            .Where(u => u.Role == UserRole.Admin && u.DeletedAtUtc == null)
            .OrderBy(u => u.FullName)
            .Select(ToAdmin)
            .ToListAsync(cancellationToken);

    public async Task<AdminResponse> GetAdminAsync(int id, CancellationToken cancellationToken) =>
        await db.Users.AsNoTracking().Where(u => u.Id == id && u.Role == UserRole.Admin && u.DeletedAtUtc == null).Select(ToAdmin).SingleOrDefaultAsync(cancellationToken)
        ?? throw new NotFoundException("Admin not found.");

    public async Task<AdminResponse> CreateAdminAsync(CreateAdminRequest request, CancellationToken cancellationToken)
    {
        var user = new User { Role = UserRole.Admin };
        ApplyAccount(user, request);
        await CreateAsync(user, request.Password, cancellationToken);
        return await GetAdminAsync(user.Id, cancellationToken);
    }

    public async Task<AdminResponse> UpdateAdminAsync(int id, UpdateAdminRequest request, CancellationToken cancellationToken)
    {
        var user = await FindAsync(id, UserRole.Admin, cancellationToken);
        db.ExpectRowVersion(user, request.RowVersion);
        ApplyAccount(user, request);
        await db.SaveChangesAsync(cancellationToken);
        return await GetAdminAsync(id, cancellationToken);
    }

    // ----- Shared -----

    /// <summary>Deactivates or reactivates an account; deactivation ends its sessions at once (AUTH-07).</summary>
    public async Task SetStatusAsync(int id, UserRole role, AccountStatusRequest request, int actingUserId, CancellationToken cancellationToken)
    {
        var user = await FindAsync(id, role, cancellationToken);
        db.ExpectRowVersion(user, request.RowVersion);
        if (!request.IsActive && id == actingUserId)
        {
            throw new ConflictException(ErrorCodes.CannotDeactivateSelf, "Not allowed", "You can't deactivate your own account.");
        }

        if (user.IsActive != request.IsActive)
        {
            user.IsActive = request.IsActive;
            user.SecurityStamp = User.NewSecurityStamp();
            await ForgetPhonesAsync(user.Id, cancellationToken);
        }

        await db.SaveChangesAsync(cancellationToken);
    }

    /// <summary>
    /// Deletes an account (D-082): it can't sign in (as if it never existed), is signed out everywhere, its phones stop
    /// getting push, and a guard leaves their lot. Admins can't delete themselves or the last active admin; admin deletes
    /// take one lock, so two admins deleting each other at the same moment can't both succeed.
    /// </summary>
    public async Task DeleteAsync(int id, UserRole role, int actingUserId, CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        if (role == UserRole.Admin)
        {
            await db.LockAsync(cancellationToken, AppLocks.AdminAccounts);
        }

        var user = await FindAsync(id, role, cancellationToken);
        if (id == actingUserId)
        {
            throw new ConflictException(ErrorCodes.CannotDeleteSelf, "Not allowed", "You can't delete your own account.");
        }

        if (role == UserRole.Admin
            && user.IsActive
            && !await db.Users.AnyAsync(u => u.Role == UserRole.Admin && u.IsActive && u.DeletedAtUtc == null && u.Id != id, cancellationToken))
        {
            throw new ConflictException(
                ErrorCodes.LastAdmin,
                "Last admin",
                $"{user.FullName} is the last active admin. Add or reactivate another admin first.");
        }

        user.DeletedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        user.IsActive = false;
        user.LotId = null;
        user.SecurityStamp = User.NewSecurityStamp();
        await ForgetPhonesAsync(user.Id, cancellationToken);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
    }

    /// <summary>Sets a new password, unlocks the account and ends its sessions (AUTH-05, AUTH-07).</summary>
    public async Task ResetPasswordAsync(int id, UserRole role, string newPassword, CancellationToken cancellationToken)
    {
        var user = await FindAsync(id, role, cancellationToken);
        user.Password = newPassword;
        user.SecurityStamp = User.NewSecurityStamp();
        user.FailedLoginCount = 0;
        user.LockoutEndUtc = null;
        await ForgetPhonesAsync(user.Id, cancellationToken);
        await db.SaveChangesAsync(cancellationToken);
    }

    /// <summary>
    /// Ended sessions also stop push to the account's phones (D-061), in the same save: a lost or shared phone
    /// must not keep showing trip details on its lock screen. The person's phone registers again at next sign-in.
    /// </summary>
    private async Task ForgetPhonesAsync(int userId, CancellationToken cancellationToken) =>
        db.DeviceTokens.RemoveRange(await db.DeviceTokens.Where(t => t.UserId == userId).ToListAsync(cancellationToken));

    /// <summary>Stores a new guard photo (up to 20 MB, JPEG or PNG) and removes the old one (D-034).</summary>
    public async Task<GuardResponse> SetGuardPhotoAsync(int id, Stream content, CancellationToken cancellationToken)
    {
        await SetPhotoAsync(id, UserRole.Guard, content, cancellationToken);
        return await GetGuardAsync(id, cancellationToken);
    }

    /// <summary>Same for an admin's photo (profiles, roadmap part 6). People's photos share one folder.</summary>
    public async Task<AdminResponse> SetAdminPhotoAsync(int id, Stream content, CancellationToken cancellationToken)
    {
        await SetPhotoAsync(id, UserRole.Admin, content, cancellationToken);
        return await GetAdminAsync(id, cancellationToken);
    }

    /// <summary>The caller's own photo, from their profile in either app (D-068).</summary>
    public async Task SetOwnPhotoAsync(int userId, Stream content, CancellationToken cancellationToken) =>
        await SetPhotoAsync(await FindOwnAsync(userId, cancellationToken), content, cancellationToken);

    /// <summary>Removes a guard's photo; they show initials again (D-068).</summary>
    public async Task<GuardResponse> RemoveGuardPhotoAsync(int id, CancellationToken cancellationToken)
    {
        await RemovePhotoAsync(await FindAsync(id, UserRole.Guard, cancellationToken), cancellationToken);
        return await GetGuardAsync(id, cancellationToken);
    }

    public async Task<AdminResponse> RemoveAdminPhotoAsync(int id, CancellationToken cancellationToken)
    {
        await RemovePhotoAsync(await FindAsync(id, UserRole.Admin, cancellationToken), cancellationToken);
        return await GetAdminAsync(id, cancellationToken);
    }

    public async Task RemoveOwnPhotoAsync(int userId, CancellationToken cancellationToken) =>
        await RemovePhotoAsync(await FindOwnAsync(userId, cancellationToken), cancellationToken);

    private async Task SetPhotoAsync(int id, UserRole role, Stream content, CancellationToken cancellationToken) =>
        await SetPhotoAsync(await FindAsync(id, role, cancellationToken), content, cancellationToken);

    private async Task SetPhotoAsync(User user, Stream content, CancellationToken cancellationToken)
    {
        var previous = user.PhotoFileName;
        await fileStore.SaveAsync(FileKind.PersonPhoto, content, async name =>
        {
            user.PhotoFileName = name;
            await db.SaveChangesAsync(cancellationToken);
        }, cancellationToken);

        if (previous is not null)
        {
            fileStore.Delete(FileKind.PersonPhoto, previous);
        }
    }

    /// <summary>The file goes only after the database no longer points at it, like a replaced photo.</summary>
    private async Task RemovePhotoAsync(User user, CancellationToken cancellationToken)
    {
        var previous = user.PhotoFileName;
        if (previous is null)
        {
            return;
        }

        user.PhotoFileName = null;
        await db.SaveChangesAsync(cancellationToken);
        fileStore.Delete(FileKind.PersonPhoto, previous);
    }

    private async Task<User> FindOwnAsync(int userId, CancellationToken cancellationToken) =>
        await db.Users.SingleOrDefaultAsync(u => u.Id == userId, cancellationToken)
        ?? throw new NotFoundException("Account not found.");

    private async Task<User> FindAsync(int id, UserRole role, CancellationToken cancellationToken) =>
        await db.Users.SingleOrDefaultAsync(u => u.Id == id && u.Role == role && u.DeletedAtUtc == null, cancellationToken)
        ?? throw new NotFoundException(role == UserRole.Guard ? "Guard not found." : "Admin not found.");

    /// <summary>Issues the login ID and saves the account in one transaction (D-011, D-037).</summary>
    private async Task CreateAsync(User user, string password, CancellationToken cancellationToken)
    {
        await using var transaction = await db.Database.BeginTransactionAsync(cancellationToken);
        user.LoginId = await loginIdGenerator.NextAsync(user.Role, cancellationToken);
        user.Password = password;
        db.Users.Add(user);
        await db.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);
    }

    private static void ApplyAccount(User user, AccountRequest request)
    {
        user.FullName = Text.Clean(request.FullName);
        user.Mobile = request.Mobile.Trim();
        user.Email = Text.CleanOptional(request.Email)?.ToLowerInvariant();
    }

    /// <summary>The lot must exist, and be active when it is newly given (an inactive lot can't be used, LOT-07).</summary>
    private async Task ApplyGuardAsync(User user, GuardRequest request, CancellationToken cancellationToken)
    {
        ApplyAccount(user, request);
        if (user.LotId == request.LotId)
        {
            return;
        }

        var lotActive = await db.ParkingLots
            .Where(l => l.Id == request.LotId && l.DeletedAtUtc == null)
            .Select(l => (bool?)l.IsActive)
            .SingleOrDefaultAsync(cancellationToken);
        if (lotActive != true)
        {
            throw BadRequestException.ForField("lotId", lotActive is null ? "This parking lot doesn't exist." : "This parking lot is inactive. Pick an active one.");
        }

        user.LotId = request.LotId;
    }
}
