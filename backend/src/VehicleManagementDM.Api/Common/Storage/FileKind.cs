namespace VehicleManagementDM.Api.Common.Storage;

/// <summary>The kinds of stored files; each has its own folder and URL segment (ARCHITECTURE.md §11).</summary>
public enum FileKind
{
    VehiclePhoto,

    /// <summary>A guard's or admin's photo.</summary>
    PersonPhoto,

    Signature,
}
