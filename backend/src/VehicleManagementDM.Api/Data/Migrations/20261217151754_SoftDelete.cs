using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <inheritdoc />
    public partial class SoftDelete : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "UX_Vehicles_RegistrationKey",
                table: "Vehicles");

            migrationBuilder.DropIndex(
                name: "UX_VehicleCategories_Name",
                table: "VehicleCategories");

            migrationBuilder.DropIndex(
                name: "UX_ParkingLots_Code",
                table: "ParkingLots");

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAtUtc",
                table: "Vehicles",
                type: "datetime2(3)",
                precision: 3,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAtUtc",
                table: "VehicleCategories",
                type: "datetime2(3)",
                precision: 3,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAtUtc",
                table: "Users",
                type: "datetime2(3)",
                precision: 3,
                nullable: true);

            migrationBuilder.AddColumn<DateTime>(
                name: "DeletedAtUtc",
                table: "ParkingLots",
                type: "datetime2(3)",
                precision: 3,
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "UX_Vehicles_RegistrationKey",
                table: "Vehicles",
                column: "RegistrationKey",
                unique: true,
                filter: "[DeletedAtUtc] IS NULL");

            migrationBuilder.CreateIndex(
                name: "UX_VehicleCategories_Name",
                table: "VehicleCategories",
                column: "Name",
                unique: true,
                filter: "[DeletedAtUtc] IS NULL");

            migrationBuilder.CreateIndex(
                name: "UX_ParkingLots_Code",
                table: "ParkingLots",
                column: "Code",
                unique: true,
                filter: "[DeletedAtUtc] IS NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "UX_Vehicles_RegistrationKey",
                table: "Vehicles");

            migrationBuilder.DropIndex(
                name: "UX_VehicleCategories_Name",
                table: "VehicleCategories");

            migrationBuilder.DropIndex(
                name: "UX_ParkingLots_Code",
                table: "ParkingLots");

            migrationBuilder.DropColumn(
                name: "DeletedAtUtc",
                table: "Vehicles");

            migrationBuilder.DropColumn(
                name: "DeletedAtUtc",
                table: "VehicleCategories");

            migrationBuilder.DropColumn(
                name: "DeletedAtUtc",
                table: "Users");

            migrationBuilder.DropColumn(
                name: "DeletedAtUtc",
                table: "ParkingLots");

            migrationBuilder.CreateIndex(
                name: "UX_Vehicles_RegistrationKey",
                table: "Vehicles",
                column: "RegistrationKey",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "UX_VehicleCategories_Name",
                table: "VehicleCategories",
                column: "Name",
                unique: true);

            migrationBuilder.CreateIndex(
                name: "UX_ParkingLots_Code",
                table: "ParkingLots",
                column: "Code",
                unique: true);
        }
    }
}
