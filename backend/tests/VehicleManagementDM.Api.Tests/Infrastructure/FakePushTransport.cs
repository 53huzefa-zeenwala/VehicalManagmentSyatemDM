using System.Collections.Concurrent;
using VehicleManagementDM.Api.Features.Notifications;

namespace VehicleManagementDM.Api.Tests.Infrastructure;

/// <summary>Stands in for Firebase in tests: records every push and can report chosen tokens as no longer valid.</summary>
public sealed class FakePushTransport : IPushTransport
{
    private readonly ConcurrentQueue<(string Token, PushMessage Message)> _sent = new();

    public ConcurrentDictionary<string, bool> InvalidTokens { get; } = new();

    public bool IsEnabled => true;

    public IReadOnlyList<(string Token, PushMessage Message)> Sent => _sent.ToList();

    public Task<IReadOnlyList<PushResult>> SendAsync(IReadOnlyList<(string Token, PushMessage Message)> pushes, CancellationToken cancellationToken)
    {
        var results = new List<PushResult>();
        foreach (var push in pushes)
        {
            if (InvalidTokens.ContainsKey(push.Token))
            {
                results.Add(PushResult.InvalidToken);
                continue;
            }

            _sent.Enqueue(push);
            results.Add(PushResult.Sent);
        }

        return Task.FromResult<IReadOnlyList<PushResult>>(results);
    }

    /// <summary>Waits until pushes matching <paramref name="match"/> have been sent (the dispatcher runs in the background).</summary>
    public async Task<List<(string Token, PushMessage Message)>> WaitForAsync(
        Func<(string Token, PushMessage Message), bool> match, int count = 1)
    {
        var deadline = DateTime.UtcNow.AddSeconds(10);
        while (true)
        {
            var found = Sent.Where(match).ToList();
            if (found.Count >= count || DateTime.UtcNow > deadline)
            {
                return found;
            }

            await Task.Delay(50);
        }
    }
}
