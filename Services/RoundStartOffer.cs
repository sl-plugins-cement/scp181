using System;
using System.Linq;
using LabApi.Features.Wrappers;

namespace Scp181.Services;

/// <summary>
/// ReinforcementsSystem decides who gets which special role as the round starts. This tells it who can be SCP-181 and
/// how. Without that plugin nobody gets the role by itself; staff can still assign it.
/// </summary>
internal sealed class RoundStartOffer(string role, Func<int, bool> mayCome, Func<Player, bool> fits,
    Func<Player, bool> give, Func<Player, float>? preference = null)
{
    private IDisposable? _offer;
    private Action<string, Player>? _end;

    /// <summary>Call it once all plugins are loaded. Another call renews the offer.</summary>
    internal void Make()
    {
        Withdraw();
        // By type, not by assembly: the file may be renamed when it is loaded.
        Type? roles = AppDomain.CurrentDomain.GetAssemblies()
            .Select(assembly => assembly.GetType("StarRiver.Roles.OpeningRoles")).LastOrDefault(type => type != null);
        if (roles == null) return;
        var offer = (Func<string, Func<int, bool>, Func<Player, bool>, Func<Player, bool>, Func<Player, float>?, IDisposable>)
            Delegate.CreateDelegate(typeof(Func<string, Func<int, bool>, Func<Player, bool>, Func<Player, bool>, Func<Player, float>?, IDisposable>), roles, "Offer");
        _end = (Action<string, Player>)Delegate.CreateDelegate(typeof(Action<string, Player>), roles, "End");
        _offer = offer(role, mayCome, fits, give, preference);
    }

    internal void Withdraw()
    {
        _offer?.Dispose();
        _offer = null;
    }

    /// <summary>The player lives on without the role, so another one may be given to them.</summary>
    internal void End(Player player) => _end?.Invoke(role, player);
}
