using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class TypeSoftDelete : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "UX_VehicleTypes_CategoryId_Name",
                table: "VehicleTypes");

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAtUtc",
                table: "VehicleTypes",
                type: "datetime2(3)",
                precision: 3,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "UX_VehicleTypes_CategoryId_Name",
                table: "VehicleTypes",
                columns: new[] { "CategoryId", "Name" },
                unique: true,
                filter: "[DeletedAtUtc] IS NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "UX_VehicleTypes_CategoryId_Name",
                table: "VehicleTypes");

            migrationBuilder.DropColumn(
                name: "DeletedAtUtc",
                table: "VehicleTypes");

            migrationBuilder.CreateIndex(
                name: "UX_VehicleTypes_CategoryId_Name",
                table: "VehicleTypes",
                columns: new[] { "CategoryId", "Name" },
                unique: true);
        }
    }
}
