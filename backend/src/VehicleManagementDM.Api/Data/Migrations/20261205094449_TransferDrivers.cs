using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class TransferDrivers : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "DriverId",
                table: "Transfers",
                type: "int",
                nullable: true);

            // D-062: transfers that departed keep the staff member who drove them. Transfers still waiting for
            // departure had no driver chosen; they are cancelled (by the admin who created them) and the admin
            // creates them again with a driver. Runs outside the API, so no audit rows; Down does not restore them.
            migrationBuilder.Sql("""
                UPDATE [Transfers] SET [DriverId] = [DepartedByUserId] WHERE [DepartedByUserId] IS NOT NULL;
                -- The old broadcast notices ("transfer waiting" / "on the way" to every staff member) now point to
                -- transfers only the driver can open; remove them for everyone else.
                DELETE n FROM [Notifications] n
                JOIN [Transfers] t ON n.[TargetType] = 'Transfer' AND n.[TargetId] = t.[Id]
                WHERE n.[Type] IN ('TransferAwaitingDeparture', 'TransferAwaitingArrival')
                  AND (t.[DriverId] IS NULL OR n.[UserId] <> t.[DriverId]);
                UPDATE [Transfers]
                SET [Status] = 'Cancelled', [CancelledByUserId] = [CreatedByUserId], [CancelledAtUtc] = SYSUTCDATETIME()
                WHERE [Status] = 'PendingDeparture' AND [DriverId] IS NULL;
                """);

            migrationBuilder.CreateIndex(
                name: "IX_Transfers_DriverId",
                table: "Transfers",
                column: "DriverId",
                filter: "[Status] IN ('PendingDeparture', 'InTransit')");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Transfers_Driver",
                table: "Transfers",
                sql: "[DriverId] IS NOT NULL OR [Status] = 'Cancelled'");

            migrationBuilder.AddForeignKey(
                name: "FK_Transfers_Users_DriverId",
                table: "Transfers",
                column: "DriverId",
                principalTable: "Users",
                principalColumn: "Id");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_Transfers_Users_DriverId",
                table: "Transfers");

            migrationBuilder.DropIndex(
                name: "IX_Transfers_DriverId",
                table: "Transfers");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Transfers_Driver",
                table: "Transfers");

            migrationBuilder.DropColumn(
                name: "DriverId",
                table: "Transfers");
        }
    }
}
