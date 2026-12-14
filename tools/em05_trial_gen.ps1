# EM05 pipeline trial: 4 illustration candidates 1024x1024 (NOT pixel style)
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\pipeline_test_em05\raw"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$Pos = "single bloated plague beetle creature, side view facing right, dark fantasy game creature, olive green chitin shell, translucent lime pustules on back, short legs, dripping sac, flat cel shading, crisp clean silhouette, limited palette, full body, centered, plain light background"
$Neg = "pixel art, 16-bit, dithering, gradient, soft glow, specular highlight, glossy, plastic, blur, anti-aliasing, 3D render, photorealistic, text, watermark, frame, background scenery, ground, shadow, multiple creatures, cropped"

$wf = [ordered]@{
    "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
    "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $Pos; clip = @("1", 1) } }
    "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $Neg; clip = @("1", 1) } }
    "4" = @{ class_type = "EmptyLatentImage"; inputs = @{ width = 1024; height = 1024; batch_size = 1 } }
    "6" = @{ class_type = "KSampler"; inputs = @{
        seed = 0; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
        denoise = 1.0; model = @("1", 0); positive = @("2", 0); negative = @("3", 0); latent_image = @("4", 0) } }
    "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
    "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/em05_trial"; images = @("7", 0) } }
}

$jobs = @()
foreach ($seed in 20261401, 20261402, 20261403, 20261404) {
    $wf["6"].inputs.seed = $seed
    $wf["8"].inputs.filename_prefix = "abyss_m1_monsters/em05_trial_$seed"
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] em05_trial seed=$seed"
    $jobs += @{ seed = $seed; pid = $r.prompt_id; done = $false }
}

$deadline = (Get-Date).AddMinutes(10)
while ($jobs | Where-Object { -not $_.done }) {
    if ((Get-Date) -gt $deadline) { throw "TIMEOUT" }
    Start-Sleep -Seconds 8
    foreach ($j in $jobs) {
        if ($j.done) { continue }
        try {
            $h = Invoke-RestMethod -Uri "$Comfy/history/$($j.pid)" -Method Get
            $e = $h.$($j.pid)
            if ($e -and $e.outputs -and $e.status.status_str -eq "success") {
                $img = @($e.outputs.PSObject.Properties | ForEach-Object { $_.Value.images } | Where-Object { $_.type -eq "output" } | Select-Object -First 1)
                if ($img.Count -ge 1) {
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "em05_trial_$($j.seed).png") -Force
                    $j.done = $true
                    Write-Host "[done] seed=$($j.seed)"
                }
            }
        } catch { }
    }
}
Write-Host "TRIAL GEN DONE"