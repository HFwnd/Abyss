# M1 batch2A: move(4 poses/monster) + telegraph(3/monster) img2img from approved idle raws
$ErrorActionPreference = "Stop"
$Comfy = "http://127.0.0.1:8188"
$OutRoot = "C:\Users\Lenovo\AppData\Local\Comfy-Desktop\ComfyUI-Shared\output\abyss_m1_monsters"
$Stage = "D:\Abyss\assets\enemies\_review\m1_monsters_v2\raw2a"
$Model = "waiIllustriousSDXL_v170.safetensors"
$Rev = "D:\Abyss\assets\enemies\_review"
New-Item -ItemType Directory -Force -Path $Stage | Out-Null

$bases = @{
  "em01" = "$Rev\m1_monsters_v1\raw4\em01_idle_b4_raw.png"
  "em02" = "$Rev\m1_monsters_v1\raw6\em02_idle_b6_raw.png"
  "em03" = "$Rev\m1_monsters_v1\raw6\em03_idle_b6_raw.png"
  "em04" = "$Rev\m1_monsters_v1\raw4\em04_idle_b4_raw.png"
  "em05" = "$Rev\m1_monsters_v1\raw\em05_idle_raw.png"
  "em06" = "$Rev\m1_monsters_v1\raw4\em06_idle_b4_raw.png"
}
foreach ($k in $bases.Keys) {
  $tmp = Join-Path $env:TEMP "${k}_idle_base.png"
  Copy-Item $bases[$k] $tmp -Force
  & curl.exe -s -m 30 -F "image=@$tmp;type=image/png" -F "overwrite=true" "$Comfy/upload/image" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "upload failed $k" }
}

$Prefix = "single creature, full body, side view facing right, dark fantasy pixel art sprite, 16-bit, crisp pixels, limited palette, strong silhouette, isolated on plain flat light grey background, centered, no text, no watermark, game asset"
$NegBase = "multiple creatures, two creatures, sprite sheet, split view, text, letters, labels, lines, divider, human, UI, frame, background scenery, ground, floor, shadow, blur, 3D, photorealistic, gradient, soft glow, anti-aliasing, cropped, extra limbs, watermark, bright saturated colors, plastic highlight, pure black body, white highlights, no ground shadow, no ground crack, no ground line"

$M = @(
  @{ id="em01"; dn=0.55;
     desc="gaunt demonic hound, emaciated ribcage, bone spikes on spine, charcoal black fur, glowing red eyes only";
     moves=@("four-legged run cycle mid-stride, left foreleg and right hindleg reaching forward, body slightly bobbing",
             "four-legged run cycle mid-stride, right foreleg and left hindleg reaching forward, body slightly bobbing",
             "four-legged gallop mid-bound, all four legs gathered under the body, back slightly arched",
             "four-legged gallop full extension, front legs stretched far forward, hind legs stretched far back");
     tels=@("subtle crouch, head lowering a little, red eyes slightly brighter",
            "front body pressed low to the ground, hind legs coiled ready to pounce, red eyes glowing bright",
            "extremely low crouch, hind legs fully coiled beneath, red eyes at maximum brightness, clearly about to lunge") },
  @{ id="em02"; dn=0.55;
     desc="undead skeletal archer, dark olive hooded tattered cloak, bone bow, bone arrow quiver on back, faint green soul flame in eye sockets";
     moves=@("sidestep shuffling walk, left leg stepping forward, hood and quiver swaying slightly",
             "sidestep shuffling walk, right leg stepping forward, hood and quiver swaying the other way",
             "mid-step weight shift, knees bent, cloak swinging forward",
             "mid-step weight shift, knees straightened, cloak swinging back");
     tels=@("drawing bone bow halfway, body leaning slightly back, arrowhead faint green glow",
            "bone bow almost fully drawn, body leaning back, arrowhead glowing green",
            "bone bow fully drawn to cheek, body leaning far back, arrowhead glowing bright green, tensed ready to release") },
  @{ id="em03"; dn=0.55;
     desc="giant soul bat, ragged membranous wings, exposed ribs, dark violet body, cyan soul glow in chest";
     moves=@("hovering flight, both wings raised high above back mid-upstroke",
             "hovering flight, both wings angled downward mid-downstroke",
             "hovering flight, both wings lowered below body at end of downstroke, body slightly higher",
             "hovering flight, wings horizontal mid transition, body level");
     tels=@("wings beginning to raise and pull in, body leaning back slightly, chest cyan glow a little stronger",
            "wings raised and pulled in tight, body leaning back clearly, chest cyan glow strong",
            "wings pulled in tight above back, body leaning far back coiled, chest cyan glow at maximum, clearly about to dive") },
  @{ id="em04"; dn=0.55;
     desc="heavily armored shell guardian, weathered brown rust iron armor, copper brown and dark olive metal plates, massive rectangular tower shield made of rusted brown iron covering the front of body, short heavy legs, ember glowing cracks in armor seams";
     moves=@("heavy march, left leg planting forward, tower shield swaying slightly, body upright",
             "heavy march, right leg planting forward, tower shield swaying slightly the other way",
             "heavy march, weight sinking low on planted legs, body one step lower",
             "heavy march mid-step, weight shifting between legs, shield steady");
     tels=@("tower shield raised slightly forward, body sinking a little, ember cracks glowing a bit brighter",
            "tower shield raised firmly forward braced, body sunk lower, ember cracks glowing bright",
            "tower shield fully braced forward, body sunk very low behind it, ember cracks at maximum brightness, about to bash") },
  @{ id="em05"; dn=0.55;
     desc="bloated plague beetle, olive green carapace, translucent lime pustules on back, small stubby legs, dripping fluid";
     moves=@("fast scuttling crawl, left legs gathered under body, carapace rocking left",
             "fast scuttling crawl, right legs gathered under body, carapace rocking right",
             "scuttling crawl stretched pose, front legs reaching forward, body low",
             "scuttling crawl compressed pose, legs tucked, body bounced up slightly");
     tels=@("body swelling slightly larger than idle, back carapace showing small glowing cracks",
            "body clearly swollen and rounder, back carapace cracks glowing bright lime",
            "body heavily swollen near bursting, carapace fissures wide and glowing, clearly about to explode") },
  @{ id="em06"; dn=0.55;
     desc="floating hooded soul priest, dark violet indigo robe, hood with shadowed empty face, broken chains drifting around, slender wooden staff with one small pale cyan lantern glowing softly at the top, no legs, robe tapers to mist";
     moves=@("floating glide forward, robe hem and broken chains trailing back, swaying left",
             "floating glide forward, robe hem and broken chains trailing back, swaying right",
             "floating glide, robe hem lifted higher as if pushed by wind, body slightly higher",
             "floating glide, robe hem settling lower, body slightly lower");
     tels=@("staff raised to shoulder height, lantern flame growing a little, robe hem beginning to lift",
            "staff raised high overhead, lantern flame large and bright, robe hem lifted upward",
            "staff thrust to maximum height, lantern flame at largest, robe hem fully lifted, clearly casting") }
)

