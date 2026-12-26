$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$folder=(Resolve-Path (Join-Path $PSScriptRoot 'review/character_01_pambahay_polished')).Path
$ref=[Drawing.Image]::FromFile((Resolve-Path (Join-Path $PSScriptRoot '../../assets/references/character_01_pambahay.png')).Path)
$board=[Drawing.Bitmap]::new(1920,1920)
$g=[Drawing.Graphics]::FromImage($board)
$g.Clear([Drawing.Color]::FromArgb(24,25,32))
$g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$title=[Drawing.Font]::new('Segoe UI',24,[Drawing.FontStyle]::Bold)
$small=[Drawing.Font]::new('Segoe UI',14,[Drawing.FontStyle]::Bold)
$gold=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(255,183,113))
$line=[Drawing.Pen]::new([Drawing.Color]::FromArgb(73,74,84),2)
$center=[Drawing.StringFormat]::new()
$center.Alignment=[Drawing.StringAlignment]::Center
$g.DrawString('M-DASH    /    PAMBAHAY',$title,[Drawing.Brushes]::White,48,19)
$g.DrawString('CHARACTER 01     /     MODEL REVIEW     /     7.4.3',$small,$gold,1380,30)
$g.DrawLine($line,45,80,1875,80)
$g.DrawLine($line,960,104,960,1886)
$g.DrawLine($line,45,985,1875,985)
foreach ($i in 0..3){
    $x=($i%2)*960
    $y=96+[Math]::Floor($i/2)*906
    $label=@('FRONT','THREE-QUARTER','SIDE','BACK')[$i]
    $name=@('front','three_quarter','side','back')[$i]
    $g.DrawString("$label   /   CONCEPT",$small,$gold,[Drawing.PointF]::new(($x+241),$y),$center)
    $g.DrawString("$label   /   MODEL",$small,[Drawing.Brushes]::White,[Drawing.PointF]::new(($x+699),$y),$center)
    $left=@(328,575,782,910)[$i]
    $width=@(246,207,113,181)[$i]
    $w=[int]($width*1.35)
    $dest=[Drawing.Rectangle]::new(($x+241-$w/2),($y+40),$w,842)
    $g.DrawImage($ref,$dest,[Drawing.Rectangle]::new($left,22,$width,624),[Drawing.GraphicsUnit]::Pixel)
    $pic=[Drawing.Image]::FromFile((Join-Path $folder "$name.png"))
    $dest=[Drawing.Rectangle]::new(($x+480),($y+40),438,842)
    $g.DrawImage($pic,$dest,[Drawing.Rectangle]::new(486,49,948,1822),[Drawing.GraphicsUnit]::Pixel)
    $pic.Dispose()
}
$board.Save((Join-Path $folder 'comparison.png'),[Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$ref.Dispose()
$board.Dispose()
