using System;
using System.Linq;
using LabApi.Features.Wrappers;
using LabApi.Loader;

namespace Scp181.Services;

internal sealed class OpeningDraftHost
{
    private readonly Func<bool> _active;
    private readonly Func<bool> _completed;
    internal bool IsPending => _active() && !_completed();
    internal Func<Player, bool> IsClaimed { get; }
    internal Func<Player, bool>? Reserved { get; }
    internal Func<string, Player[], Func<Player, bool>, bool>? Select { get; }

    private OpeningDraftHost(Type type)
    {
        _active = Bind<Func<bool>>(type, "get_IsHostActive")!;
        _completed = Bind<Func<bool>>(type, "get_IsDraftCompleted")!;
        IsClaimed = Bind<Func<Player, bool>>(type, "IsClaimed")!;
        Reserved = Bind<Func<Player, bool>>(type, "HasOpeningPreference");
        Select = Bind<Func<string, Player[], Func<Player, bool>, bool>>(type, "TryAssignOpeningVolunteer");
    }

    internal static OpeningDraftHost? Find()
    {
        var type = PluginLoader.EnabledPlugins.FirstOrDefault(p => p.Name == "WarmupScpSelector")
            ?.GetType().Assembly.GetType("WarmupScpSelector.Roles.RoundRoles");
        return type?.GetMethod("TryAssignOpeningVolunteer") == null ? null : new OpeningDraftHost(type);
    }

    private static T? Bind<T>(Type type, string name) where T : Delegate =>
        (T?)type.GetMethod(name)?.CreateDelegate(typeof(T));
}
