using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using VehicleManagementDM.Api.Common.Auth;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Common.Validation;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Entities;
using VehicleManagementDM.Api.Features.VehicleCategories;

namespace VehicleManagementDM.Api.Controllers;

/// <summary>
/// Vehicle categories and their types (VEH-01). Admins write; everyone signed in reads. Deleted categories (D-082) with
/// their types, and deleted types (D-091), are left out of everything here; trips and reports still name them.
/// </summary>
[ApiController]
[Route("api/v1")]
public sealed class VehicleCategoriesController(AppDbContext db, TimeProvider timeProvider) : ControllerBase
{
    /// <summary>Categories with their types. Guards always get active ones only.</summary>
    [HttpGet("vehicle-categories")]
    public async Task<IReadOnlyList<CategoryResponse>> List([FromQuery] bool includeInactive, CancellationToken cancellationToken)
    {
        var showInactive = includeInactive && User.IsInRole(Roles.Admin);
        var categories = await db.VehicleCategories
            .AsNoTracking()
            .Where(c => c.DeletedAtUtc == null && (showInactive || c.IsActive))
            .OrderBy(c => c.Name)
            .Select(c => new CategoryResponse(
                c.Id,
                c.Name,
                c.IsActive,
                c.Types.Where(t => t.DeletedAtUtc == null && (showInactive || t.IsActive)).OrderBy(t => t.Name).Select(t => new TypeResponse(t.Id, t.Name, t.IsActive)).ToList()))
            .ToListAsync(cancellationToken);
        return categories;
    }

    [HttpPost("vehicle-categories")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<CategoryResponse>> CreateCategory(NameRequest request, CancellationToken cancellationToken)
    {
        var category = new VehicleCategory { Name = Text.Clean(request.Name) };
        db.VehicleCategories.Add(category);
        await db.SaveChangesAsync(cancellationToken);
        return StatusCode(StatusCodes.Status201Created, new CategoryResponse(category.Id, category.Name, category.IsActive, []));
    }

    [HttpPut("vehicle-categories/{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<CategoryResponse> UpdateCategory(int id, NameAndStatusRequest request, CancellationToken cancellationToken)
    {
        var category = await FindCategoryAsync(db.VehicleCategories.Include(c => c.Types.Where(t => t.DeletedAtUtc == null)), id, cancellationToken);
        category.Name = Text.Clean(request.Name);
        category.IsActive = request.IsActive;
        await db.SaveChangesAsync(cancellationToken);
        return new CategoryResponse(
            category.Id,
            category.Name,
            category.IsActive,
            category.Types.OrderBy(t => t.Name).Select(t => new TypeResponse(t.Id, t.Name, t.IsActive)).ToList());
    }

    [HttpPost("vehicle-categories/{id:int}/types")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<TypeResponse>> CreateType(int id, NameRequest request, CancellationToken cancellationToken)
    {
        var category = await FindCategoryAsync(db.VehicleCategories, id, cancellationToken);
        if (!category.IsActive)
        {
            throw BadRequestException.ForField("categoryId", "This category is inactive. Reactivate it before adding types.");
        }

        var type = new VehicleType { CategoryId = id, Name = Text.Clean(request.Name) };
        db.VehicleTypes.Add(type);
        await db.SaveChangesAsync(cancellationToken);
        return StatusCode(StatusCodes.Status201Created, new TypeResponse(type.Id, type.Name, type.IsActive));
    }

    [HttpPut("vehicle-types/{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<TypeResponse> UpdateType(int id, NameAndStatusRequest request, CancellationToken cancellationToken)
    {
        var type = await FindTypeAsync(id, cancellationToken);
        type.Name = Text.Clean(request.Name);
        type.IsActive = request.IsActive;
        await db.SaveChangesAsync(cancellationToken);
        return new TypeResponse(type.Id, type.Name, type.IsActive);
    }

    /// <summary>
    /// Deletes a category (D-082): it and its types become inactive and leave every list and picker, and lots drop the
    /// capacities set for its types. Trips keep the names. Not while any vehicle has one of its types.
    /// </summary>
    [HttpDelete("vehicle-categories/{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> DeleteCategory(int id, CancellationToken cancellationToken)
    {
        var category = await FindCategoryAsync(db.VehicleCategories.Include(c => c.Types), id, cancellationToken);
        var vehicles = await db.Vehicles.CountAsync(v => v.VehicleType.CategoryId == id && v.DeletedAtUtc == null, cancellationToken);
        if (vehicles > 0)
        {
            throw new ConflictException(
                ErrorCodes.CategoryInUse,
                "Category in use",
                $"{category.Name} still has {Vehicles(vehicles)}. Delete them or change their type first.");
        }

        category.DeletedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        category.IsActive = false;
        category.Types.ForEach(t => t.IsActive = false);
        var typeIds = category.Types.Select(t => t.Id).ToList();
        db.LotTypeCapacities.RemoveRange(await db.LotTypeCapacities.Where(c => typeIds.Contains(c.VehicleTypeId)).ToListAsync(cancellationToken));
        await db.SaveChangesAsync(cancellationToken);
        return NoContent();
    }

    /// <summary>
    /// Deletes a type (D-091): it becomes inactive and leaves every list and picker, and lots drop the capacity set for
    /// it. Trips keep its name. Not while any vehicle has it.
    /// </summary>
    [HttpDelete("vehicle-types/{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> DeleteType(int id, CancellationToken cancellationToken)
    {
        var type = await FindTypeAsync(id, cancellationToken);
        var vehicles = await db.Vehicles.CountAsync(v => v.VehicleTypeId == id && v.DeletedAtUtc == null, cancellationToken);
        if (vehicles > 0)
        {
            throw new ConflictException(
                ErrorCodes.TypeInUse,
                "Type in use",
                $"{type.Name} still has {Vehicles(vehicles)}. Delete them or change their type first.");
        }

        type.DeletedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        type.IsActive = false;
        db.LotTypeCapacities.RemoveRange(await db.LotTypeCapacities.Where(c => c.VehicleTypeId == id).ToListAsync(cancellationToken));
        await db.SaveChangesAsync(cancellationToken);
        return NoContent();
    }

    private static string Vehicles(int count) => count == 1 ? "1 vehicle" : $"{count} vehicles";

    private async Task<VehicleType> FindTypeAsync(int id, CancellationToken cancellationToken) =>
        await db.VehicleTypes.SingleOrDefaultAsync(t => t.Id == id && t.DeletedAtUtc == null && t.Category.DeletedAtUtc == null, cancellationToken)
        ?? throw new NotFoundException("Vehicle type not found.");

    private static async Task<VehicleCategory> FindCategoryAsync(IQueryable<VehicleCategory> categories, int id, CancellationToken cancellationToken) =>
        await categories.SingleOrDefaultAsync(c => c.Id == id && c.DeletedAtUtc == null, cancellationToken)
        ?? throw new NotFoundException("Category not found.");
}
