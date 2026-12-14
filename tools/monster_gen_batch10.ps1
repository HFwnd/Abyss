# M1 b10: EM03 attack exaggerated pose re-roll + EM05 attack img2img denoise 0.65
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw10"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$tmp = Join-Path $env:TEMP "em05_idle_base.png"
Copy-Item "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw\em05_idle_raw.png" $tmp -Force
& curl.exe -s -m 30 -F "image=@$tmp;type=image/png" -F "overwrite=true" "$Comfy/upload/image" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "upload failed" }

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$NegBase = "multiple creatures, two creatures, sprite sheet, split view, text, letters, labels, lines, divider, human, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, pure black body"

function Submit($pos, $neg, $poseName, $seed, $img2img, $denoise) {
    $wf = [ordered]@{
        "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
        "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $pos; clip = @("1", 1) } }
        "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $neg; clip = @("1", 1) } }
        "6" = @{ class_type = "KSampler"; inputs = @{
            seed = $seed; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
            denoise = $denoise; model = @("1", 0); positive = @("2", 0); negative = @("3", 0);
            latent_image = $(if ($img2img) { @("5", 0) } else { @("4", 0) }) } }
        "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$poseName"; images = @("7", 0) } }
    }
    if ($img2img) {
        $wf["4"] = @{ class_type = "LoadImage"; inputs = @{ image = "em05_idle_base.png" } }
        $wf["5"] = @{ class_type = "VAEEncode"; inputs = @{ pixels = @("4", 0); vae = @("1", 2) } }
    } else {
        $wf["4"] = @{ class_type = "EmptyLatentImage"; inputs = @{ width = 1024; height = 1024; batch_size = 1 } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $poseName seed=$seed"
    return $r.prompt_id
}

$jobs = @()
$jobs += @{ name = "em03_atk_b10"; pid = (Submit "$Prefix , giant soul bat with BOTH wings raised vertically above its back like a raised cape, wing tips pointing straight up, body tilted thirty degrees forward, jaws wide open screaming downward, dramatic pre-dive attack pose, very different from resting" "$NegBase , red, crimson, scarlet, wings spread horizontally, hovering calmly" "em03_atk_b10" 20261375 $false 1.0); done = $false }
$jobs += @{ name = "em05_atk_b10"; pid = (Submit "$Prefix , bloated plague beetle swollen into a huge round sphere, body twice its normal size, back carapace bursting open with glowing lime pustules bulging out, legs splayed wide, about to explode" "$NegBase , neon green, white highlights, thin elongated body" "em05_atk_b10" 20261376 $true 0.65); done = $false }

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
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "$($j.name)_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.name)"
                }
            }
        } catch { }
    }
}
Write-Host "B10 GEN DONE"