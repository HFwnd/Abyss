﻿# M1 EM02 attack final: c1 = img2img recolor of batch1 pose (denoise 0.35), c2 = fresh text roll
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw5"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null
Add-Type -AssemblyName System.Drawing

$base = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw\em02_atk_raw.png"
$tmp = Join-Path $env:TEMP "em02_atk_base.png"
Copy-Item $base $tmp -Force
& curl.exe -s -m 30 -F "image=@$tmp;type=image/png" -F "overwrite=true" "$Comfy/upload/image" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "upload failed" }

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$Neg = "multiple creatures, human, text, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright green cloak, glowing staff, wand, orb, pale robe, purple robe"

function Submit($pos, $poseName, $seed, $img2img) {
    $wf = [ordered]@{
        "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
        "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $pos; clip = @("1", 1) } }
        "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $Neg; clip = @("1", 1) } }
        "6" = @{ class_type = "KSampler"; inputs = @{
            seed = $seed; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
            denoise = $(if ($img2img) { 0.35 } else { 1.0 });
            model = @("1", 0); positive = @("2", 0); negative = @("3", 0);
            latent_image = $(if ($img2img) { @("5", 0) } else { @("4", 0) }) } }
        "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$poseName"; images = @("7", 0) } }
    }
    if ($img2img) {
        $wf["4"] = @{ class_type = "LoadImage"; inputs = @{ image = "em02_atk_base.png" } }
        $wf["5"] = @{ class_type = "VAEEncode"; inputs = @{ pixels = @("4", 0); vae = @("1", 2) } }
    } else {
        $wf["4"] = @{ class_type = "EmptyLatentImage"; inputs = @{ width = 1024; height = 1024; batch_size = 1 } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $poseName seed=$seed img2img=$img2img"
    return $r.prompt_id
}

$jobs = @()
$jobs += @{ name = "c1"; pid = (Submit "$Prefix , undead skeletal archer, dark olive hooded tattered cloak, bone bow fully drawn to cheek aiming forward, bone arrow nocked, bone arrow quiver on back, faint green soul flame in eye sockets" "em02_atk_c1_b5" 20261352 $true); done = $false }
$jobs += @{ name = "c2"; pid = (Submit "$Prefix , undead skeletal archer drawing a large bone bow, bowstring pulled to cheek, bone arrow aimed forward, tattered dark olive hood and cloak, bone quiver on back, faint green soul flame in eye sockets" "em02_atk_c2_b5" 20261353 $false); done = $false }

$deadline = (Get-Date).AddMinutes(15)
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
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "em02_atk_$($j.name)_b5_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.name)"
                }
            }
        } catch { }
    }
}
Write-Host "B5 GEN DONE"