function Submit($mid, $desc, $pos, $poseName, $dn) {
    $wf = [ordered]@{
        "1" = @{ class_type = "CheckpointLoaderSimple"; inputs = @{ ckpt_name = $Model } }
        "2" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = "$Prefix , $desc , $pos"; clip = @("1", 1) } }
        "3" = @{ class_type = "CLIPTextEncode"; inputs = @{ text = $NegBase; clip = @("1", 1) } }
        "4" = @{ class_type = "LoadImage"; inputs = @{ image = "${mid}_idle_base.png" } }
        "5" = @{ class_type = "VAEEncode"; inputs = @{ pixels = @("4", 0); vae = @("1", 2) } }
        "6" = @{ class_type = "KSampler"; inputs = @{
            seed = (Get-Random -Maximum 99999999); steps = 30; cfg = 6.5; sampler_name = "dpmpp_2m"; scheduler = "karras";
            denoise = $dn; model = @("1", 0); positive = @("2", 0); negative = @("3", 0); latent_image = @("5", 0) } }
        "7" = @{ class_type = "VAEDecode"; inputs = @{ samples = @("6", 0); vae = @("1", 2) } }
        "8" = @{ class_type = "SaveImage"; inputs = @{ filename_prefix = "abyss_m1_monsters/$poseName"; images = @("7", 0) } }
    }
    $body = @{ prompt = $wf } | ConvertTo-Json -Depth 10
    $r = Invoke-RestMethod -Uri "$Comfy/prompt" -Method Post -Body $body -ContentType "application/json"
    Write-Host "[queue] $poseName dn=$dn"
    return $r.prompt_id
}

$jobs = @()
foreach ($m in $M) {
    $i = 1
    foreach ($p in $m.moves) {
        $name = "$($m.id)_move$('{0:d2}' -f $i)_2a"
        $jobs += @{ name = $name; pid = (Submit $m.id $m.desc $p $name $m.dn); done = $false }
        $i++
    }
    $i = 1
    foreach ($p in $m.tels) {
        $dn = [math]::Min(0.65, $m.dn + 0.05 * ($i - 1))
        $name = "$($m.id)_tel$('{0:d2}' -f $i)_2a"
        $jobs += @{ name = $name; pid = (Submit $m.id $m.desc $p $name $dn); done = $false }
        $i++
    }
}

$deadline = (Get-Date).AddMinutes(45)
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
Write-Host "2A GEN DONE: $((Get-ChildItem $Stage).Count) raws"