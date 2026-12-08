using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace VehicleManagementDM.Api.Data.Migrations
{
    /// <summary>
    /// D-069: reminders and "overdue" start at the end of the GST day a trip started or a transfer left, not after a
    /// delay. Reschedules what is open now: anything whose end of day is still ahead goes back to "not overdue" (its
    /// reminder count restarts; the reminder log keeps what was sent). Anything already past its end of day keeps its
    /// schedule. Data only, no schema change.
    /// </summary>
    public partial class RemindersAtEndOfDay : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                UPDATE t SET t.[NextReminderAtUtc] = e.[EndOfDayUtc], t.[ReminderCount] = 0
                FROM [Trips] t
                CROSS APPLY (SELECT DATEADD(HOUR, -4, CAST(DATEADD(DAY, 1, CAST(DATEADD(HOUR, 4, t.[StartedAtUtc]) AS date)) AS datetime2)) AS [EndOfDayUtc]) e
                WHERE t.[Status] = 'Active' AND e.[EndOfDayUtc] > SYSUTCDATETIME();
                """);
            migrationBuilder.Sql("""
                UPDATE t SET t.[NextReminderAtUtc] = e.[EndOfDayUtc], t.[ReminderCount] = 0
                FROM [Transfers] t
                CROSS APPLY (SELECT DATEADD(HOUR, -4, CAST(DATEADD(DAY, 1, CAST(DATEADD(HOUR, 4, t.[DepartedAtUtc]) AS date)) AS datetime2)) AS [EndOfDayUtc]) e
                WHERE t.[Status] = 'InTransit' AND e.[EndOfDayUtc] > SYSUTCDATETIME();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // Nothing to undo: the old delay-based times can't be rebuilt, and the next reminder simply comes later.
        }
    }
}
