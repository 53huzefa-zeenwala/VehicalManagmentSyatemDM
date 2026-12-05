using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class TripRequests : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "TripRequests",
                columns: table => new
                {
                    Id = table.Column<int>(type: "int", nullable: false)
                        .Annotation("SqlServer:Identity", "1, 1"),
                    TripId = table.Column<int>(type: "int", nullable: false),
                    Kind = table.Column<string>(type: "varchar(30)", unicode: false, maxLength: 30, nullable: false),
                    Reason = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: false),
                    Status = table.Column<string>(type: "varchar(30)", unicode: false, maxLength: 30, nullable: false),
                    RequestedByUserId = table.Column<int>(type: "int", nullable: false),
                    CreatedAtUtc = table.Column<DateTime>(type: "datetime2(3)", precision: 3, nullable: false),
                    HandledByUserId = table.Column<int>(type: "int", nullable: true),
                    HandledAtUtc = table.Column<DateTime>(type: "datetime2(3)", precision: 3, nullable: true),
                    OutcomeNote = table.Column<string>(type: "nvarchar(500)", maxLength: 500, nullable: true),
                    RowVersion = table.Column<byte[]>(type: "rowversion", rowVersion: true, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_TripRequests", x => x.Id);
                    table.CheckConstraint("CK_TripRequests_Handled", "(([Status] = 'Open' AND [HandledAtUtc] IS NULL) OR ([Status] <> 'Open' AND [HandledAtUtc] IS NOT NULL)) AND ([Status] NOT IN ('Done', 'Dismissed') OR [HandledByUserId] IS NOT NULL)");
                    table.ForeignKey(
                        name: "FK_TripRequests_Trips_TripId",
                        column: x => x.TripId,
                        principalTable: "Trips",
                        principalColumn: "Id");
                    table.ForeignKey(
                        name: "FK_TripRequests_Users_HandledByUserId",
                        column: x => x.HandledByUserId,
                        principalTable: "Users",
                        principalColumn: "Id");
                    table.ForeignKey(
                        name: "FK_TripRequests_Users_RequestedByUserId",
                        column: x => x.RequestedByUserId,
                        principalTable: "Users",
                        principalColumn: "Id");
                });

            migrationBuilder.CreateIndex(
                name: "IX_TripRequests_HandledByUserId",
                table: "TripRequests",
                column: "HandledByUserId");

            migrationBuilder.CreateIndex(
                name: "IX_TripRequests_RequestedByUserId",
                table: "TripRequests",
                column: "RequestedByUserId");

            migrationBuilder.CreateIndex(
                name: "IX_TripRequests_TripId",
                table: "TripRequests",
                column: "TripId");

            migrationBuilder.CreateIndex(
                name: "IX_TripRequests_Status_CreatedAtUtc",
                table: "TripRequests",
                columns: new[] { "Status", "CreatedAtUtc" });

            migrationBuilder.CreateIndex(
                name: "UX_TripRequests_OpenPerTrip",
                table: "TripRequests",
                column: "TripId",
                unique: true,
                filter: "[Status] = 'Open'");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "TripRequests");
        }
    }
}
