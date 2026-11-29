# SCP-181 (Lucky Charm)

An SCP:SL role plugin for LabAPI. At round start one player is quietly turned into **SCP-181**, a
lucky Class-D — occasional dodged hits and survived SCP attacks, item duplication and lucky door unlocks. SCP-181 has no objective beyond staying alive inside the facility.

- Framework: LabAPI 1.1.7+ / .NET Framework 4.8; no EXILED dependencies
- HUD: [HsmAdapter](https://github.com/sl-plugins-cement/HsmAdapter) over HintServiceMeow
- Source material: [SCP-181 - Lucky Charm](https://scp-wiki-cn.wikidot.mer.run/scp-181)

In-game text is Chinese by design; everything else in this repository is English.

## Features

### Selection

- At round start, when more than `MinPlayers` players are alive, one is picked: Class-D first,
  otherwise Tutorial/Scientist. SCPs, MTF and Chaos are never eligible.
- `scp181 set <name/id>` assigns the role manually. The command requires the RA
  **PlayersManagement** permission. Assigning another player does not remove existing SCP-181s.
- Multiple SCP-181 players can coexist, each with independent survival charges, effects and identity lines.
  `scp181 status` lists them all; `scp181 clear` removes all of them.
  Reassigning an existing SCP-181 refreshes their presentation without refilling charges.
- A player who is not already Class-D is respawned as Class-D. A Class-D target keeps their
  position and inventory.

When ReinforcementsSystem is installed, automatic selection waits for its initial manager and
spy ownership passes to finish (up to 60 seconds). Both automatic selection and `scp181 set`
exclude players it tracks as Facility Manager, GOC spy, or reinforcement members. Rejected manual
assignments preserve existing SCP-181 players. Install a ReinforcementsSystem build exposing
`IsTrackedRole(LabApi.Features.Wrappers.Player)` and `IsInitialRoleSelectionPending`; a missing or
failing API blocks assignment with a server error. Without ReinforcementsSystem, selection works
standalone. This check does not prevent another plugin assigning a new role to SCP-181 later.

### Orange identity line

While assigned, the player's look-at panel shows a bold orange `SCP-181` line under their
nickname, using the native custom-info field like ReinforcementsSystem's faction line. The
group badge (PlayerBadge, RA groups) is left untouched, and the line does not appear in the
**N** player list. With `keep_passives_after_escape` it stays after escape; HUD role card colors change with the team.
The original custom info and its visibility are restored on removal, death, reassignment, round
end or plugin disable, unless another plugin has replaced the line. Native look-at visibility
rules (distance, line of sight, etc.) still apply.

### Passives

1. **Item duplication** — chance is `CopyChance × (rare ? RareCopyChanceMultiplier : 1) / (1 + (spentLuck / CopyLuckHalfPoint) ^ CopyDecaySteepness)`.
   Common copies spend one luck; rare copies spend `RareCopyWeight`. With half-point 8 and
   exponent 4, five common copies retain 87% of initial odds, eight retain 50%, and twelve 16%.
   Initial defaults are 10% common / 5% rare. Spent luck recovers at 2 per minute starting
   30 seconds after the latest successful copy, never below zero, lazily on reads and copies.
   Luck is shared across items per assignment, persists through presentation refreshes, and
   resets on removal. `scp181 status` shows current common/rare chances, spent luck and rare spent.
   Rare chance additionally multiplies by `RareCopyDecayPerUse ^ rareSpent` (default 0.7).
   Each successful rare copy adds one rare spent; it recovers with the same delay and rate as
   shared luck and resets on removal. Common chance is unaffected by rare spent.
   The copy is only granted when the inventory has room for both, so a pickup can never be
   swallowed by a full inventory.
2. **Dodge** — any attack that reaches SCP-181 has a `DodgeChance` chance of being negated
   outright. The attacker sees a countdown notice.
3. **Damage reduction table** — `DamageReductionTable` maps a damage source to the fraction of
   damage that still lands. Keys are native damage aliases or firearm `ItemType` names; a specific weapon type wins over
   the generic `Firearm` key, and the attacker's role name is tried last.
4. **Lucky SCP cap** — each SCP hit has a `ScpDamageCapChance` chance of being capped at
   `ScpDamageCap`. A capped instant-kill ability (SCP-173's neck snap, SCP-049's instakill,
   SCP-106's grab) becomes capped damage; an uncapped one kills, and last stand does not apply.
5. **Status effect immunity** — damage-over-time from bleeding, poison, hypothermia and similar
   status effects never lands, and those debuffs are stripped twice a second. SCP attack states
   are not curable ailments and are left alone: SCP-049's cardiac arrest, SCP-106's corrosion and
   the Pocket Dimension run their course (stripping them stops those SCPs finishing their attacks),
   and their damage takes the SCP cap roll above. SCP-3114's strangulation takes
   the cap roll but is never dodged, because the hold breaks as soon as a tick is refused.
   Shared movement effects (`Ensnared` and `Concussed`) are preserved. Severed hands from
   SCP-330 is not a status effect here: its bleed-out lands and kills after the last stand.
6. **Last stand** — a lethal hit is survived on 1 HP, `SurviveChances` times per assignment,
   followed by `SurviveImmunitySeconds` of full immunity. Lethality is evaluated after native damage reduction and shields.
7. **Pocket Dimension escape** — the first lethal Pocket Dimension outcome per assignment is
   converted into a successful exit instead of a death, with the same aftermath the game applies
   to a normal exit.
8. **Lucky unlocks** — keycard doors and SCP locker chambers open with `UnlockChance`.
   SCP-079's own doors and anything SCP-079 has locked are excluded. A failed roll is held for
   `UnlockRerollCooldownSeconds` so spamming the interact key cannot force an open.
9. **Escape ends the role** — a completed escape as MTF or Chaos removes the identity and every
   passive, like any other role change. Set `KeepPassivesAfterEscape` to keep them; the role card
   then turns MTF blue `#4DA6FF` or Chaos dark green `#1E6B3A`.

Scripted terminations — the Alpha Warhead, pit crushing, SCP-079 recontainment, the friendly-fire
detector and the RA `kill` command — bypass every mitigation above on purpose. SCP-181 is a
survivability role, not an exemption from the round's own kill switches.

### Death broadcast

- CASSIE announces `SCP-181 HAS BEEN CONTAINED SUCCESSFULLY`.
- A server-wide broadcast names the killer.

## Configuration

LabAPI generates `LabAPI/configs/<port>/Scp181/config.yml` on first load.
Copy option values from an older config into this file, without its outer `scp181:` section.
Weapon-specific keys now use native names such as `GunCOM15`, `GunE11SR` and `GunAK`.
Common damage keys include `Firearm`, `Scp173`, `Scp049`, `Scp0492`, `Scp106`, `Scp096`,
`Scp3114`, `Strangled`, `PocketDimension`, `Fall`, `Explosion`, `Tesla`, `Poison` and `Bleeding`.
Other native handlers use their class name without the `DamageHandler` suffix.

| Option | Default | Meaning |
|---|---|---|
| `min_players` | `5` | Alive player count that must be exceeded for a round-start pick |
| `copy_chance` | `0.1` | Initial common duplication chance |
| `copy_luck_half_point` | `8` | Spent luck at half odds; invalid/nonpositive values use 8 |
| `copy_decay_steepness` | `4` | Curve exponent; invalid/nonpositive values use 4 |
| `copy_luck_recovery_per_minute` | `2` | Recovery rate; nonpositive/nonfinite values disable recovery |
| `copy_luck_recovery_delay_seconds` | `30` | Delay since latest successful copy; nonpositive/nonfinite values use zero |
| `rare_copy_chance_multiplier` | `0.5` | Additional rare-item chance multiplier (0–1) |
| `rare_copy_decay_per_use` | `0.7` | Additional multiplier per recoverable successful rare copy (clamped 0–1) |
| `rare_copy_weight` | `3` | Luck spent per successful rare copy (minimum 1) |
| `rare_copy_items` | `Jailbird, MicroHID, ParticleDisruptor, GunSCP127, GunFRMG0, KeycardO5, SCP500, SCP207, AntiSCP207, SCP268, SCP1853, SCP2176, SCP244a, SCP244b, SCP1344, SCP018` | High-value weapons, highest-access keycard and SCP consumables using rare odds and cost |
| `dodge_chance` | `0.05` | Chance an attack is negated |
| `damage_reduction_table` | empty | Damage source → fraction of damage kept |
| `scp_damage_cap` | `10` | Cap per capped SCP hit, and the value a capped SCP instant kill becomes |
| `scp_damage_cap_chance` | `0.12` | Chance an SCP hit is capped |
| `unlock_chance` | `0.3` | Keycard door / SCP locker unlock chance |
| `unlock_reroll_cooldown_seconds` | `8` | Hold time on a failed unlock roll |
| `survive_chances` | `1` | Last-stand charges |
| `survive_immunity_seconds` | `1.5` | Immunity window after a last stand |
| `pocket_escape_chances` | `1` | Guaranteed Pocket Dimension escapes |
| `keep_passives_after_escape` | `false` | Keep SCP-181 after escaping as MTF or Chaos |
| `damage_reduction_intensity` | `6` | `DamageReduction` intensity; the game keeps `1 - intensity * 0.005` of the damage, so 50 is −25% and 200 is immune |
| `bodyshot_reduction_intensity` | `0` | `BodyshotReduction` intensity; the game clamps this at 4 (−15%) |
| `scp_color` / `ntf_color` / `chaos_color` | orange / blue / dark green | Role card colors |
| `role_intro_y` / `dodge_msg_y` / `survive_msg_y` | `1000` / `800` / `780` | HSM Y coordinates |
| `cassie_transmission` / `death_announce` | … | Death broadcast text |
| `hint_display` | see below | Hint display provider settings |

### Hints

The default `role_intro_y` is now `1000`. Existing configs retain their saved value; change
`role_intro_y: 900` to `role_intro_y: 1000` to move the introduction in an existing installation.

Hints go through the plugin's provider (`Services/`) into one HsmAdapter scope with stable keys
(`tag_prefix` plus `role`, `dodge`, `survive` or `copy`), so they compose with other plugins
instead of fighting them. The role card is persistent. While visible, the dodge, last-stand and
copy notices reserve a centred 1100 x 60 band on the adapter's shared canvas, so other plugins'
adapter notices are placed around them. When HintServiceMeow is unavailable the plugin logs once
and displays nothing. Set `hint_display.enable_vanilla_fallback` to `true` to opt into throttled
vanilla hints instead.

## Building

```
dotnet build -c Release
```

The build references HsmAdapter from source. Set `SCPSL_METAREPO` to the metarepo checkout, or clone
[`sl-plugins-cement/HsmAdapter`](https://github.com/sl-plugins-cement/HsmAdapter) and pass
`-p:HsmAdapterProject=<path to HsmAdapter.csproj>`. Without either, the build stops with an error
naming both options.

With `SCPSL_METAREPO` set, the game references come from the metarepo's synced `.deps`; otherwise the
project checks the standard Steam dedicated-server install. Always build against the target server's assemblies.
To override the location in PowerShell:

```powershell
dotnet build -c Release -p:SCP_SL_MANAGED="D:\steam\steamapps\common\SCP Secret Laboratory Dedicated Server\SCPSL_Data\Managed"
```

Install `bin/Release/net48/Scp181.dll` in the server's
`%APPDATA%/SCP Secret Laboratory/LabAPI/plugins/global/` (or `plugins/<port>/`) and restart.
Remove the previous SCP-181 plugin from its old loader directory before using this build.
Also install the matching `HsmAdapter.dll` from that HsmAdapter build (exactly one copy per port)
in the same LabAPI plugin folder; LabAPI cannot enable SCP-181 without it. Do not copy the game
reference assemblies.
HintServiceMeow is optional and must be a LabAPI-compatible build; the identity line and passives
work without it. HUD hints follow the fallback option described above.

See `tests/README.md` for offline regression checks and the in-game checklist.

## Death cinematic integration

Plugins replacing a lethal hit with a delayed death cinematic can call
`Scp181.MainClass.TryPreventDeath(PlayerDyingEventArgs)` before starting the effect. It returns
true only when last stand restores 1 HP and cancels the supplied death event, spending one charge.
False leaves the event unchanged. Disabled SCP-181 and scripted instant kills return false.
ReinforcementsSystem uses this optional API for O-11 and Lacuna; install matching builds of both plugins.

With a compatible WarmupScpSelector, the SCP-181 gallery coin gives eligible volunteers first pick during automatic opening selection. The population gate and existing identity checks still apply.
