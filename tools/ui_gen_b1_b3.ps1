﻿﻿﻿# M1 UI v1 - B1 panel/card frames + B3 boss bar frame (crisp pixel, bevel 8px)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$Out = "D:\Abyss\assets\ui\_review\m1_ui_v1"
New-Item -ItemType Directory -Force -Path $Out | Out-Null

$Border = [Drawing.Color]::FromArgb(255, 115, 115, 115)   # #737373
$Inner  = [Drawing.Color]::FromArgb(255, 8, 10, 10)       # #080A0A

function New-FrameCanvas([int]$w, [int]$h) {
    $bmp = New-Object Drawing.Bitmap $w, $h
    return $bmp
}
function Draw-BevelFrame($bmp, [int[]]$outer, [int[]]$inner, $borderCol, $innerCol) {
    $g = [Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::None
    $op = @(); for ($i = 0; $i -lt $outer.Count; $i += 2) { $op += (New-Object Drawing.Point $outer[$i], $outer[$i+1]) }
    $ip = @(); for ($i = 0; $i -lt $inner.Count; $i += 2) { $ip += (New-Object Drawing.Point $inner[$i], $inner[$i+1]) }
    $gb = New-Object Drawing.SolidBrush $borderCol
    $gi = New-Object Drawing.SolidBrush $innerCol
    $g.FillPolygon($gb, $op)
    if ($innerCol -ne $null) { $g.FillPolygon($gi, $ip) }
    $g.Dispose(); $gb.Dispose(); $gi.Dispose()
}

# B1 panel_frame: 48x48, bevel 8, border 2
$bmp = New-FrameCanvas 48 48
Draw-BevelFrame $bmp @(8,0, 40,0, 48,8, 48,40, 40,48, 8,48, 0,40, 0,8) @(8,2, 40,2, 46,8, 46,40, 40,46, 8,46, 2,40, 2,8) $Border $Inner
$bmp.Save("$Out\panel_frame.png", [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()

# B1 card_frame: 48x48, bevel 8, border 1
$bmp = New-FrameCanvas 48 48
Draw-BevelFrame $bmp @(8,0, 40,0, 48,8, 48,40, 40,48, 8,48, 0,40, 0,8) @(8,1, 40,1, 47,8, 47,40, 40,47, 8,47, 1,40, 1,8) $Border $Inner
$bmp.Save("$Out\card_frame.png", [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()

# B3 boss_bar_frame: 920x48 canvas, safe margin 10, frame 900x28, bevel 8, border 2, dark base
$bmp = New-FrameCanvas 920 48
Draw-BevelFrame $bmp @(18,10, 902,10, 910,18, 910,30, 902,38, 18,38, 10,30, 10,18) @(18,12, 902,12, 908,18, 908,30, 902,36, 18,36, 12,30, 12,18) $Border $Inner
$bmp.Save("$Out\boss_bar_frame.png", [Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()

# contact sheet: 1:1 rows + 4x nearest-neighbor zooms for pixel review
$sheet = New-Object Drawing.Bitmap 1000, 560
$g = [Drawing.Graphics]::FromImage($sheet)
$g.SmoothingMode = [Drawing.Drawing2D.SmoothingMode]::None
$bg = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 40, 44, 44))
$g.FillRectangle($bg, 0, 0, 1000, 560)
$g.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half

function Blit($png, [int]$x, [int]$y, [int]$scale) {
    $img = [Drawing.Image]::FromFile($png)
    $g.DrawImage($img, (New-Object Drawing.Rectangle $x, $y, ($img.Width*$scale), ($img.Height*$scale)), 0, 0, $img.Width, $img.Height, [Drawing.GraphicsUnit]::Pixel)
    $img.Dispose()
}
Blit "$Out\panel_frame.png" 40 30 1
Blit "$Out\panel_frame.png" 40 110 4
Blit "$Out\card_frame.png" 40 380 1
Blit "$Out\card_frame.png" 260 110 4
Blit "$Out\boss_bar_frame.png" 40 440 1
$font = New-Object Drawing.Font "Consolas", 10
$tb = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 200, 200, 190))
$g.DrawString("panel_frame 48x48 bevel8 border2   card_frame 48x48 border1   boss_bar_frame 920x48 (frame 900x28 @10,10)", $font, $tb, 260, 470)
$g.DrawString("top row 1:1 / bottom 4x nearest-neighbor / bg #282C2C", $font, $tb, 260, 490)
$g.Dispose()
$sheet.Save("$Out\contact_sheet_b1_b3.png", [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
"saved 4 files -> $Out"