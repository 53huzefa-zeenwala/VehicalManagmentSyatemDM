namespace VehicleManagementDM.Api.Domain.Enums;

/// <summary>Vehicle status (VEH-03). Active is set only by trips.</summary>
public enum VehicleStatus
{
    Available,
    Active,
    Inactive,
    UnderMaintenance,
}

/// <summary>Trip state (D-072): a guard scans it In, or an admin ends it (D-063); <c>Trip.EndedByUserId</c> says who.</summary>
public enum TripStatus
{
    Active,
    Ended,
}

/// <summary>Kinds of in-app notification (NTF-01..03).</summary>
public enum NotificationType
{
    TripOverdue,
    TripEndedByAdmin,
}

/// <summary>Parking lot type (LOT-01).</summary>
public enum LotType
{
    Open,
    Underground,
    Other,
}
