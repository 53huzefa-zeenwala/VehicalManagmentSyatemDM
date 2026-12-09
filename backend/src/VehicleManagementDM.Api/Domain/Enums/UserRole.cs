namespace VehicleManagementDM.Api.Domain.Enums;

/// <summary>Role stored on every account; decides which app signs in and what the API allows (D-053, D-072).</summary>
public enum UserRole
{
    Admin,
    Guard,
}
