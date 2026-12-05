using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class TripAdminEnd : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "EndNote",
                table: "Trips",
                type: "nvarchar(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "EndedByUserId",
                table: "Trips",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_Trips_EndedByUserId",
                table: "Trips",
                column: "EndedByUserId");

            migrationBuilder.AddForeignKey(
                name: "FK_Trips_Users_EndedByUserId",
                table: "Trips",
                column: "EndedByUserId",
                principalTable: "Users",
                principalColumn: "Id");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_Trips_Users_EndedByUserId",
                table: "Trips");

            migrationBuilder.DropIndex(
                name: "IX_Trips_EndedByUserId",
                table: "Trips");

            migrationBuilder.DropColumn(
                name: "EndNote",
                table: "Trips");

            migrationBuilder.DropColumn(
                name: "EndedByUserId",
                table: "Trips");
        }
    }
}
