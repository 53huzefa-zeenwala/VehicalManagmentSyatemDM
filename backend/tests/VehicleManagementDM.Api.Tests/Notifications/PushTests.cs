using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using VehicleManagementDM.Api.BackgroundJobs;
using VehicleManagementDM.Api.Common.Errors;
using VehicleManagementDM.Api.Features.Notifications;
using VehicleManagementDM.Api.Tests.Infrastructure;

namespace VehicleManagementDM.Api.Tests.Notifications;

/// <summary>Push notifications to phones (D-061): device tokens and sending through Firebase.</summary>
[Collection(ApiCollection.Name)]
public sealed class PushTests(ApiFactory factory)
{
    private static string NewToken() => $"fcm-{Guid.NewGuid():N}";

    private static HttpRequestMessage Remove(string token) =>
        new(HttpMethod.Delete, "/api/v1/devices/push-token") { Content = JsonContent.Create(new { token }) };

    private Task<int?> OwnerOfAsync(string token) =>
        factory.WithDbAsync((db, _) => db.DeviceTokens.Where(t => t.Token == token).Select(t => (int?)t.UserId).SingleOrDefaultAsync());

    [Fact]
    public async Task A_phone_token_belongs_to_whoever_signed_in_last_and_is_removed_at_sign_out()
    {
        var world = await TripWorld.CreateAsync(factory);
        var token = NewToken();

        Assert.Equal(HttpStatusCode.NoContent, (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token })).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token })).StatusCode);
        Assert.Equal(world.StaffUser.Id, await OwnerOfAsync(token));

        // Someone else signs in on the same phone: the token moves to them.
        var (other, otherClient) = await world.AnotherStaffAsync();
        (await otherClient.PutAsJsonAsync("/api/v1/devices/push-token", new { token })).EnsureSuccessStatusCode();
        Assert.Equal(other.Id, await OwnerOfAsync(token));

        // The first person can no longer remove it; the owner can.
        Assert.Equal(HttpStatusCode.NoContent, (await world.Staff.SendAsync(Remove(token))).StatusCode);
        Assert.Equal(other.Id, await OwnerOfAsync(token));
        Assert.Equal(HttpStatusCode.NoContent, (await otherClient.SendAsync(Remove(token))).StatusCode);
        Assert.Null(await OwnerOfAsync(token));

        await ApiAssert.ErrorAsync(
            await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token = "short" }),
            HttpStatusCode.BadRequest,
            ErrorCodes.ValidationFailed);
        Assert.Equal(
            HttpStatusCode.Unauthorized,
            (await factory.CreateApiClient().PutAsJsonAsync("/api/v1/devices/push-token", new { token = NewToken() })).StatusCode);
    }

    [Fact]
    public async Task Notifications_are_pushed_to_every_phone_of_each_recipient_and_dead_tokens_are_removed()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (phone1, phone2, dead) = (NewToken(), NewToken(), NewToken());
        foreach (var token in new[] { phone1, phone2, dead })
        {
            (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token })).EnsureSuccessStatusCode();
        }

        factory.Push.InvalidTokens[dead] = true;
        var trip = await world.StartedTripAsync();
        await factory.WithDbAsync(db => db.Trips.Where(t => t.Id == trip.Id)
            .ExecuteUpdateAsync(s => s.SetProperty(t => t.NextReminderAtUtc, DateTime.UtcNow.AddMinutes(-1))));
        await factory.Services.GetServices<IHostedService>().OfType<ReminderJob>().Single().RunOnceAsync(CancellationToken.None);

        var pushes = await factory.Push.WaitForAsync(p => p.Token == phone1 || p.Token == phone2, count: 2);
        Assert.Equal(new[] { phone1, phone2 }.Order(), pushes.Select(p => p.Token).Order());
        Assert.All(pushes, p =>
        {
            Assert.Equal(world.StaffUser.Id, p.Message.UserId);
            Assert.Equal("TripReminder", p.Message.Type);
            Assert.Equal("Trip", p.Message.TargetType);
            Assert.Equal(trip.Id, p.Message.TargetId);
            Assert.False(string.IsNullOrWhiteSpace(p.Message.Title));
        });

        // Firebase said the third token is no longer valid: it is deleted.
        var deadline = DateTime.UtcNow.AddSeconds(10);
        while (await OwnerOfAsync(dead) is not null && DateTime.UtcNow < deadline)
        {
            await Task.Delay(50);
        }

        Assert.Null(await OwnerOfAsync(dead));
        Assert.Equal(world.StaffUser.Id, await OwnerOfAsync(phone1));
    }

    [Fact]
    public async Task Changing_the_password_unlinks_every_phone_until_it_registers_again()
    {
        var world = await TripWorld.CreateAsync(factory);
        var (thisPhone, otherPhone) = (NewToken(), NewToken());
        (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token = thisPhone })).EnsureSuccessStatusCode();
        (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token = otherPhone })).EnsureSuccessStatusCode();

        (await world.Staff.PostAsJsonAsync(
            "/api/v1/auth/change-password",
            new { currentPassword = ApiFactory.DefaultPassword, newPassword = "Changed-Pass-123" })).EnsureSuccessStatusCode();
        Assert.Null(await OwnerOfAsync(thisPhone));
        Assert.Null(await OwnerOfAsync(otherPhone));

        // The app registers its own phone again right after the change.
        (await world.Staff.PutAsJsonAsync("/api/v1/devices/push-token", new { token = thisPhone })).EnsureSuccessStatusCode();
        Assert.Equal(world.StaffUser.Id, await OwnerOfAsync(thisPhone));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("missing.json")]
    [InlineData("damaged.json")]
    public void Push_is_off_without_a_usable_key_and_the_API_still_starts(string? keyFile)
    {
        var folder = Directory.CreateTempSubdirectory("dm-push-");
        try
        {
            File.WriteAllText(Path.Combine(folder.FullName, "damaged.json"), "{ not a key");
            var configuration = new ConfigurationBuilder()
                .AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["Firebase:ServiceAccountKeyPath"] = keyFile is null ? null : Path.Combine(folder.FullName, keyFile),
                })
                .Build();
            var services = new ServiceCollection().AddLogging().AddPush(configuration);
            using var provider = services.BuildServiceProvider();

            Assert.IsType<DisabledPushTransport>(provider.GetRequiredService<IPushTransport>());
        }
        finally
        {
            folder.Delete(recursive: true);
        }
    }

    [Fact]
    public void A_push_carries_the_notification_time_channel_and_target()
    {
        var created = new DateTime(2026, 12, 5, 15, 30, 0, DateTimeKind.Utc);
        var message = FirebasePushTransport.ToFirebase(
            "token-1", new PushMessage(7, 42, "TransferCancelled", "Title", "Body", "Transfer", 9, created));

        // Without it the SDK sends year 0001 and Android shows and sorts the notice by that.
        Assert.Equal(created, message.Android.Notification.EventTimestamp);
        Assert.Equal(FirebasePushTransport.AndroidChannelId, message.Android.Notification.ChannelId);
        Assert.Equal("n42", message.Android.Notification.Tag);
        Assert.Equal(("7", "Transfer", "9"), (message.Data["userId"], message.Data["targetType"], message.Data["targetId"]));
    }
}
