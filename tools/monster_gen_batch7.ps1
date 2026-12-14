# M1 rework batch7: EM03 idle/attack (violet+cyan, poses) + EM05 attack (self-destruct charge)
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v1\raw8"
$Model = "waiIllustriousSDXL_v170.safetensors"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$NegBase = "multiple creatures, human, text, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, pure black body"

$M = @(
  @{ id="em03"; seed=20261371;
     neg="$NegBase , red, crimson, scarlet, blood color";
     name="giant soul bat, dark violet body, deep purple wing membranes with darker purple wing bones, exposed pale ribs, cyan soul glow in chest cavity";
     idle="hovering resting pose, both wings fully spread and drooping downward, relaxed calm posture, wings held low";
     atk="pre-dive attack pose, both wings raised high above body and swept forward, body leaning forward and pressing down, about to dive, tense aggressive silhouette" },
  @{ id="em05"; seed=20261373;
     neg="$NegBase , neon green, bright lime, white highlights";
     name="bloated plague beetle, olive green carapace, translucent lime pustules on back, small stubby legs, dripping fluid";
     idle=$null;
     atk="self-destruct charging pose, body swollen and bloated round like a balloon, back carapace splitting open, pustules glowing bright, silhouette much rounder and larger than normal" }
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
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$($m.id)_$poseName" + "_b7"; images = @("7", 0) } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $($m.id) $poseName seed=$($m.seed)"
    return $r.prompt_id
}

$jobs = @()
foreach ($m in $M) {
        if ($m.atk)  { $jobs += @{ id = $m.id; pose = "atk";  pid = (Submit $m $m.atk  "atk");  done = $false } }
}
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
                    Copy-Item (Join-Path $OutRoot $img[0].filename) (Join-Path $Stage "$($j.id)_$($j.pose)_b8_raw.png") -Force
                    $j.done = $true
                    Write-Host "[done] $($j.id) $($j.pose)"
                }
            }
        } catch { }
    }
}
Write-Host "B8 GEN DONE"