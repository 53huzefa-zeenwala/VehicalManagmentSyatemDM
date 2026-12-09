using VehicleManagementDM.Api.Domain.Enums;

namespace VehicleManagementDM.Api.Domain.Entities;

/// <summary>One overdue reminder sent to one admin about a trip (D-069, D-072; A-04 reminder log).</summary>
public class ReminderLog
{
    public long Id { get; set; }

    public int TripId { get; set; }

    public int RecipientUserId { get; set; }

    public int ReminderNumber { get; set; }

    public DateTime SentAtUtc { get; set; }
}

/// <summary>An entry in a user's in-app notification list (NTF-03, D-061).</summary>
public class Notification
{
    public long Id { get; set; }

    public int UserId { get; set; }

    public NotificationType Type { get; set; }

    public string Title { get; set; } = string.Empty;

    public string Body { get; set; } = string.Empty;

    /// <summary>What tapping the notification opens: "Trip".</summary>
    public string? TargetType { get; set; }

    public int? TargetId { get; set; }

    public DateTime CreatedAtUtc { get; set; }

    public DateTime? ReadAtUtc { get; set; }
}
