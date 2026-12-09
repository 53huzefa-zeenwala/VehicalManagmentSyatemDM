using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <summary>
    /// Staff become Guards (D-072) and every trip has one vehicle (D-073). Destructive: transfers, emergency requests,
    /// destinations and trip segments are deleted, so the database is backed up before deploying (DEPLOYMENT.md).
    /// Owner's data choices (2026-12-08): old cancelled trips become "ended by admin" with the cancel reason as the
    /// note; notifications of removed kinds are deleted; a vehicle on its way in a transfer is left Available and
    /// "Not at a lot" for an admin to place. Staff accounts become guards with no lot yet, and are signed out.
    /// </summary>
    public partial class GuardRework : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(name: "FK_ReminderLogs_Transfers_TransferId", table: "ReminderLogs");
            migrationBuilder.DropForeignKey(name: "FK_Trips_Locations_DestinationLocationId", table: "Trips");
            migrationBuilder.DropForeignKey(name: "FK_Trips_Users_CurrentStaffId", table: "Trips");
            migrationBuilder.DropForeignKey(name: "FK_Trips_Vehicles_CurrentVehicleId", table: "Trips");
            migrationBuilder.DropCheckConstraint(name: "CK_Users_Role", table: "Users");
            migrationBuilder.DropCheckConstraint(name: "CK_Users_StaffLicence", table: "Users");
            migrationBuilder.DropCheckConstraint(name: "CK_ReminderLogs_OneTarget", table: "ReminderLogs");
            migrationBuilder.DropCheckConstraint(name: "CK_AppSettings_ReminderDelay", table: "AppSettings");
            migrationBuilder.DropIndex(name: "IX_Trips_DestinationLocationId", table: "Trips");
            migrationBuilder.DropIndex(name: "UX_Trips_ActiveStaff", table: "Trips");
            migrationBuilder.DropIndex(name: "UX_Trips_ActiveVehicle", table: "Trips");
            migrationBuilder.DropIndex(name: "IX_ReminderLogs_TransferId_ReminderNumber", table: "ReminderLogs");

            // ----- Accounts: Staff → Guard. The ID sequence keeps its numbers (Guard IDs continue from the last Staff
            // ID); a new security stamp ends every staff session, as their role changed. -----
            migrationBuilder.Sql("UPDATE [IdSequences] SET [Role] = 'Guard' WHERE [Role] = 'Staff';");
            migrationBuilder.Sql(
                "UPDATE [Users] SET [Role] = 'Guard', [SecurityStamp] = REPLACE(CONVERT(char(36), NEWID()), '-', '') WHERE [Role] = 'Staff';");
            migrationBuilder.DropColumn(name: "LicenceNumber", table: "Users");
            migrationBuilder.AddColumn<int>(name: "LotId", table: "Users", type: "int", nullable: true);

            // ----- Trips: the start segment's guard and signature move onto the trip -----
            migrationBuilder.RenameColumn(name: "CurrentVehicleId", table: "Trips", newName: "VehicleId");
            migrationBuilder.AddColumn<int>(name: "StartedByUserId", table: "Trips", type: "int", nullable: true);
            migrationBuilder.AddColumn<string>(
                name: "SignatureFileName", table: "Trips", type: "varchar(40)", unicode: false, maxLength: 40, nullable: true);
            migrationBuilder.AddColumn<bool>(name: "MovedToOrigin", table: "Trips", type: "bit", nullable: false, defaultValue: false);
            migrationBuilder.AddColumn<int>(name: "MovedFromLotId", table: "Trips", type: "int", nullable: true);
            migrationBuilder.Sql(
                """
                UPDATE t SET t.[StartedByUserId] = s.[StaffId], t.[SignatureFileName] = s.[SignatureFileName]
                FROM [Trips] t JOIN [TripSegments] s ON s.[TripId] = t.[Id] AND s.[Kind] = 'Start';
                UPDATE [Trips] SET [StartedByUserId] = [CurrentStaffId] WHERE [StartedByUserId] IS NULL;
                UPDATE [Trips] SET [EndedByUserId] = [CurrentStaffId] WHERE [Status] <> 'Active' AND [EndedByUserId] IS NULL;
                UPDATE [Trips]
                SET [Status] = 'Ended',
                    [EndNote] = LEFT(CONCAT('Cancelled (', [CancelCategory], '): ', [CancelNote]), 500)
                WHERE [Status] = 'Cancelled';
                """);
            migrationBuilder.AlterColumn<int>(name: "StartedByUserId", table: "Trips", type: "int", nullable: false);
            migrationBuilder.DropColumn(name: "CancelCategory", table: "Trips");
            migrationBuilder.DropColumn(name: "CancelNote", table: "Trips");
            migrationBuilder.DropColumn(name: "CurrentStaffId", table: "Trips");
            migrationBuilder.DropColumn(name: "DestinationLocationId", table: "Trips");

            // ----- Transfers: a vehicle on its way is left for an admin to place; then the rows go -----
            migrationBuilder.Sql(
                """
                UPDATE v SET v.[Status] = 'Available', v.[CurrentLotId] = NULL
                FROM [Vehicles] v
                WHERE EXISTS (SELECT 1 FROM [Transfers] t WHERE t.[VehicleId] = v.[Id] AND t.[Status] = 'InTransit');
                DELETE FROM [ReminderLogs] WHERE [TripId] IS NULL;
                DELETE FROM [Notifications] WHERE [Type] NOT IN ('TripOverdue', 'TripEndedByAdmin');
                """);
            migrationBuilder.DropColumn(name: "TransferId", table: "ReminderLogs");
            migrationBuilder.AlterColumn<int>(
                name: "TripId", table: "ReminderLogs", type: "int", nullable: false, oldClrType: typeof(int), oldType: "int", oldNullable: true);

            migrationBuilder.DropTable(name: "TripSegments");
            migrationBuilder.DropTable(name: "TripRequests");
            migrationBuilder.DropTable(name: "Transfers");
            migrationBuilder.DropTable(name: "Locations");
            migrationBuilder.DropTable(name: "Areas");

            // ----- Settings: old apps call removed endpoints, so both apps must be 2.0.0 or newer -----
            migrationBuilder.DropColumn(name: "ReminderDelayMinutes", table: "AppSettings");
            migrationBuilder.RenameColumn(name: "StaffIdPrefix", table: "AppSettings", newName: "GuardIdPrefix");
            migrationBuilder.RenameColumn(name: "MinStaffAppVersion", table: "AppSettings", newName: "MinGuardAppVersion");
            migrationBuilder.Sql("UPDATE [AppSettings] SET [MinGuardAppVersion] = '2.0.0', [MinAdminAppVersion] = '2.0.0';");

            // ----- New constraints, indexes and keys -----
            migrationBuilder.AddCheckConstraint(name: "CK_Users_Role", table: "Users", sql: "[Role] IN ('Admin', 'Guard')");
            migrationBuilder.AddCheckConstraint(name: "CK_Users_GuardLot", table: "Users", sql: "[Role] = 'Guard' OR [LotId] IS NULL");
            migrationBuilder.AddCheckConstraint(
                name: "CK_Trips_Ended",
                table: "Trips",
                sql: "([Status] = 'Active' AND [EndedAtUtc] IS NULL AND [EndedByUserId] IS NULL) OR ([Status] = 'Ended' AND [EndedAtUtc] IS NOT NULL AND [EndedByUserId] IS NOT NULL)");
            migrationBuilder.AddCheckConstraint(name: "CK_Trips_MovedFrom", table: "Trips", sql: "[MovedToOrigin] = 1 OR [MovedFromLotId] IS NULL");

            migrationBuilder.CreateIndex(name: "IX_Users_LotId", table: "Users", column: "LotId");
            migrationBuilder.CreateIndex(name: "IX_Trips_MovedFromLotId", table: "Trips", column: "MovedFromLotId");
            migrationBuilder.CreateIndex(
                name: "IX_Trips_SignatureFileName", table: "Trips", column: "SignatureFileName", filter: "[SignatureFileName] IS NOT NULL");
            migrationBuilder.CreateIndex(
                name: "IX_Trips_StartedByUserId_StartedAtUtc", table: "Trips", columns: new[] { "StartedByUserId", "StartedAtUtc" });
            migrationBuilder.CreateIndex(name: "IX_Trips_VehicleId_StartedAtUtc", table: "Trips", columns: new[] { "VehicleId", "StartedAtUtc" });
            migrationBuilder.CreateIndex(
                name: "UX_Trips_ActiveVehicle", table: "Trips", column: "VehicleId", unique: true, filter: "[Status] = 'Active'");

            migrationBuilder.AddForeignKey(
                name: "FK_Trips_ParkingLots_MovedFromLotId", table: "Trips", column: "MovedFromLotId", principalTable: "ParkingLots", principalColumn: "Id");
            migrationBuilder.AddForeignKey(
                name: "FK_Trips_Users_StartedByUserId", table: "Trips", column: "StartedByUserId", principalTable: "Users", principalColumn: "Id");
            migrationBuilder.AddForeignKey(
                name: "FK_Trips_Vehicles_VehicleId", table: "Trips", column: "VehicleId", principalTable: "Vehicles", principalColumn: "Id");
            migrationBuilder.AddForeignKey(
                name: "FK_Users_ParkingLots_LotId", table: "Users", column: "LotId", principalTable: "ParkingLots", principalColumn: "Id");
        }

        /// <summary>Deleted data can't come back: restore the backup taken before deploying instead.</summary>
        protected override void Down(MigrationBuilder migrationBuilder) =>
            throw new NotSupportedException("GuardRework deletes data and can't be undone. Restore the database backup taken before it.");
    }
}
