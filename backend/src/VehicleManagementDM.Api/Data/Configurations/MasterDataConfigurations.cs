using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using VehicleManagementDM.Api.Domain.Entities;

namespace VehicleManagementDM.Api.Data.Configurations;

/// <summary>Filter for unique indexes that hold among records not deleted (D-082).</summary>
internal static class IndexFilters
{
    public const string NotDeleted = "[DeletedAtUtc] IS NULL";
}

internal sealed class VehicleCategoryConfiguration : IEntityTypeConfiguration<VehicleCategory>
{
    public const string NameIndex = "UX_VehicleCategories_Name";

    public void Configure(EntityTypeBuilder<VehicleCategory> builder)
    {
        builder.ToTable("VehicleCategories");
        builder.Property(c => c.Name).HasMaxLength(60);
        builder.HasIndex(c => c.Name).IsUnique().HasFilter(IndexFilters.NotDeleted).HasDatabaseName(NameIndex); // a deleted name can be reused (D-082)
        builder.HasMany(c => c.Types).WithOne(t => t.Category).HasForeignKey(t => t.CategoryId).OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class VehicleTypeConfiguration : IEntityTypeConfiguration<VehicleType>
{
    public const string NameIndex = "UX_VehicleTypes_CategoryId_Name";

    public void Configure(EntityTypeBuilder<VehicleType> builder)
    {
        builder.ToTable("VehicleTypes");
        builder.Property(t => t.Name).HasMaxLength(60);
        builder.HasIndex(t => new { t.CategoryId, t.Name }).IsUnique().HasFilter(IndexFilters.NotDeleted).HasDatabaseName(NameIndex); // a deleted name can be reused (D-091)
    }
}

internal sealed class VehicleConfiguration : IEntityTypeConfiguration<Vehicle>
{
    public const string RegistrationIndex = "UX_Vehicles_RegistrationKey";
    public const string QrTokenIndex = "UX_Vehicles_QrToken";

    public void Configure(EntityTypeBuilder<Vehicle> builder)
    {
        builder.ToTable("Vehicles");
        builder.Property(v => v.RegistrationNumber).HasMaxLength(30);
        builder.Property(v => v.RegistrationKey).HasMaxLength(30).IsUnicode(false);
        builder.Property(v => v.Brand).HasMaxLength(60);
        builder.Property(v => v.Model).HasMaxLength(60);
        builder.Property(v => v.Colour).HasMaxLength(30);
        builder.Property(v => v.PhotoFileName).HasMaxLength(40).IsUnicode(false);
        builder.Property(v => v.QrToken).HasMaxLength(22).IsUnicode(false).IsFixedLength();
        builder.Property(v => v.RowVersion).IsRowVersion();

        builder.HasIndex(v => v.RegistrationKey).IsUnique().HasFilter(IndexFilters.NotDeleted).HasDatabaseName(RegistrationIndex); // reusable after a delete (D-082)
        builder.HasIndex(v => v.QrToken).IsUnique().HasDatabaseName(QrTokenIndex);
        builder.HasIndex(v => new { v.CurrentLotId, v.VehicleTypeId });
        builder.HasIndex(v => v.Status);

        builder.HasOne(v => v.VehicleType).WithMany().HasForeignKey(v => v.VehicleTypeId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(v => v.CurrentLot).WithMany().HasForeignKey(v => v.CurrentLotId).OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class ParkingLotConfiguration : IEntityTypeConfiguration<ParkingLot>
{
    public const string CodeIndex = "UX_ParkingLots_Code";

    public void Configure(EntityTypeBuilder<ParkingLot> builder)
    {
        builder.ToTable("ParkingLots", table =>
        {
            table.HasCheckConstraint("CK_ParkingLots_TotalCapacity", "[TotalCapacity] >= 0");
            table.HasCheckConstraint("CK_ParkingLots_BaselineOccupied", "[BaselineOccupied] >= 0");
        });
        builder.Property(l => l.Code).HasMaxLength(20).IsUnicode(false);
        builder.Property(l => l.Name).HasMaxLength(100);
        builder.Property(l => l.Address).HasMaxLength(300);
        builder.Property(l => l.ContactName).HasMaxLength(100);
        builder.Property(l => l.ContactNumber).HasMaxLength(20).IsUnicode(false);
        builder.Property(l => l.OpensAt).HasPrecision(0);
        builder.Property(l => l.ClosesAt).HasPrecision(0);
        builder.Property(l => l.RowVersion).IsRowVersion();

        builder.HasIndex(l => l.Code).IsUnique().HasFilter(IndexFilters.NotDeleted).HasDatabaseName(CodeIndex); // reusable after a delete (D-082)
        builder.HasMany(l => l.TypeCapacities).WithOne().HasForeignKey(c => c.LotId).OnDelete(DeleteBehavior.Cascade);
    }
}

internal sealed class LotTypeCapacityConfiguration : IEntityTypeConfiguration<LotTypeCapacity>
{
    public void Configure(EntityTypeBuilder<LotTypeCapacity> builder)
    {
        builder.ToTable("LotTypeCapacities", table =>
        {
            table.HasCheckConstraint("CK_LotTypeCapacities_Capacity", "[Capacity] >= 0");
            table.HasCheckConstraint("CK_LotTypeCapacities_BaselineOccupied", "[BaselineOccupied] >= 0");
        });
        builder.HasKey(c => new { c.LotId, c.VehicleTypeId });
        builder.HasOne(c => c.VehicleType).WithMany().HasForeignKey(c => c.VehicleTypeId).OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class AuditLogConfiguration : IEntityTypeConfiguration<AuditLog>
{
    public void Configure(EntityTypeBuilder<AuditLog> builder)
    {
        builder.ToTable("AuditLogs");
        builder.Property(a => a.Action).HasMaxLength(40).IsUnicode(false);
        builder.Property(a => a.EntityType).HasMaxLength(40).IsUnicode(false);
        builder.HasIndex(a => a.AtUtc);
        builder.HasIndex(a => a.UserId);
        builder.HasIndex(a => new { a.EntityType, a.EntityId });
        builder.HasOne<User>().WithMany().HasForeignKey(a => a.UserId).OnDelete(DeleteBehavior.NoAction);
    }
}
