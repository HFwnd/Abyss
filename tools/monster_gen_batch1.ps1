﻿# M1 monster sprites batch1: 6 monsters x (idle+attack), 1024 gen on flat grey bg
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$Neg = "multiple creatures, human, text, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark"

$M = @(
  @{ id="em01"; seed=20261301; name="gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal fur, glowing red eyes";
     idle="calm crouched low stalking pose, four legs planted, head low";
     atk="lunge attack pose, body stretched forward, jaws wide open biting, claws out" },
  @{ id="em02"; seed=20261302; name="undead skeletal archer, tattered olive hood and cloak, bone bow, bone arrow quiver on back, faint green soul flame in eye sockets";
     idle="standing ready pose, bow lowered at side";
     atk="bow fully drawn aiming forward, arrow nocked, cloak blown back" },
  @{ id="em03"; seed=20261303; name="giant soul bat, ragged membranous wings, exposed ribs, dark violet body, cyan soul glow in chest";
     idle="hovering pose, wings spread wide mid-flap";
     atk="diving attack pose, wings swept back, jaws open diving down-forward" },
  @{ id="em04"; seed=20261304; name="heavily armored shell guardian, rusted iron plates, massive front tower shield with worn face relief, short heavy legs, ember glowing cracks";
     idle="standing guard pose, shield planted on ground";
     atk="shield bash attack pose, shield thrust forward, body braced behind it" },
  @{ id="em05"; seed=20261305; name="bloated plague beetle, olive green carapace, translucent lime pustules on back, small stubby legs, dripping fluid";
     idle="slow crawling pose, low rounded body";
     atk="ramming charge pose, head lowered and thrust forward, pustules swelling" },
  @{ id="em06"; seed=20261306; name="floating hooded soul priest, tattered dark violet robe, broken chains drifting, lantern staff with cyan flame, no legs, robe tapers to mist";
     idle="floating still pose, lantern staff held at side";
     atk="casting pose, lantern staff raised high, glowing cyan soul orb between open hand and staff" }
)

function Submit($m, $pose, $poseName) {
    $pos = "$Prefix , $($m.name), $pose"
    $wf = [ordered]@{
        "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
        "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $pos; clip = @("1", 1) } }
        "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $Neg; clip = @("1", 1) } }
        "4" = @{ class_type = "EmptyLatentImage"; inputs = @{ width = 1024; height = 1024; batch_size = 1 } }
        "6" = @{ class_type = "KSampler"; inputs = @{
            seed = $m.seed; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
            denoise = 1.0; model = @("1", 0); positive = @("2", 0); negative = @("3", 0); latent_image = @("4", 0) } }
        "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$($m.id)_$poseName"; images = @("7", 0) } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $($m.id) $poseName seed=$($m.seed)"
    return $r.prompt_id
}

$jobs = @()
foreach ($m in $M) {
    foreach ($p in @("idle", "atk")) {
        $pose = if ($p -eq "idle") { $m.idle } else { $m.atk }
        $jobs += @{ id = $m.id; seed = $m.seed; pose = $p; pid = (Submit $m $pose $p); done = $false }
    }
}

$deadline = (Get-Date).AddMinutes(25)
while ($jobs | Where-Object { -not $_.done }) {
    if ((Get-Date) -gt $deadline) { throw "TIMEOUT" }
    Start-Sleep -Seconds 10
    foreach ($j in $jobs) {
        if ($j.done) { continue }
        try {
            $h = Invoke-RestMethod -Uri "$Comfy/history/$($j.pid)" -Method Get
            $e = $h.$($j.pid)
            if ($e -and $e.outputs -and $e.status.status_str -eq "success") {
                $img = @($e.outputs.PSObject.Properties | ForEach-Object { $_.Value.images } | Where-Object { $_.type -eq "output" } | Select-Object -First 1)
                if ($img.Count -ge 1) {
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "$($j.id)_$($j.pose)_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.id) $($j.pose)"
                }
            }
        } catch { }
    }
}
Write-Host "ALL GEN DONE: $((Get-ChildItem $Stage).Count) raw files"