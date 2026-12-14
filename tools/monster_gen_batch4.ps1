﻿# M1 monster re-roll batch4: EM01/EM02/EM03/EM04/EM06 x (idle+attack), best wording, new seeds
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw4"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$NegBase = "multiple creatures, human, text, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight"

$M = @(
  @{ id="em01"; seed=20261341;
     neg="$NegBase , red fur, red patches, red stains, orange fur";
     name="gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal black fur, no markings on body, glowing red eyes only";
     idle="calm crouched low stalking pose on four legs, head low, horizontal body";
     atk="horizontal lunge attack pose, entire body stretched low and forward just above ground, jaws wide open biting, front claws extended" },
  @{ id="em02"; seed=20261342;
     neg="$NegBase , bright green cloak, glowing staff, wand, orb, pale robe";
     name="undead skeletal archer, dark olive hooded tattered cloak, bone bow, bone arrow quiver on back, faint green soul flame in eye sockets";
     idle="standing pose holding bone bow in one hand lowered at side, arrow quiver visible on back";
     atk="bow fully drawn aiming forward, bone arrow nocked, cloak blown back" },
  @{ id="em03"; seed=20261343;
     neg="$NegBase , wings spread wide, hovering";
     name="giant soul bat, ragged membranous wings, exposed ribs, dark violet body, cyan soul glow in chest";
     idle="hovering pose, wings spread wide mid-flap";
     atk="steep diving attack pose, wings folded back like a dart, body angled forty-five degrees downward, diving toward the ground, jaws open" },
  @{ id="em04"; seed=20261344;
     neg="$NegBase , grey armor, silver armor, white armor, pale armor, light colors, knight, steel";
     name="heavily armored shell guardian, weathered brown rust iron armor, copper brown and dark olive metal plates, massive rectangular tower shield made of rusted brown iron covering the front of body, short heavy legs, ember glowing cracks in armor seams";
     idle="standing guard pose behind the tower shield, shield covering most of body front";
     atk="shield bash attack pose, tower shield thrust forward at an angle, legs braced low behind it" },
  @{ id="em06"; seed=20261346;
     neg="$NegBase , pale robe, white robe, silver robe, purple flame, magenta glow, shoulder fire, fire aura, burning body, orange light";
     name="floating hooded soul priest, dark violet indigo robe, hood with shadowed empty face, broken chains drifting around, slender wooden staff with one small pale cyan lantern glowing softly at the top, no legs, robe tapers to mist";
     idle="floating still pose, staff held vertically at one side, single faint cyan lantern light";
     atk="casting pose, staff raised high overhead, glowing cyan soul orb forming between open hand and lantern" }
)

function Submit($m, $pose, $poseName) {
    $pos = "$Prefix , $($m.name), $pose"
    $wf = [ordered]@{
        "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
        "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $pos; clip = @("1", 1) } }
        "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $m.neg; clip = @("1", 1) } }
        "4" = @{ class_type = "EmptyLatentImage"; inputs = @{ width = 1024; height = 1024; batch_size = 1 } }
        "6" = @{ class_type = "KSampler"; inputs = @{
            seed = $m.seed; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
            denoise = 1.0; model = @("1", 0); positive = @("2", 0); negative = @("3", 0); latent_image = @("4", 0) } }
        "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$($m.id)_$poseName" + "_b4"; images = @("7", 0) } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $($m.id) $poseName seed=$($m.seed)"
    return $r.prompt_id
}

$jobs = @()
foreach ($m in $M) {
    $jobs += @{ id = $m.id; pose = "idle"; pid = (Submit $m $m.idle "idle"); done = $false }
    $jobs += @{ id = $m.id; pose = "atk";  pid = (Submit $m $m.atk  "atk");  done = $false }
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
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "$($j.id)_$($j.pose)_b4_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.id) $($j.pose)"
                }
            }
        } catch { }
    }
}
Write-Host "B4 GEN DONE: $((Get-ChildItem $Stage).Count) raw files"