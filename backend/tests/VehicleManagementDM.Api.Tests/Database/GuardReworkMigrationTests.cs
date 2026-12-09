using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using VehicleManagementDM.Api.Data;
using VehicleManagementDM.Api.Domain.Enums;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Database;

/// <summary>
/// The GuardRework migration (D-072..D-074) run on data shaped like the live database before it: staff, swapped and
/// handed-over trips, trips cancelled by staff (before D-063 recorded who ended a trip) and by admins, a transfer
/// on its way, and reminders and notifications of removed kinds.
/// </summary>
public sealed class GuardReworkMigrationTests : IAsyncLifetime
{
    private const string LastMigrationBefore = "20261208062909_RemindersAtEndOfDay";

    private readonly string _name = TestDatabase.NewName();

    public Task InitializeAsync() => Task.CompletedTask;

    public Task DisposeAsync() => TestDatabase.DropAsync(_name);

    [Fact]
    public async Task Existing_data_is_carried_over_as_the_owner_chose()
    {
        await using var db = new AppDbContext(new DbContextOptionsBuilder<AppDbContext>()
            .UseSqlServer(TestDatabase.ConnectionStringFor(_name))
            .Options);
        var migrator = db.GetService<IMigrator>();
        await migrator.MigrateAsync(LastMigrationBefore);
        await db.Database.ExecuteSqlRawAsync(OldDataSql);

        await migrator.MigrateAsync();

        var users = await db.Users.AsNoTracking().Where(u => u.LoginId.StartsWith("OLD")).ToDictionaryAsync(u => u.LoginId);
        Assert.Equal(UserRole.Admin, users["OLDADM1"].Role);
        Assert.All(new[] { users["OLDSTF1"], users["OLDSTF2"] }, u =>
        {
            Assert.Equal(UserRole.Guard, u.Role);
            Assert.Null(u.LotId); // an admin sets each guard's lot
            Assert.NotEqual(new string('0', 32), u.SecurityStamp); // signed out
        });
        Assert.Equal(new string('0', 32), users["OLDADM1"].SecurityStamp);
        Assert.True(await db.IdSequences.AnyAsync(s => s.Role == UserRole.Guard));

        var trips = await db.Trips.AsNoTracking().ToDictionaryAsync(t => t.StartedAtUtc.Hour);
        var (staff1, staff2, admin) = (users["OLDSTF1"].Id, users["OLDSTF2"].Id, users["OLDADM1"].Id);

        // Swapped, then handed over: started by the first driver with their signature, ended by the last, last vehicle.
        var swapped = trips[1];
        Assert.Equal((TripStatus.Ended, staff1, "sig-start.png", staff2), (swapped.Status, swapped.StartedByUserId, swapped.SignatureFileName, swapped.EndedByUserId));
        Assert.Equal(await VehicleIdAsync(db, "OLD V1"), swapped.VehicleId);
        Assert.Null(swapped.EndNote);

        var cancelledByStaff = trips[2];
        Assert.Equal((TripStatus.Ended, staff1, "Cancelled (Vehicle): Flat tyre"), (cancelledByStaff.Status, cancelledByStaff.EndedByUserId, cancelledByStaff.EndNote));

        var cancelledByAdmin = trips[3];
        Assert.Equal((TripStatus.Ended, admin, "Cancelled (Driver): Felt unwell"), (cancelledByAdmin.Status, cancelledByAdmin.EndedByUserId, cancelledByAdmin.EndNote));

        var open = trips[4];
        Assert.Equal((TripStatus.Active, staff2, (int?)null), (open.Status, open.StartedByUserId, open.EndedByUserId));
        Assert.False(open.MovedToOrigin);

        var inTransit = await db.Vehicles.AsNoTracking().SingleAsync(v => v.RegistrationNumber == "OLD V3");
        Assert.Equal((VehicleStatus.Available, (int?)null), (inTransit.Status, inTransit.CurrentLotId));

        Assert.Equal([open.Id], await db.ReminderLogs.Select(r => r.TripId).ToListAsync());
        Assert.Equal([NotificationType.TripOverdue], await db.Notifications.Select(n => n.Type).ToListAsync());

        var settings = await db.AppSettings.AsNoTracking().SingleAsync();
        Assert.Equal(("DM", "2.0.0", "2.0.0"), (settings.GuardIdPrefix, settings.MinGuardAppVersion, settings.MinAdminAppVersion));
    }

    private static Task<int> VehicleIdAsync(AppDbContext db, string registration) =>
        db.Vehicles.Where(v => v.RegistrationNumber == registration).Select(v => v.Id).SingleAsync();

