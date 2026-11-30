param($Context)
# SCP-181 fixed item-copy chance through one client. The server's `scp181 status` percentage picks
# the branch: 100.00% (tests/copy-chance.config.yml) expects every successful pickup to copy,
# 0.00% (tests/copy-chance-zero.config.yml) expects none. Setup uses RA and the local-only probe;
# the pickups are native client input. Package Scp181.dll, HsmAdapter.dll and Scp181DamageProbe.dll.
$ErrorActionPreference = 'Stop'
$ev = $Context.Evidence
$id = [int]$Context.Actor.id
$result = [ordered]@{ pickups = @(); screenshots = [ordered]@{} }

function Note([string]$text) { "[$((Get-Date).ToString('HH:mm:ss.fff'))] $text" | Add-Content "$ev\walkthrough.log" -Encoding utf8 }
function Server([string]$command) { $reply = (Invoke-LabServer $command | Out-String).Trim(); Note "> $command"; Note $reply; $reply }
function PlayerState([int]$playerId) { @((Get-LabSnapshot).players | Where-Object id -eq $playerId)[0] }
function WaitFor([scriptblock]$condition, [string]$message, [int]$seconds = 20) {
    $deadline = (Get-Date).AddSeconds($seconds)
    do { $value = & $condition; if ($value) { return $value }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $deadline)
    throw $message
}
function Save { $result | ConvertTo-Json -Depth 8 | Set-Content "$ev\scenario.json" -Encoding utf8 }
function ItemCount() { @((PlayerState $id).items).Count }
function Count([string]$type) { @((PlayerState $id).items | Where-Object { $_ -eq $type }).Count }
# ReinforcementsSystem blocks assignment while its initial role selection is pending (up to 60 s).
function Assign([int]$playerId) {
    $deadline = (Get-Date).AddSeconds(100)
    do {
        $reply = Server "/scp181 set $playerId"
        if ($reply -match '已将玩家') { return }
        Start-Sleep -Seconds 3
    } while ((Get-Date) -lt $deadline)
    throw "scp181 set $playerId was not accepted: $reply"
}
function Fill([int]$target) {
    $null = Server "/clear $id"
    $null = WaitFor { (ItemCount) -eq 0 } 'Inventory did not clear' 10
    for ($i = 0; $i -lt $target; $i++) { $null = Server "/give $id 35"; Start-Sleep -Milliseconds 200 }
    $null = WaitFor { (ItemCount) -eq $target } "Inventory did not reach $target items" 10
}
# Start from `base` Coins (`/give` takes the numeric ItemType, Coin = 35) (native category limits refuse a second stack of Medkits or SCP items,
# which copies bypass), drop one fixture pickup, collect it with native input and record the item delta.
function Pickup([string]$type, [int]$expectDelta, [string]$shot, [int]$base = 0) {
    Fill $base
    $before = ItemCount
    $drop = Server "/damageprobe pickup $id $type"
    if ($drop -notmatch 'pickup serial=') { throw "Pickup fixture failed: $drop" }
    Start-Sleep -Seconds 3
    # A native search can be interrupted right after the previous pickup; retry once before failing.
    try { $null = Invoke-LabPickup -Type $type }
    catch { Note "PICKUP retry: $($_.Exception.Message)"; Start-Sleep -Seconds 3; $null = Invoke-LabPickup -Type $type }
    if ($shot) { $result.screenshots[$shot] = Invoke-LabScreenshot -Name $shot }
    $after = ItemCount
    $result.pickups += [ordered]@{ type = $type; before = $before; after = $after; delta = $after - $before; expected = $expectDelta }
    Note "PICKUP $type $before -> $after (expected +$expectDelta)"
    if ($after - $before -ne $expectDelta) { throw "$type pickup at $before items gave +$($after - $before), expected +$expectDelta" }
}
# --- Round and SCP-181 assignment ------------------------------------------------------------------
$start = Server '/forcestart'
if ($start -notmatch 'Forced round start') { throw "Round did not start: $start" }
WaitFor { (Server '/roundtime') -match 'Round time:' } 'Round time did not start' 20 | Out-Null
Start-Sleep -Seconds 3
foreach ($command in '/decontamination disable', '/wave forcepause NTF true', '/wave forcepause Chaos true', '/reinforcements auto off') { $null = Server $command }
$null = Server "/forcerole $id ClassD"
$null = WaitFor { (PlayerState $id).role -eq 'ClassD' } 'Actor did not respawn as Class-D'
Assign $id
$null = Server "/god $id enable"
$status = Server '/scp181 status'
$result.status = $status
if ($status -notmatch "ID: $id\b") { throw 'scp181 status does not list the actor' }
$full = $status -match '100(\.00)?\s?%'
if (-not $full -and $status -notmatch '(^|[^\d.])0(\.00)?\s?%') { throw "Unexpected chance in status: $status" }
$result.mode = if ($full) {
    # Ordinary item: every pickup copies (a Medkit, three times, from an empty inventory).
    Pickup 'Medkit' 2 'copy-medkit'
    Pickup 'Medkit' 2 $null
    Pickup 'Medkit' 2 $null
    # Formerly rare items copy at the same fixed chance, back to back with no decay.
    Pickup 'SCP500' 2 'copy-scp500'
    Pickup 'SCP500' 2 $null
    Pickup 'Jailbird' 2 'copy-jailbird'
    Pickup 'Jailbird' 2 $null
    # Room check: 6 items fits original + copy, 7 only the original.
    Pickup 'Medkit' 2 'copy-fits-at-6' 6
    Pickup 'Medkit' 1 'no-copy-at-7' 7
} else {
    # Chance 0: no ordinary or formerly rare pickup is ever copied.
    Pickup 'Medkit' 1 'no-copy-medkit'
    Pickup 'Medkit' 1 $null
    Pickup 'Medkit' 1 $null
    Pickup 'SCP500' 1 'no-copy-scp500'
    Pickup 'Jailbird' 1 'no-copy-jailbird'
}

$null = Server '/scp181 clear'
$result.final = PlayerState $id
Save
