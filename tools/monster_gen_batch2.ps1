﻿# M1 monster re-roll batch2: EM01/EM03/EM04/EM06 with locked palette & clearer poses
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw2"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$Neg = "multiple creatures, human, text, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, red fur, orange fur, bright saturated colors, white armor, silver armor, fire aura, flame body"

$M = @(
  @{ id="em01"; seed=20261311;
     name="gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal black fur, glowing red eyes only, dark grey monochrome body palette, white bone accents";
     idle="calm crouched low stalking pose on four legs, head low, horizontal body";
     atk="horizontal lunge attack pose, entire body stretched low and forward, jaws wide open biting, front claws extended" },
  @{ id="em03"; seed=20261313;
     name="giant soul bat, ragged membranous wings, exposed ribs, dark violet body, cyan soul glow in chest";
     idle=$null;
     atk="diving attack pose, wings swept back and upward, body angled diagonally downward, jaws open, diving toward ground" },
  @{ id="em04"; seed=20261314;
     name="heavily armored shell guardian, rust brown and dark iron grey armor palette, massive rectangular tower shield covering the front of body, short heavy legs, ember glowing cracks in armor seams";
     idle="standing guard pose behind the tower shield, shield covering most of body front";
     atk="shield bash attack pose, tower shield thrust forward at an angle, legs braced low behind it" },
  @{ id="em06"; seed=20261316;
     name="floating hooded soul priest, tattered dark violet robe, hood with shadowed face, broken chains drifting around, slender staff with small cyan lantern, no legs, robe tapers to mist, no fire";
     idle="floating still pose, staff held vertically at side, lantern glowing faint cyan";
     atk=$null }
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
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$($m.id)_$poseName" + "_b2"; images = @("7", 0) } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $($m.id) $poseName seed=$($m.seed)"
    return $r.prompt_id
}

$jobs = @()
foreach ($m in $M) {
    if ($m.idle) { $jobs += @{ id = $m.id; seed = $m.seed; pose = "idle"; pid = (Submit $m $m.idle "idle"); done = $false } }
    if ($m.atk)  { $jobs += @{ id = $m.id; seed = $m.seed; pose = "atk";  pid = (Submit $m $m.atk  "atk");  done = $false } }
}

$deadline = (Get-Date).AddMinutes(20)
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
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "$($j.id)_$($j.pose)_b2_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.id) $($j.pose)"
                }
            }
        } catch { }
    }
}
Write-Host "B2 GEN DONE: $((Get-ChildItem $Stage).Count) raw files"