    // Trips are told apart by the hour they started (01:00 .. 04:00 UTC on 1 Dec 2026).
    private const string OldDataSql =
        """
        DECLARE @now datetime2(3) = '2026-12-01T12:00:00';
        DECLARE @stamp char(32) = REPLICATE('0', 32);

        INSERT INTO [Users] ([LoginId], [Role], [FullName], [Mobile], [Password], [SecurityStamp], [IsActive], [FailedLoginCount], [LicenceNumber], [CreatedAtUtc], [UpdatedAtUtc])
        VALUES ('OLDADM1', 'Admin', N'Old Admin', '+971500000201', N'x', @stamp, 1, 0, NULL, @now, @now),
               ('OLDSTF1', 'Staff', N'Old Staff One', '+971500000202', N'x', @stamp, 1, 0, 'LIC1', @now, @now),
               ('OLDSTF2', 'Staff', N'Old Staff Two', '+971500000203', N'x', @stamp, 1, 0, 'LIC2', @now, @now);
        DECLARE @admin int = (SELECT [Id] FROM [Users] WHERE [LoginId] = 'OLDADM1');
        DECLARE @s1 int = (SELECT [Id] FROM [Users] WHERE [LoginId] = 'OLDSTF1');
        DECLARE @s2 int = (SELECT [Id] FROM [Users] WHERE [LoginId] = 'OLDSTF2');

        INSERT INTO [VehicleCategories] ([Name], [IsActive], [CreatedAtUtc], [UpdatedAtUtc]) VALUES (N'Old Cars', 1, @now, @now);
        INSERT INTO [VehicleTypes] ([CategoryId], [Name], [IsActive], [CreatedAtUtc], [UpdatedAtUtc]) VALUES (SCOPE_IDENTITY(), N'Old Sedan', 1, @now, @now);
        DECLARE @type int = SCOPE_IDENTITY();

        INSERT INTO [ParkingLots] ([Code], [Name], [Address], [ContactName], [ContactNumber], [LotType], [TotalCapacity], [BaselineOccupied], [IsActive], [CreatedAtUtc], [UpdatedAtUtc])
        VALUES ('OLD-L1', N'Old Lot One', N'Street 1', N'Contact', '+971500000204', 'Open', 10, 0, 1, @now, @now),
               ('OLD-L2', N'Old Lot Two', N'Street 2', N'Contact', '+971500000205', 'Open', 10, 0, 1, @now, @now);
        DECLARE @l1 int = (SELECT [Id] FROM [ParkingLots] WHERE [Code] = 'OLD-L1');
        DECLARE @l2 int = (SELECT [Id] FROM [ParkingLots] WHERE [Code] = 'OLD-L2');

        INSERT INTO [Areas] ([Name], [IsActive], [CreatedAtUtc], [UpdatedAtUtc]) VALUES (N'Old Area', 1, @now, @now);
        INSERT INTO [Locations] ([AreaId], [Name], [IsActive], [CreatedAtUtc], [UpdatedAtUtc]) VALUES (SCOPE_IDENTITY(), N'Old Place', 1, @now, @now);
        DECLARE @place int = SCOPE_IDENTITY();

        INSERT INTO [Vehicles] ([VehicleTypeId], [RegistrationNumber], [RegistrationKey], [Brand], [Model], [Colour], [QrToken], [Status], [CurrentLotId], [CreatedAtUtc], [UpdatedAtUtc])
        VALUES (@type, N'OLD V0', 'OLDV0', N'B', N'M', N'White', 'oldqr0000000000000000a', 'Available', @l1, @now, @now),
               (@type, N'OLD V1', 'OLDV1', N'B', N'M', N'White', 'oldqr0000000000000000b', 'Available', @l1, @now, @now),
               (@type, N'OLD V2', 'OLDV2', N'B', N'M', N'White', 'oldqr0000000000000000c', 'Active', NULL, @now, @now),
               (@type, N'OLD V3', 'OLDV3', N'B', N'M', N'White', 'oldqr0000000000000000d', 'Active', NULL, @now, @now),
               (@type, N'OLD V4', 'OLDV4', N'B', N'M', N'White', 'oldqr0000000000000000e', 'Available', @l2, @now, @now);
        DECLARE @v0 int = (SELECT [Id] FROM [Vehicles] WHERE [RegistrationKey] = 'OLDV0');
        DECLARE @v1 int = (SELECT [Id] FROM [Vehicles] WHERE [RegistrationKey] = 'OLDV1');
        DECLARE @v2 int = (SELECT [Id] FROM [Vehicles] WHERE [RegistrationKey] = 'OLDV2');
        DECLARE @v3 int = (SELECT [Id] FROM [Vehicles] WHERE [RegistrationKey] = 'OLDV3');
        DECLARE @v4 int = (SELECT [Id] FROM [Vehicles] WHERE [RegistrationKey] = 'OLDV4');

        -- 1: swapped V0 → V1, handed over to staff 2, ended by staff 2 (no EndedByUserId before D-063).
        INSERT INTO [Trips] ([Status], [OriginLotId], [DestinationLocationId], [CurrentStaffId], [CurrentVehicleId], [StartedAtUtc], [EndedAtUtc], [ReturnLotId], [ReminderCount])
        VALUES ('Ended', @l1, @place, @s2, @v1, '2026-12-01T01:00:00', '2026-12-01T01:30:00', @l1, 0);
        DECLARE @t1 int = SCOPE_IDENTITY();
        INSERT INTO [TripSegments] ([TripId], [Seq], [Kind], [StaffId], [VehicleId], [StartedAtUtc], [EndedAtUtc], [SignatureFileName])
        VALUES (@t1, 1, 'Start', @s1, @v0, '2026-12-01T01:00:00', '2026-12-01T01:10:00', 'sig-start.png'),
               (@t1, 2, 'VehicleSwap', @s1, @v1, '2026-12-01T01:10:00', '2026-12-01T01:20:00', 'sig-swap.png'),
               (@t1, 3, 'HandOver', @s2, @v1, '2026-12-01T01:20:00', '2026-12-01T01:30:00', 'sig-hand.png');

        -- 2: cancelled by the driver (TRP-08, before D-064).
        INSERT INTO [Trips] ([Status], [OriginLotId], [DestinationLocationId], [CurrentStaffId], [CurrentVehicleId], [StartedAtUtc], [EndedAtUtc], [ReminderCount], [CancelCategory], [CancelNote])
        VALUES ('Cancelled', @l2, @place, @s1, @v4, '2026-12-01T02:00:00', '2026-12-01T02:20:00', 0, 'Vehicle', N'Flat tyre');
        INSERT INTO [TripSegments] ([TripId], [Seq], [Kind], [StaffId], [VehicleId], [StartedAtUtc], [EndedAtUtc], [SignatureFileName])
        VALUES (SCOPE_IDENTITY(), 1, 'Start', @s1, @v4, '2026-12-01T02:00:00', '2026-12-01T02:20:00', 'sig-2.png');

        -- 3: cancelled by an admin on the driver's request (D-064).
        INSERT INTO [Trips] ([Status], [OriginLotId], [DestinationLocationId], [CurrentStaffId], [CurrentVehicleId], [StartedAtUtc], [EndedAtUtc], [EndedByUserId], [ReminderCount], [CancelCategory], [CancelNote])
        VALUES ('Cancelled', @l2, @place, @s2, @v4, '2026-12-01T03:00:00', '2026-12-01T03:20:00', @admin, 0, 'Driver', N'Felt unwell');
        INSERT INTO [TripSegments] ([TripId], [Seq], [Kind], [StaffId], [VehicleId], [StartedAtUtc], [EndedAtUtc], [SignatureFileName])
        VALUES (SCOPE_IDENTITY(), 1, 'Start', @s2, @v4, '2026-12-01T03:00:00', '2026-12-01T03:20:00', 'sig-3.png');

        -- 4: still out, overdue, with a reminder sent.
        INSERT INTO [Trips] ([Status], [OriginLotId], [DestinationLocationId], [CurrentStaffId], [CurrentVehicleId], [StartedAtUtc], [ReminderCount])
        VALUES ('Active', @l1, @place, @s2, @v2, '2026-12-01T04:00:00', 1);
        DECLARE @t4 int = SCOPE_IDENTITY();
        INSERT INTO [TripSegments] ([TripId], [Seq], [Kind], [StaffId], [VehicleId], [StartedAtUtc], [SignatureFileName])
        VALUES (@t4, 1, 'Start', @s2, @v2, '2026-12-01T04:00:00', 'sig-4.png');
        INSERT INTO [ReminderLogs] ([TripId], [ReminderNumber], [RecipientUserId], [SentAtUtc]) VALUES (@t4, 1, @admin, @now);

        -- A transfer on its way, with its reminder.
        INSERT INTO [Transfers] ([VehicleId], [FromLotId], [ToLotId], [Status], [CreatedByUserId], [CreatedAtUtc], [DriverId], [DepartedAtUtc], [ReminderCount])
        VALUES (@v3, @l1, @l2, 'InTransit', @admin, @now, @s1, @now, 1);
        INSERT INTO [ReminderLogs] ([TransferId], [ReminderNumber], [RecipientUserId], [SentAtUtc]) VALUES (SCOPE_IDENTITY(), 1, @admin, @now);

        INSERT INTO [Notifications] ([UserId], [Type], [Title], [Body], [TargetType], [TargetId], [CreatedAtUtc])
        VALUES (@admin, 'TripOverdue', N'Overdue', N'Trip overdue', 'Trip', @t4, @now),
               (@s2, 'TripReminder', N'Reminder', N'Your trip', 'Trip', @t4, @now),
               (@s1, 'TransferReminder', N'Reminder', N'Your transfer', 'Transfer', 1, @now);
        """;
}
