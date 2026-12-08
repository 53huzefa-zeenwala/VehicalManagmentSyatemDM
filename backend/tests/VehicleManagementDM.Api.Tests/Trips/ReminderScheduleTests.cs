using VehicleManagementDM.Api.Common.Time;

namespace VehicleManagementDM.Api.Tests.Trips;

/// <summary>D-069: a trip or transfer is overdue, and reminders start, at the end of the GST day it started.</summary>
public sealed class ReminderScheduleTests
{
    [Theory]
    [InlineData("2026-12-08T06:00:00", "2026-12-08T20:00:00")] // 10:00 GST → midnight GST the same night
    [InlineData("2026-12-08T19:59:59", "2026-12-08T20:00:00")] // 23:59:59 GST → one second later
    [InlineData("2026-12-08T20:00:00", "2026-12-09T20:00:00")] // exactly 00:00 GST → the end of that new day
    [InlineData("2026-12-07T21:30:00", "2026-12-08T20:00:00")] // 01:30 GST on the 8th, still the 7th in UTC
    public void The_first_reminder_is_due_at_the_end_of_the_GST_day(string startedUtc, string expectedUtc)
    {
        var due = Gst.EndOfDayUtc(DateTime.Parse(startedUtc, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal));

        Assert.Equal(DateTime.Parse(expectedUtc, null, System.Globalization.DateTimeStyles.AdjustToUniversal | System.Globalization.DateTimeStyles.AssumeUniversal), due);
        Assert.Equal(DateTimeKind.Utc, due.Kind);
    }
}
