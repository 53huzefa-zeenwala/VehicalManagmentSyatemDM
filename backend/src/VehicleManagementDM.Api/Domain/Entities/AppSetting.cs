namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>The single row of admin-editable settings (SET-01, DATABASE_DESIGN.md §3.14).</summary>
public class AppSetting
{
    public const int SingletonId = 1;

    public int Id { get; set; } = SingletonId;

    /// <summary>Prefix of new guard IDs. Letters only; never "ADM" (D-011, D-037, D-072).</summary>
    public string GuardIdPrefix { get; set; } = "DM";

    /// <summary>Minutes between overdue reminders (30, D-009, D-069).</summary>
    public int ReminderRepeatMinutes { get; set; } = 30;

    /// <summary>Oldest DM Guard app version allowed to use the API, e.g. "2.0.0"; null = no minimum (D-058).</summary>
    public string? MinGuardAppVersion { get; set; }

    /// <summary>Oldest DM Admin app version allowed to use the API; null = no minimum (D-058).</summary>
    public string? MinAdminAppVersion { get; set; }

    public byte[] RowVersion { get; set; } = [];
}
