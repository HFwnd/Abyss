# M1 b9: EM05 attack via img2img from batch1 idle raw (inflate pose)
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw9"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$tmp = Join-Path $env:TEMP "em05_idle_base.png"
Copy-Item "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw\em05_idle_raw.png" $tmp -Force
& curl.exe -s -m 30 -F "image=@$tmp;type=image/png" -F "overwrite=true" "$Comfy/upload/image" | Out-Null
if ($LASTEXITCODE -ne 0) { throw "upload failed" }

$pos = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset , bloated plague beetle with body swollen round like a balloon about to burst, back carapace cracked and splitting open, lime green pustules glowing bright, short stubby legs braced wide, dripping fluid, no text"
$neg = "multiple creatures, two creatures, sprite sheet, split view, text, letters, labels, lines, divider, human, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, white highlights, pure black body"

$wf = [ordered]@{
    "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
    "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $pos; clip = @("1", 1) } }
    "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $neg; clip = @("1", 1) } }
    "4" = @{ class_type = "LoadImage"; inputs = @{ image = "em05_idle_base.png" } }
    "5" = @{ class_type = "VAEEncode"; inputs = @{ pixels = @("4", 0); vae = @("1", 2) } }
    "6" = @{ class_type = "KSampler"; inputs = @{
        seed = 20261374; steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
        denoise = 0.5; model = @("1", 0); positive = @("2", 0); negative = @("3", 0); latent_image = @("5", 0) } }
    "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
    "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/em05_atk_b9"; images = @("7", 0) } }
}
$body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
$r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
$pid9 = $r.prompt_id
Write-Host "[queue] em05 atk img2img seed=20261374 id=$pid9"

$deadline = (Get-Date).AddMinutes(10)
while ($true) {
    if ((Get-Date) -gt $deadline) { throw "TIMEOUT" }
    Start-Sleep -Seconds 10
    try {
        $h = Invoke-RestMethod -Uri "$Comfy/history/$pid9" -Method Get
        $e = $h.$pid9
        if ($e -and $e.outputs -and $e.status.status_str -eq "success") {
            $img = @($e.outputs.PSObject.Properties | ForEach-Object { $_.Value.images } | Where-Object { $_.type -eq "output" } | Select-Object -First 1)
            if ($img.Count -ge 1) {
                Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "em05_atk_b9_raw.png") -Force
                Write-Host "[done] em05 atk b9"
                break
            }
        }
    } catch { }
}
Write-Host "B9 GEN DONE"