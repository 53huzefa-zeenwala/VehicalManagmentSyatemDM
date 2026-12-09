using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using VehicleManagementDM.Api.Domain.Entities;

namespace VehicleManagementDM.Api.Data.Configurations;

internal sealed class TripConfiguration : IEntityTypeConfiguration<Trip>
{
    /// <summary>One active trip per vehicle (BR-02): the database's last line of defence.</summary>
    public const string ActiveVehicleIndex = "UX_Trips_ActiveVehicle";

    public void Configure(EntityTypeBuilder<Trip> builder)
    {
        builder.ToTable("Trips", table =>
        {
            table.HasCheckConstraint("CK_Trips_EndedAfterStart", "[EndedAtUtc] IS NULL OR [EndedAtUtc] >= [StartedAtUtc]");
            table.HasCheckConstraint(
                "CK_Trips_Ended",
                "([Status] = 'Active' AND [EndedAtUtc] IS NULL AND [EndedByUserId] IS NULL) OR ([Status] = 'Ended' AND [EndedAtUtc] IS NOT NULL AND [EndedByUserId] IS NOT NULL)");
            table.HasCheckConstraint("CK_Trips_MovedFrom", "[MovedToOrigin] = 1 OR [MovedFromLotId] IS NULL");
        });
        builder.Property(t => t.SignatureFileName).HasMaxLength(40).IsUnicode(false);
        builder.Property(t => t.EndNote).HasMaxLength(500);
        builder.Property(t => t.RowVersion).IsRowVersion();

        builder.HasIndex(t => t.VehicleId).IsUnique().HasFilter("[Status] = 'Active'").HasDatabaseName(ActiveVehicleIndex);
        builder.HasIndex(t => new { t.VehicleId, t.StartedAtUtc });
        builder.HasIndex(t => new { t.StartedByUserId, t.StartedAtUtc });
        builder.HasIndex(t => new { t.Status, t.NextReminderAtUtc });
        builder.HasIndex(t => t.StartedAtUtc);
        builder.HasIndex(t => t.SignatureFileName).HasFilter("[SignatureFileName] IS NOT NULL");

        builder.HasOne(t => t.Vehicle).WithMany().HasForeignKey(t => t.VehicleId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(t => t.OriginLot).WithMany().HasForeignKey(t => t.OriginLotId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(t => t.MovedFromLot).WithMany().HasForeignKey(t => t.MovedFromLotId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(t => t.StartedBy).WithMany().HasForeignKey(t => t.StartedByUserId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(t => t.EndedBy).WithMany().HasForeignKey(t => t.EndedByUserId).OnDelete(DeleteBehavior.NoAction);
        builder.HasOne(t => t.ReturnLot).WithMany().HasForeignKey(t => t.ReturnLotId).OnDelete(DeleteBehavior.NoAction);
    }
}
