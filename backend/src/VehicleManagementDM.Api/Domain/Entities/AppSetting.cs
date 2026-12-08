namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>The single row of admin-editable settings (SET-01, DATABASE_DESIGN.md §3.14).</summary>
public class AppSetting
{
    public const int SingletonId = 1;

    public int Id { get; set; } = SingletonId;

    /// <summary>Prefix of new staff IDs. Letters only; never "ADM" (D-037).</summary>
    public string StaffIdPrefix { get; set; } = "DM";

    /// <summary>
    /// No longer used (D-069: reminders start at the end of the GST day). Kept only so DM Admin before 1.1.2 can still
    /// read its Settings; drop once every admin app is 1.1.2 or newer.
    /// </summary>
    public int ReminderDelayMinutes { get; set; } = 120;

    /// <summary>Minutes between later reminders (30, D-009).</summary>
    public int ReminderRepeatMinutes { get; set; } = 30;

    /// <summary>Oldest DM Staff app version allowed to use the API, e.g. "1.0.2"; null = no minimum (D-058).</summary>
    public string? MinStaffAppVersion { get; set; }

    /// <summary>Oldest DM Admin app version allowed to use the API; null = no minimum (D-058).</summary>
    public string? MinAdminAppVersion { get; set; }

    public byte[] RowVersion { get; set; } = [];
}
