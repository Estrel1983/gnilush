param([switch]$SmokeTest)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, UIAutomationClient, UIAutomationTypes

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class DesktopInput
{
    [StructLayout(LayoutKind.Sequential)]
    private struct LastInputInfo
    {
        public uint Size;
        public uint Tick;
    }

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool GetLastInputInfo(ref LastInputInfo info);

    [StructLayout(LayoutKind.Sequential)]
    public struct ClickPoint
    {
        public int X;
        public int Y;
    }

    private delegate IntPtr MouseCallback(int code, IntPtr message, IntPtr data);
    private static readonly MouseCallback Callback = ReadMouse;
    private static IntPtr mouseHook;
    private static ClickPoint? pendingClick;
    private static readonly MouseCallback KeyCallback = CountKeyPress;
    private static IntPtr keyHook;
    private static int pendingPresses;

    [DllImport("user32.dll")]
    private static extern int GetWindowLong(IntPtr window, int index);

    [DllImport("user32.dll")]
    private static extern int SetWindowLong(IntPtr window, int index, int style);

    public static void MakeClickThrough(IntPtr window)
    {
        const int extendedStyle = -20;
        const int transparent = 0x20;
        SetWindowLong(window, extendedStyle, GetWindowLong(window, extendedStyle) | transparent);
    }

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr SetWindowsHookEx(int id, MouseCallback callback, IntPtr module, uint thread);

    [DllImport("user32.dll")]
    private static extern bool UnhookWindowsHookEx(IntPtr hook);

    [DllImport("user32.dll")]
    private static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr message, IntPtr data);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr GetModuleHandle(string name);

    public static void StartMouseClicks()
    {
        mouseHook = SetWindowsHookEx(14, Callback, GetModuleHandle(null), 0);
        if (mouseHook == IntPtr.Zero)
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    }

    public static void StopMouseClicks()
    {
        if (mouseHook != IntPtr.Zero)
            UnhookWindowsHookEx(mouseHook);
        mouseHook = IntPtr.Zero;
        pendingClick = null;
    }

    private static IntPtr ReadMouse(int code, IntPtr message, IntPtr data)
    {
        if (code >= 0 && message.ToInt32() == 0x0201)
            pendingClick = (ClickPoint)Marshal.PtrToStructure(data, typeof(ClickPoint));
        return CallNextHookEx(mouseHook, code, message, data);
    }

    public static ClickPoint? TakeClick()
    {
        ClickPoint? click = pendingClick;
        pendingClick = null;
        return click;
    }

    public static void StartTypingPulse()
    {
        keyHook = SetWindowsHookEx(13, KeyCallback, GetModuleHandle(null), 0);
        if (keyHook == IntPtr.Zero)
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
    }

    public static void StopTypingPulse()
    {
        if (keyHook != IntPtr.Zero)
            UnhookWindowsHookEx(keyHook);
        keyHook = IntPtr.Zero;
        pendingPresses = 0;
    }

    private static IntPtr CountKeyPress(int code, IntPtr message, IntPtr data)
    {
        // Only the event kind is used. Do not read the key data.
        if (code >= 0 && (message.ToInt32() == 0x0100 || message.ToInt32() == 0x0104))
            pendingPresses++;
        return CallNextHookEx(keyHook, code, message, data);
    }

    public static int TakeTypingPulses()
    {
        int count = pendingPresses;
        pendingPresses = 0;
        return count;
    }

    public static uint IdleMilliseconds()
    {
        var info = new LastInputInfo { Size = (uint)Marshal.SizeOf(typeof(LastInputInfo)) };
        if (!GetLastInputInfo(ref info)) return 0;
        int elapsed = unchecked(Environment.TickCount - (int)info.Tick);
        return (uint)Math.Max(0, elapsed);
    }
}
"@

$walkIdleMilliseconds = 120000
function Get-UserIdleMilliseconds {
    [DesktopInput]::IdleMilliseconds()
}

$atlas = [Windows.Media.Imaging.BitmapImage]::new([uri](Join-Path $PSScriptRoot 'sprites.png'))
if ($atlas.PixelWidth -ne 1536 -or $atlas.PixelHeight -ne 2288) {
    throw 'Expected an 8-by-11 atlas of 192-by-208 sprites.'
}
$rows = @(6, 8, 8, 4, 5, 8, 6, 6, 6, 8, 8)
$frames = @{}
for ($row = 0; $row -lt $rows.Count; $row++) {
    for ($column = 0; $column -lt $rows[$row]; $column++) {
        $rect = [Windows.Int32Rect]::new(192 * $column, 208 * $row, 192, 208)
        $frame = [Windows.Media.Imaging.CroppedBitmap]::new($atlas, $rect)
        $frame.Freeze()
        $frames["$row,$column"] = $frame
    }
}

$window = [Windows.Window]::new()
$window.Title = 'Gnilusha'
$window.WindowStyle = 'None'
$window.ResizeMode = 'NoResize'
$window.AllowsTransparency = $true
$window.Background = [Windows.Media.Brushes]::Transparent
$window.Topmost = $true
$window.ShowActivated = $false
$window.ShowInTaskbar = $false
$window.Width = 144
$window.Height = 156
$workArea = [Windows.SystemParameters]::WorkArea
$window.Left = $workArea.Right - $window.Width - 24
$window.Top = $workArea.Bottom - $window.Height - 24

$typingWindow = [Windows.Window]::new()
$typingWindow.WindowStyle = 'None'
$typingWindow.ResizeMode = 'NoResize'
$typingWindow.AllowsTransparency = $true
$typingWindow.Background = [Windows.Media.Brushes]::Transparent
$typingWindow.ShowActivated = $false
$typingWindow.ShowInTaskbar = $false
$typingWindow.Focusable = $false
$typingWindow.IsHitTestVisible = $false
$typingWindow.Topmost = $true
$typingWindow.Width = 96
$typingWindow.Height = 34
$typingWindow.Add_SourceInitialized({
    [DesktopInput]::MakeClickThrough([Windows.Interop.WindowInteropHelper]::new($typingWindow).Handle)
})
$typingText = [Windows.Controls.TextBlock]::new()
$typingText.FontFamily = [Windows.Media.FontFamily]::new('Consolas')
$typingText.FontSize = 16
$typingText.FontWeight = [Windows.FontWeights]::Bold
$typingText.Foreground = [Windows.Media.BrushConverter]::new().ConvertFromString('#E5F6AA')
$typingText.HorizontalAlignment = 'Center'
$typingText.VerticalAlignment = 'Center'
$typingPanel = [Windows.Controls.Border]::new()
$typingPanel.Margin = [Windows.Thickness]::new(1, 1, 1, 5)
$typingPanel.CornerRadius = [Windows.CornerRadius]::new(11)
$typingPanel.BorderThickness = [Windows.Thickness]::new(1)
$typingPanel.BorderBrush = [Windows.Media.BrushConverter]::new().ConvertFromString('#849451')
$typingPanel.Background = [Windows.Media.BrushConverter]::new().ConvertFromString('#F0293021')
$typingPanel.Child = $typingText
$typingOverlay = [Windows.Controls.Grid]::new()
[void]$typingOverlay.Children.Add($typingPanel)
$typingTail = [Windows.Shapes.Path]::new()
$typingTail.Data = [Windows.Media.Geometry]::Parse('M0,0 H12 L6,5 Z')
$typingTail.Fill = $typingPanel.Background
$typingTail.HorizontalAlignment = 'Center'
$typingTail.VerticalAlignment = 'Bottom'
[void]$typingOverlay.Children.Add($typingTail)
$typingWindow.Content = $typingOverlay

$art = [Windows.Controls.Image]::new()
$art.Width = 192
$art.Height = 208
$art.Source = $frames['0,0']
$art.IsHitTestVisible = $false
$pushLean = [Windows.Media.SkewTransform]::new(0, 0, 96, 191)
$pushFace = [Windows.Media.ScaleTransform]::new(1, 1, 96, 104)
$bodyTransform = [Windows.Media.TransformGroup]::new()
[void]$bodyTransform.Children.Add($pushFace)
[void]$bodyTransform.Children.Add($pushLean)
$ambientDrop = [Windows.Media.TranslateTransform]::new()
$ambientFall = [Windows.Media.ScaleTransform]::new(1, 1, 96, 184)
[void]$bodyTransform.Children.Add($ambientDrop)
[void]$bodyTransform.Children.Add($ambientFall)
$art.RenderTransform = $bodyTransform
$pushBodyClip = [Windows.Media.Geometry]::Parse('M0,0 H192 V103 H150 L143,133 149,151 H192 V208 H0 V150 H44 L49,132 41,104 H0 Z')
$stage = [Windows.Controls.Canvas]::new()
$stage.Width = 192
$stage.Height = 208
$stage.Background = [Windows.Media.Brushes]::Transparent
[void]$stage.Children.Add($art)
$view = [Windows.Controls.Viewbox]::new()
$view.Child = $stage
$window.Content = $view

function Add-Shape($parent, $geometry, $fill, $stroke, $thickness = 2) {
    $shape = [Windows.Shapes.Path]::new()
    $shape.Data = [Windows.Media.Geometry]::Parse($geometry)
    $shape.Fill = [Windows.Media.BrushConverter]::new().ConvertFromString($fill)
    $shape.Stroke = [Windows.Media.BrushConverter]::new().ConvertFromString($stroke)
    $shape.StrokeThickness = $thickness
    $shape.IsHitTestVisible = $false
    [void]$parent.Children.Add($shape)
    $shape
}

$pushArms = [Windows.Controls.Canvas]::new()
$pushArms.IsHitTestVisible = $false
$pushArms.Opacity = 0
[Windows.Controls.Panel]::SetZIndex($pushArms, 1)
[void]$stage.Children.Add($pushArms)

# The layered gauntlet stays against the edge while the elbow bends.
$elbows = [Windows.Controls.Canvas]::new()
[void]$pushArms.Children.Add($elbows)
$bend = [Windows.Media.ScaleTransform]::new(1, 1, 13, 104)
$elbows.RenderTransform = $bend
[void](Add-Shape $elbows 'M16,105 L39,109 55,99 73,88 90,88 103,98 105,111 97,126 83,133 62,139 42,138 16,132 Z' '#786440' '#30261A' 3)
[void](Add-Shape $elbows 'M45,115 L63,108 76,95 90,94 99,103 91,117 68,130 49,131 Z' '#9D864E' '#473925' 1.5)
[void](Add-Shape $elbows 'M22,108 L29,109 29,134 21,132 Z M34,110 L41,111 41,137 33,136 Z' '#AA7546' '#493321' 1)
[void](Add-Shape $elbows 'M52,120 h3 v3 h-3 Z M83,106 h3 v3 h-3 Z' '#CDA365' 'Transparent' 0)
[void](Add-Shape $pushArms 'M19,104 L13,103 10,96 6,95 3,101 3,129 7,136 18,136 25,129 25,112 Z' '#8A754A' '#30271C' 2.5)
[void](Add-Shape $pushArms 'M5,104 L14,107 M5,111 L15,114 M5,118 L15,121 M5,125 L14,128' 'Transparent' '#CEAA69' 1.5)

$armFlip = [Windows.Media.ScaleTransform]::new(1, 1, 96, 104)
$armTurn = [Windows.Media.RotateTransform]::new(0, 96, 104)
$armOffset = [Windows.Media.TranslateTransform]::new()
$armDirection = [Windows.Media.TransformGroup]::new()
[void]$armDirection.Children.Add($armFlip)
[void]$armDirection.Children.Add($armTurn)
[void]$armDirection.Children.Add($armOffset)
$pushArms.RenderTransform = $armDirection

$stage.ClipToBounds = $true
$coat = Add-Shape $stage 'M0,0 H192 V208 H0 Z' '#78AE23' 'Transparent' 0
$slimeBrush = [Windows.Media.LinearGradientBrush]::new()
$slimeBrush.StartPoint = [Windows.Point]::new(0.1,0)
$slimeBrush.EndPoint = [Windows.Point]::new(0.85,1)
[void]$slimeBrush.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Color]::FromRgb(177,224,59),0))
[void]$slimeBrush.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Color]::FromRgb(104,161,25),0.52))
[void]$slimeBrush.GradientStops.Add([Windows.Media.GradientStop]::new([Windows.Media.Color]::FromRgb(54,92,15),1))
$coat.Fill = $slimeBrush
$fullCoat = $coat.Data
$drainingCoat = [Windows.Media.Geometry]::Parse('M0,286 V0 Q8,-2 13,13 T25,20 Q31,18 33,48 Q38,78 43,30 Q46,0 57,7 Q69,19 76,6 Q82,-6 89,10 Q95,22 98,57 Q103,90 109,39 Q113,15 122,21 Q129,30 134,8 Q140,-7 150,8 Q160,20 163,49 Q167,70 173,36 Q177,12 182,15 Q188,18 192,2 V286 Z')
$drain = [Windows.Media.TranslateTransform]::new()
$coat.RenderTransform = $drain
[Windows.Controls.Panel]::SetZIndex($coat, 4)

$weapon = [Windows.Controls.Canvas]::new()
$weapon.IsHitTestVisible = $false
[void]$stage.Children.Add($weapon)
$weaponMotion = [Windows.Media.TranslateTransform]::new()
$weaponAngle = [Windows.Media.RotateTransform]::new(0, 142, 74)
$weaponTransform = [Windows.Media.TransformGroup]::new()
[void]$weaponTransform.Children.Add($weaponAngle)
[void]$weaponTransform.Children.Add($weaponMotion)
$weapon.RenderTransform = $weaponTransform

# Reservoir, hose, reinforced casing, sight glass, grip and nozzle.
[void](Add-Shape $weapon 'M149,66 C171,72 174,100 155,111 C144,117 130,113 125,104' 'Transparent' '#26251D' 8)
[void](Add-Shape $weapon 'M149,66 C171,72 174,100 155,111 C144,117 130,113 125,104' 'Transparent' '#9F8549' 3)
[void](Add-Shape $weapon 'M131,49 L150,41 Q161,39 168,49 L173,64 Q176,74 166,79 L145,89 Z' '#57543D' '#21221A')
[void](Add-Shape $weapon 'M146,48 L156,44 Q162,44 165,51 L169,64 Q170,69 164,72 L155,76 Z' '#A1CA43' '#393E24')
[void](Add-Shape $weapon 'M149,50 L158,46 M155,66 L166,61 M158,72 L168,67' 'Transparent' '#D6EB79' 1)
[void](Add-Shape $weapon 'M110,79 L118,75 137,92 128,108 117,106 123,95 Z' '#473B32' '#241E18')
[void](Add-Shape $weapon 'M124,94 L131,99 M122,98 L129,103' 'Transparent' '#AB8B69' 1.4)
[void](Add-Shape $weapon 'M79,96 L92,76 133,58 148,62 154,75 148,87 100,112 84,111 Z' '#6B5937' '#29241D' 2.5)
[void](Add-Shape $weapon 'M92,80 L133,62 145,65 148,70 102,90 Z' '#A58E51' '#51422C' 1)
[void](Add-Shape $weapon 'M94,96 L145,73 147,81 98,106 Z' '#45453A' '#332D24' 1)
[void](Add-Shape $weapon 'M108,89 L113,94 M117,85 L122,90 M126,81 L131,86' 'Transparent' '#BBB29A' 2)
[void](Add-Shape $weapon 'M74,100 L89,92 97,95 103,105 100,113 84,122 76,117 71,107 Z' '#9B8665' '#32281D' 2.5)
[void](Add-Shape $weapon 'M70,102 L77,98 84,102 89,111 87,118 80,122 74,119 69,111 Z' '#473C2D' '#201E17' 2)
[void](Add-Shape $weapon 'M67,111 A11,10 0 1 0 89,111 A11,10 0 1 0 67,111 Z' '#A58E65' '#242018' 2.4)
[void](Add-Shape $weapon 'M71,111 A7,6 0 1 0 85,111 A7,6 0 1 0 71,111 Z' '#354324' '#242018' 1.3)
[void](Add-Shape $weapon 'M75,111 A3,3 0 1 0 81,111 A3,3 0 1 0 75,111 Z' '#A4D942' 'Transparent' 0)
[void](Add-Shape $weapon 'M98,84 h2 v2 h-2 Z M138,68 h2 v2 h-2 Z M91,110 h2 v2 h-2 Z' '#E3CC8B' 'Transparent' 0)

$jet = [Windows.Controls.Canvas]::new()
$jet.IsHitTestVisible = $false
[Windows.Controls.Panel]::SetZIndex($jet, 3)
[void]$stage.Children.Add($jet)
[void](Add-Shape $jet 'M96,105 L37,28 84,51 116,12 135,64 185,51 158,96 195,128 148,140 156,188 112,162 70,195 64,149 9,151 47,115 12,77 68,85 Z' '#BD81C924' '#BAA9E440' 2)
[void](Add-Shape $jet 'M96,105 L67,55 92,78 122,48 116,84 160,84 124,107 149,142 111,126 95,162 82,129 47,142 72,109 47,87 81,94 Z' '#DEE1FF75' 'Transparent' 0)
$jetScale = [Windows.Media.ScaleTransform]::new(1, 1, 96, 105)
$jet.RenderTransform = $jetScale
$blisters = foreach ($spot in @(
    @{ X = 55; Y = 80; Size = 0.82; Delay = 0 }
    @{ X = 136; Y = 88; Size = 0.92; Delay = 430 }
    @{ X = 109; Y = 122; Size = 1.00; Delay = 860 }
    @{ X = 62; Y = 155; Size = 0.70; Delay = 660 }
    @{ X = 127; Y = 158; Size = 0.75; Delay = 210 }
)) {
    $bubble = [Windows.Controls.Canvas]::new()
    $burst = [Windows.Controls.Canvas]::new()
    foreach ($layer in @($bubble, $burst)) {
        $layer.IsHitTestVisible = $false
        $layer.Opacity = 0
        [Windows.Controls.Canvas]::SetLeft($layer, $spot.X)
        [Windows.Controls.Canvas]::SetTop($layer, $spot.Y)
        [Windows.Controls.Panel]::SetZIndex($layer, 2)
        [void]$stage.Children.Add($layer)
    }
    [void](Add-Shape $bubble 'M-11,2 C-12,-7 -6,-12 1,-12 C8,-12 13,-6 12,2 C11,9 5,12 -3,11 C-9,10 -11,7 -11,2 Z' '#927A2C' '#504522' 2)
    [void](Add-Shape $bubble 'M-8,0 C-8,-7 -3,-10 2,-9 C8,-8 10,-4 9,1 C8,7 1,9 -4,7 C-7,6 -8,3 -8,0 Z' '#CEDC55' '#828829' 1.2)
    [void](Add-Shape $bubble 'M-5,-4 Q-2,-9 3,-6 Q1,-2 -5,-4 Z' '#F4FBA3' 'Transparent' 0)
    [void](Add-Shape $burst 'M-2,-3 L-7,-13 -4,-14 2,-6 9,-11 11,-8 5,-2 14,2 13,5 4,3 6,12 3,13 -1,6 -8,12 -10,10 -6,3 -15,1 -14,-2 Z' '#D2E94F' '#819B2E' 1)
    [void](Add-Shape $burst 'M-17,-8 Q-13,-8 -13,-5 Q-14,-2 -17,-4 Z M15,-8 Q19,-11 20,-7 Q19,-3 15,-5 Z M10,15 Q14,13 15,17 Q15,21 11,19 Z' '#EDFA81' '#A6BC39' 0.9)
    $growth = [Windows.Media.ScaleTransform]::new()
    $spread = [Windows.Media.ScaleTransform]::new()
    $bubble.RenderTransform = $growth
    $burst.RenderTransform = $spread
    [pscustomobject]@{ Bubble = $bubble; Burst = $burst; Growth = $growth; Spread = $spread; Size = $spot.Size; Delay = $spot.Delay }
}
$bolterArms = [Windows.Controls.Canvas]::new()
$bolterArms.IsHitTestVisible = $false
[Windows.Controls.Panel]::SetZIndex($bolterArms, 2)
[void]$stage.Children.Add($bolterArms)
$bolterHands = [Windows.Controls.Canvas]::new()
$bolterHands.IsHitTestVisible = $false
[Windows.Controls.Panel]::SetZIndex($bolterHands, 4)
[void]$stage.Children.Add($bolterHands)

$bolterBodyClip = [Windows.Media.Geometry]::Parse('M0,0 H192 V208 H0 Z')
$bolterLimbs = foreach ($arm in @(
    @{
        Shoulder = [Windows.Point]::new(47, 81)
        Elbow = [Windows.Point]::new(34, 111)
        Grip = [Windows.Point]::new(34, 138)
        ShoulderMask = 'M12,63 H53 L61,73 63,92 56,114 45,121 11,118 Z'
        GauntletMask = 'M11,103 L52,110 53,125 46,145 34,152 19,147 12,134 Z'
    }
    @{
        Shoulder = [Windows.Point]::new(145, 81)
        Elbow = [Windows.Point]::new(158, 111)
        Grip = [Windows.Point]::new(158, 138)
        ShoulderMask = 'M180,63 H139 L131,73 129,92 136,114 147,121 181,118 Z'
        GauntletMask = 'M181,103 L140,110 139,125 146,145 158,152 173,147 180,134 Z'
    }
)) {
    $shoulderMask = [Windows.Media.Geometry]::Parse($arm.ShoulderMask)
    $gauntletMask = [Windows.Media.Geometry]::Parse($arm.GauntletMask)
    $bolterBodyClip = [Windows.Media.Geometry]::Combine(
        $bolterBodyClip, $shoulderMask, [Windows.Media.GeometryCombineMode]::Exclude, $null)
    $bolterBodyClip = [Windows.Media.Geometry]::Combine(
        $bolterBodyClip, $gauntletMask, [Windows.Media.GeometryCombineMode]::Exclude, $null)

    $upper = [Windows.Controls.Image]::new()
    $forearm = [Windows.Controls.Image]::new()
    foreach ($piece in @($upper, $forearm)) {
        $piece.Source = $frames['0,0']
        $piece.Width = 192
        $piece.Height = 208
        $piece.IsHitTestVisible = $false
        $piece.RenderTransform = [Windows.Media.MatrixTransform]::new()
    }
    $upper.Clip = $shoulderMask
    $forearm.Clip = $gauntletMask
    [void]$bolterArms.Children.Add($upper)
    [void]$bolterHands.Children.Add($forearm)
    [pscustomobject]@{ Shoulder = $arm.Shoulder; Elbow = $arm.Elbow; Grip = $arm.Grip; Upper = $upper; Forearm = $forearm }
}

function Move-ArmorPiece($piece, [Windows.Point]$start, [Windows.Point]$end,
    [Windows.Point]$targetStart, [Windows.Point]$targetEnd) {
    $original = $end - $start
    $target = $targetEnd - $targetStart
    $angle = ([Math]::Atan2($target.Y, $target.X) - [Math]::Atan2($original.Y, $original.X)) * 180 / [Math]::PI
    $scale = $target.Length / $original.Length
    $matrix = [Windows.Media.Matrix]::Identity
    $matrix.Translate(-$start.X, -$start.Y)
    $matrix.Scale($scale, $scale)
    $matrix.Rotate($angle)
    $matrix.Translate($targetStart.X, $targetStart.Y)
    $piece.RenderTransform.Matrix = $matrix
}

$bolter = [Windows.Controls.Canvas]::new()
$bolter.IsHitTestVisible = $false
[Windows.Controls.Panel]::SetZIndex($bolter, 3)
[void]$stage.Children.Add($bolter)
$bolterFlip = [Windows.Media.ScaleTransform]::new(1, 1, 96, 108)
$bolterLift = [Windows.Media.TranslateTransform]::new()
$bolterAim = [Windows.Media.RotateTransform]::new(0, 96, 108)
$bolterMotion = [Windows.Media.TransformGroup]::new()
[void]$bolterMotion.Children.Add([Windows.Media.ScaleTransform]::new(1.22, 1.38, 173, 104))
[void]$bolterMotion.Children.Add($bolterFlip)
[void]$bolterMotion.Children.Add($bolterLift)
[void]$bolterMotion.Children.Add($bolterAim)
$bolter.RenderTransform = $bolterMotion

[void](Add-Shape $bolter 'M101,109 L114,110 112,125 102,128 97,123 Z' '#494438' '#2A251D' 2)
[void](Add-Shape $bolter 'M112,111 L129,112 130,124 124,134 114,132 118,123 Z' '#444338' '#22231E' 2)
[void](Add-Shape $bolter 'M96,100 L103,90 150,90 157,95 157,110 149,116 100,116 93,108 Z' '#675C42' '#29251D' 2.5)
[void](Add-Shape $bolter 'M105,92 H149 L153,96 V100 H103 Z' '#A18A59' '#473B2B' 1.3)
[void](Add-Shape $bolter 'M114,102 H142 V110 H114 Z M151,98 H168 V109 H151 Z' '#46483D' '#282923' 1.6)
[void](Add-Shape $bolter 'M166,95 H173 V112 H166 Z' '#706D57' '#262720' 2)
[void](Add-Shape $bolter 'M120,104 V108 M126,104 V108 M132,104 V108 M138,104 V108' 'Transparent' '#B3A784' 1.3)
$flash = Add-Shape $bolter 'M173,100 L182,96 181,91 188,96 192,92 190,100 192,105 186,107 186,114 180,109 174,108 Z' '#FFB737' '#F17A24' 1
$flashCore = Add-Shape $bolter 'M173,102 L185,100 190,103 185,106 173,106 Z' '#FFF9B4' 'Transparent' 0
function New-AmbientLayer {
    $layer = [Windows.Controls.Canvas]::new()
    $layer.IsHitTestVisible = $false
    $layer.Opacity = 0
    [Windows.Controls.Panel]::SetZIndex($layer, 2)
    [void]$stage.Children.Add($layer)
    $layer
}

function Add-ArmorCutout($parent, $mask) {
    $piece = [Windows.Controls.Image]::new()
    $piece.Source = $frames['0,0']
    $piece.Width = 192
    $piece.Height = 208
    $piece.Clip = $mask
    [void]$parent.Children.Add($piece)
    $piece
}

$stomp = New-AmbientLayer
$bootMask = [Windows.Media.Geometry]::Parse('M109,156 L144,152 154,162 173,193 166,202 109,202 102,185 Z')
$stompBody = [Windows.Media.Geometry]::Combine(
    [Windows.Media.Geometry]::Parse('M0,0 H192 V208 H0 Z'), $bootMask, 'Exclude', $null)
$skull = [Windows.Controls.Canvas]::new()
[void]$stomp.Children.Add($skull)
[void](Add-Shape $skull 'M145,187 Q139,179 145,170 Q154,160 166,166 Q176,169 177,181 L173,190 170,197 155,198 151,191 Z' '#D2C1A0' '#5D503C' 2)
[void](Add-Shape $skull 'M149,176 Q152,171 157,174 L156,181 151,182 Z M162,174 Q168,171 171,176 L168,182 163,181 Z M157,187 L160,181 163,187 Z' '#524533' '#3A3326' 1)
[void](Add-Shape $skull 'M155,192 L171,191 M159,192 V197 M164,192 V197 M168,192 V196' 'Transparent' '#736044' 1.2)
$boot = Add-ArmorCutout $stomp $bootMask
$bootMotion = [Windows.Media.TranslateTransform]::new()
$boot.RenderTransform = $bootMotion

$fragments = foreach ($i in 0..6) {
    $chip = Add-Shape $stomp 'M-4,-2 L2,-4 5,0 1,3 -3,2 Z' '#DACCAC' '#69573D' 0.9
    $shift = [Windows.Media.TranslateTransform]::new()
    $spin = [Windows.Media.RotateTransform]::new()
    $chipMotion = [Windows.Media.TransformGroup]::new()
    [void]$chipMotion.Children.Add($spin)
    [void]$chipMotion.Children.Add($shift)
    $chip.RenderTransform = $chipMotion
    [pscustomobject]@{ Shape = $chip; Shift = $shift; Spin = $spin; X = 17 * ($i - 3); Y = 25 + 12 * ($i % 3) }
}

$helmetLayer = New-AmbientLayer
[Windows.Controls.Panel]::SetZIndex($helmetLayer, 3)
$helmetMask = [Windows.Media.Geometry]::Parse('M60,10 H131 L144,45 137,75 126,94 H67 L55,75 51,49 Z')
$helmetBody = [Windows.Media.Geometry]::Combine($bolterBodyClip, $helmetMask, 'Exclude', $null)
$helmet = Add-ArmorCutout $helmetLayer $helmetMask
$helmetLift = [Windows.Media.TranslateTransform]::new()
$helmet.RenderTransform = $helmetLift

$breather = New-AmbientLayer
$breather.RenderTransform = $ambientFall
$bottleArm = $bolterLimbs[1]
$bottleBody = [Windows.Media.Geometry]::Combine(
    [Windows.Media.Geometry]::Parse('M0,0 H192 V208 H0 Z'),
    [Windows.Media.Geometry]::Combine($bottleArm.Upper.Clip, $bottleArm.Forearm.Clip, 'Union', $null),
    'Exclude', $null)
$bottleShoulder = Add-ArmorCutout $breather $bottleArm.Upper.Clip
$bottleShoulder.RenderTransform = [Windows.Media.MatrixTransform]::new()
$bottle = [Windows.Controls.Canvas]::new()
[void]$breather.Children.Add($bottle)
$bottleLift = [Windows.Media.TranslateTransform]::new()
$bottle.RenderTransform = $bottleLift
$filterSeal = Add-Shape $bottle 'M85,83 Q96,78 107,83 V94 Q96,100 85,94 Z' '#73624A' '#342C21' 2
[void](Add-Shape $bottle 'M88,85 H104 V96 L109,99 111,108 H81 L83,99 88,96 Z' '#858875' '#2C3024' 2)
[void](Add-Shape $bottle 'M85,96 H107 M84,101 H108' 'Transparent' '#B8B69A' 1.5)
[void](Add-Shape $bottle 'M81,106 L88,102 H104 L111,106 112,133 107,141 H85 L80,133 Z' '#486C32' '#272B1F' 2.6)
[void](Add-Shape $bottle 'M85,110 H107 V131 Q96,137 85,131 Z' '#77A844' '#334C29' 1.3)
[void](Add-Shape $bottle 'M87,123 Q95,119 105,124 V131 Q96,135 87,131 Z' '#A9D84A' 'Transparent' 0)
[void](Add-Shape $bottle 'M87,108 V132 M103,108 V132 M83,134 H109 M87,138 H105' 'Transparent' '#A49668' 1.3)
$bottleGauntlet = Add-ArmorCutout $breather $bottleArm.Forearm.Clip
$bottleGauntlet.RenderTransform = [Windows.Media.MatrixTransform]::new()
$lensFog = Add-Shape $breather 'M69,60 A10,9 0 1 0 89,60 A10,9 0 1 0 69,60 Z M103,60 A10,9 0 1 0 123,60 A10,9 0 1 0 103,60 Z' '#A9FF25' '#62BC24' 1.5

$effect = @($weapon, $jet, $coat, $bolterArms, $bolter, $bolterHands, $stomp, $helmetLayer, $breather)
$eraseClip = [Windows.Media.RectangleGeometry]::new([Windows.Rect]::new(0, 0, 192, 208))
$exitBeam = [Windows.Controls.Canvas]::new()
$exitBeam.IsHitTestVisible = $false
$exitBeam.Opacity = 0
[Windows.Controls.Panel]::SetZIndex($exitBeam, 5)
[void]$stage.Children.Add($exitBeam)
$exitBeamPosition = [Windows.Media.TranslateTransform]::new()
$exitBeam.RenderTransform = $exitBeamPosition
[void](Add-Shape $exitBeam 'M0,-4 H192 V4 H0 Z' '#48D32125' 'Transparent' 0)
[void](Add-Shape $exitBeam 'M1,-2 H191 V2 H1 Z' '#DFEF3D29' 'Transparent' 0)
[void](Add-Shape $exitBeam 'M0,0 H192' 'Transparent' '#FFFCC6' 1.15)
foreach ($layer in $effect) { $layer.Opacity = 0 }

$state = @{
    HoverAt = -1.0
    SprayAt = -1.0
    BolterAt = -1.0
    TypingUntil = 0.0
    ExitAt = -1.0
    TypingWord = ''
    AmbientKind = 0
    AmbientAt = 0.0
    AmbientDue = (Get-Random -Minimum 60000 -Maximum 180001)
    BolterAngle = 0.0
    Dragging = $false
    DragAt = $null
    DragOrigin = $null
    DragRow = 1
    WalkDirection = -1
    Walking = $false
    IdleSince = 0.0
    LastTick = 0.0
    Watch = $false
    Working = $false
    LastProbe = -1000.0
    LastFrame = ''
}
$clock = [Diagnostics.Stopwatch]::StartNew()
$typingWords = @(
    'ROT', 'RUST', 'SPORE', 'POX', 'FLY', 'SWARM', 'MOLD', 'SLIME', 'FUMES', 'BOIL',
    'DECAY', 'FILTH', 'BILE', 'TOXIN', 'CYST', 'SCAB', 'GRIME', 'VENOM', 'OOZE', 'WORM'
)

function Update-TypingBubble([int]$presses, [double]$now) {
    if ($now -ge $state.TypingUntil) {
        $typingText.Text = ''
        $state.TypingWord = ''
    }
    if ($presses -gt 0) {
        for ($i = 0; $i -lt $presses; $i++) {
            if ($typingText.Text.Length -eq $state.TypingWord.Length) {
                $previous = $state.TypingWord
                $state.TypingWord = $typingWords | Where-Object { $_ -ne $previous } | Get-Random
                $typingText.Text = ''
            }
            $typingText.Text += $state.TypingWord[$typingText.Text.Length]
        }
        $state.TypingUntil = $now + 2200
    }

    if ($window.IsVisible -and $typingText.Text.Length -gt 0) {
        $typingWindow.Left = $window.Left + ($window.Width - $typingWindow.Width) / 2
        $typingWindow.Top = $window.Top - $typingWindow.Height + 4
        if (-not $typingWindow.IsVisible) { $typingWindow.Show() }
    } elseif ($typingWindow.IsVisible) {
        $typingWindow.Hide()
    }
}

$menu = [Windows.Controls.ContextMenu]::new()
$play = [Windows.Controls.MenuItem]::new()
$play.Header = 'Play'
$play.Add_Click({
    if ($state.ExitAt -lt 0) {
        . (Join-Path $PSScriptRoot 'RotBoard.ps1')
        Show-RotBoard $window
    }
})
[void]$menu.Items.Add($play)
$learnMore = [Windows.Controls.MenuItem]::new()
$learnMore.Header = 'Learn more'
foreach ($guide in @(
    @{ Title = '40K'; Url = 'https://wahapedia.ru/wh40k10ed/factions/death-guard/' }
    @{ Title = 'Kill Team'; Url = 'https://wahapedia.ru/kill-team3/kill-teams/plague-marines/' }
    @{ Title = 'AoS'; Url = 'https://wahapedia.ru/aos4/factions/maggotkin-of-nurgle/' }
    @{ Title = 'Horus Heresy'; Url = 'https://wahapedia.ru/heresy3/factions/legiones-astartes/#Death-Guard' }
)) {
    $guideItem = [Windows.Controls.MenuItem]::new()
    $guideItem.Header = $guide.Title
    $guideItem.Tag = $guide.Url
    $guideItem.Add_Click({
        param($sender, $eventArgs)
        Start-Process -FilePath ([string]$sender.Tag)
    })
    [void]$learnMore.Items.Add($guideItem)
}
[void]$menu.Items.Add($learnMore)
$quit = [Windows.Controls.MenuItem]::new()
$quit.Header = 'Exit'
$quit.Add_Click({
    if ($state.ExitAt -ge 0) { return }
    $state.ExitAt = $clock.Elapsed.TotalMilliseconds
    $timer.Interval = [TimeSpan]::FromMilliseconds(15)
    $typingText.Text = ''
    if ($typingWindow.IsVisible) { $typingWindow.Hide() }
})
[void]$menu.Items.Add($quit)
$stage.ContextMenu = $menu

function Get-MascotMonitor {
    $center = $window.PointToScreen([Windows.Point]::new($window.ActualWidth / 2, $window.ActualHeight / 2))
    [Windows.Forms.Screen]::FromPoint([Drawing.Point]::new([int]$center.X, [int]$center.Y))
}

function Get-NeighborEdge([Drawing.Rectangle]$current, [Drawing.Rectangle]$other) {
    if ($other.Left -ge $current.Right) { return 'Right' }
    if ($other.Right -le $current.Left) { return 'Left' }
    if ($other.Top -ge $current.Bottom) { return 'Bottom' }
    return 'Top'
}

function Start-BolterShot([Windows.Point]$point, [double]$now) {
    if ($point.X -ge 0 -and $point.X -lt $window.ActualWidth -and
        $point.Y -ge 0 -and $point.Y -lt $window.ActualHeight) { return }

    $x = $point.X - $window.ActualWidth / 2
    $y = $point.Y - $window.ActualHeight / 2
    $angle = [Math]::Atan2($y, $x)
    $state.BolterAngle = $angle * 180 / [Math]::PI
    $state.BolterAt = $now
}

function Get-DesktopPoint {
    $cursor = [Windows.Forms.Cursor]::Position
    $window.PointFromScreen([Windows.Point]::new($cursor.X, $cursor.Y))
}

$stage.Add_MouseEnter({ $state.HoverAt = $clock.Elapsed.TotalMilliseconds })
$stage.Add_MouseLeave({ $state.HoverAt = -1 })
$stage.Add_MouseLeftButtonDown({
    $state.DragAt = [Windows.Forms.Cursor]::Position
    $state.DragOrigin = [Windows.Point]::new($window.Left, $window.Top)
    $state.Dragging = $false
    if (-not $stage.CaptureMouse()) { $state.DragAt = $null }
})
$stage.Add_MouseMove({
    if ($null -eq $state.DragAt) { return }
    $cursor = [Windows.Forms.Cursor]::Position
    $dpi = [Windows.Media.VisualTreeHelper]::GetDpi($window)
    $dx = ($cursor.X - $state.DragAt.X) / $dpi.DpiScaleX
    $dy = ($cursor.Y - $state.DragAt.Y) / $dpi.DpiScaleY
    if (-not $state.Dragging -and
        [Math]::Abs($dx) -lt [Windows.SystemParameters]::MinimumHorizontalDragDistance -and
        [Math]::Abs($dy) -lt [Windows.SystemParameters]::MinimumVerticalDragDistance) { return }

    $state.Dragging = $true
    $state.SprayAt = -1
    $left = $state.DragOrigin.X + $dx
    if ($left -lt $window.Left) { $state.DragRow = 2 }
    elseif ($left -gt $window.Left) { $state.DragRow = 1 }
    $window.Left = $left
    $window.Top = $state.DragOrigin.Y + $dy
})
$stage.Add_MouseLeftButtonUp({
    param($sender, $eventArgs)
    if ($null -eq $state.DragAt) { return }
    $point = $eventArgs.GetPosition($stage)
    if (-not $state.Dragging -and $point.X -ge 0 -and $point.X -lt $stage.Width -and
        $point.Y -ge 0 -and $point.Y -lt $stage.Height) {
        $state.SprayAt = $clock.Elapsed.TotalMilliseconds
    }
    $stage.ReleaseMouseCapture()
})
$stage.Add_LostMouseCapture({
    $state.DragAt = $null
    $state.Dragging = $false
})

function Test-ChatGPTWorking {
    $uia = [Windows.Automation.AutomationElement]
    $condition = [Windows.Automation.PropertyCondition]::new(
        $uia::ControlTypeProperty, [Windows.Automation.ControlType]::Button)
    foreach ($process in (Get-Process -Name ChatGPT -ErrorAction SilentlyContinue)) {
        if ($process.MainWindowHandle -eq [IntPtr]::Zero) { continue }
        try {
            $root = $uia::FromHandle($process.MainWindowHandle)
            foreach ($button in $root.FindAll([Windows.Automation.TreeScope]::Descendants, $condition)) {
                $info = $button.Current
                if (-not $info.IsOffscreen -and $info.Name -match '^(Stop( generating| streaming| response)?|Detener( la generaci.n)?|Остановить( генерацию| ответ)?)$') {
                    return $true
                }
            }
        } catch [Windows.Automation.ElementNotAvailableException] {
            continue
        }
    }
    return $false
}

$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(45)
$renderFrame = {
    $now = $clock.Elapsed.TotalMilliseconds
    $elapsed = [Math]::Min(100.0, $now - $state.LastTick)
    $state.LastTick = $now
    if ($state.ExitAt -ge 0) {
        $line = [Math]::Min(208.0, 4 * [Math]::Floor(($now - $state.ExitAt) / 10))
        foreach ($layer in $effect) { $layer.Opacity = 0 }
        foreach ($blister in $blisters) {
            $blister.Bubble.Opacity = 0
            $blister.Burst.Opacity = 0
        }
        $pushArms.Opacity = 0
        $art.RenderTransform = [Windows.Media.Transform]::Identity
        $eraseClip.Rect = [Windows.Rect]::new(0, $line, 192, 208 - $line)
        $art.Clip = $eraseClip
        $exitBeamPosition.Y = $line
        $exitBeam.Opacity = if ($line -lt 208) { 1 } else { 0 }
        if ($line -ge 208) { $window.Close() }
        return
    }
    Update-TypingBubble ([DesktopInput]::TakeTypingPulses()) $now
    if ($state.Watch -and $now - $state.LastProbe -ge 1250) {
        $state.LastProbe = $now
        try { $state.Working = Test-ChatGPTWorking }
        catch { $state.Working = $false }
    }

    $age = $now - $state.SprayAt
    $spraying = $state.SprayAt -ge 0 -and $age -lt 2240
    $click = [DesktopInput]::TakeClick()
    if ($null -ne $click -and $window.IsVisible -and -not $menu.IsOpen -and
        $null -eq $state.DragAt -and -not $spraying) {
        $clickedMonitor = [Windows.Forms.Screen]::FromPoint([Drawing.Point]::new($click.X, $click.Y))
        $currentMonitor = Get-MascotMonitor
        if ($clickedMonitor.DeviceName -eq $currentMonitor.DeviceName) {
            Start-BolterShot ($window.PointFromScreen([Windows.Point]::new($click.X, $click.Y))) $now
        }
    }
    $shotAge = $now - $state.BolterAt
    $shooting = $state.BolterAt -ge 0 -and $shotAge -lt 620
    $busy = $null -ne $state.DragAt -or $spraying -or $shooting -or $state.Working -or $stage.IsMouseOver -or $menu.IsOpen
    if ($busy) {
        $state.Walking = $false
        $state.IdleSince = $now
    }

    $pushArms.Opacity = 0
    $art.Clip = $null
    $pushFace.ScaleX = 1
    $ambientDrop.Y = 0
    $ambientFall.ScaleX = 1
    $ambientFall.ScaleY = 1
    $pushLean.AngleX = 0
    $pushLean.AngleY = 0
    $monitor = $null
    $edge = $null
    if (-not $busy -and $window.IsVisible) {
        $monitor = Get-MascotMonitor
        $cursorMonitor = [Windows.Forms.Screen]::FromPoint([Windows.Forms.Cursor]::Position)
        if ($monitor.DeviceName -ne $cursorMonitor.DeviceName) {
            $edge = Get-NeighborEdge $monitor.Bounds $cursorMonitor.Bounds
        }
    }

    if ($state.AmbientKind -ne 0 -and ($busy -or $edge -or $now - $state.AmbientAt -ge 2450)) {
        $state.AmbientKind = 0
        $state.AmbientDue = $now + (Get-Random -Minimum 60000 -Maximum 180001)
    }
    if ($state.AmbientKind -eq 0 -and -not $busy -and -not $edge -and
        -not $state.Walking -and $now -ge $state.AmbientDue) {
        $state.AmbientKind = Get-Random -Minimum 1 -Maximum 4
        $state.AmbientAt = $now
    }

    $row = 0
    $column = [int]([Math]::Floor($now / 175) % 6)
    foreach ($shape in $effect) { $shape.Opacity = 0 }
    foreach ($blister in $blisters) {
        $blister.Bubble.Opacity = 0
        $blister.Burst.Opacity = 0
    }
    if ($state.Dragging) {
        $row = $state.DragRow
        $column = [int]([Math]::Floor($now / 90) % 8)
    } elseif ($spraying) {
        $row = 3
        $column = 2
        $draw = [Math]::Min(1.0, $age / 380)
        $draw = $draw * $draw * (3 - 2 * $draw)
        $stow = [Math]::Max(0.0, [Math]::Min(1.0, ($age - 1000) / 420))
        $reach = $draw * (1 - $stow)
        $weaponMotion.X = 11 + 7 * $reach
        $weaponMotion.Y = -46 + 40 * $reach
        $weaponAngle.Angle = 64 * (1 - $reach)
        $weapon.Opacity = [Math]::Min(1.0, $age / 90) * (1 - $stow)
        $weaponDepth = if ($reach -lt 0.32) { -1 } else { 2 }
        [Windows.Controls.Panel]::SetZIndex($weapon, $weaponDepth)

        if ($age -ge 400 -and $age -lt 585) {
            $expansion = 0.08 + 1.62 * [Math]::Min(1.0, ($age - 400) / 185)
            $jetScale.ScaleX = $expansion
            $jetScale.ScaleY = $expansion
            $jet.Opacity = 1
        }
        if ($age -ge 485) {
            $coat.Opacity = [Math]::Min(1.0, ($age - 485) / 100)
            $progress = [Math]::Max(0.0, [Math]::Min(1.0, ($age - 790) / 1450))
            if ($progress -gt 0) {
                $coat.Data = $drainingCoat
            } else {
                $coat.Data = $fullCoat
            }
            $drain.Y = if ($progress -gt 0) { -78 + 286 * $progress } else { 0 }
        }
    } elseif ($shooting) {
        if ($state.AmbientKind -ne 0 -and ($busy -or $edge -or $now - $state.AmbientAt -ge 2450)) {
        $state.AmbientKind = 0
        $state.AmbientDue = $now + (Get-Random -Minimum 60000 -Maximum 180001)
    }
    if ($state.AmbientKind -eq 0 -and -not $busy -and -not $edge -and
        -not $state.Walking -and $now -ge $state.AmbientDue) {
        $state.AmbientKind = Get-Random -Minimum 1 -Maximum 4
        $state.AmbientAt = $now
    }

    $row = 0
        $column = 0
        $raise = [Math]::Min(1.0, $shotAge / 135)
        $lower = [Math]::Max(0.0, ($shotAge - 420) / 200)
        $recoil = if ($shotAge -ge 150 -and $shotAge -lt 260) {
            12 * (260 - $shotAge) / 110
        } else { 0 }
        $bolterFlip.ScaleY = if ([Math]::Abs($state.BolterAngle) -gt 90) { -1 } else { 1 }
        $bolterAim.Angle = $state.BolterAngle + $bolterFlip.ScaleY * (30 * (1 - $raise) + 26 * $lower - 0.6 * $recoil)
        $bolterLift.X = -$recoil - 14 * $lower
        $bolterLift.Y = $bolterFlip.ScaleY * (27 * (1 - $raise) + 22 * $lower)
        $bolter.Opacity = 1 - $lower
        $bolterArms.Opacity = $bolter.Opacity
        $bolterHands.Opacity = $bolter.Opacity
        $art.Clip = $bolterBodyClip
        for ($i = 0; $i -lt $bolterLimbs.Count; $i++) {
            $limb = $bolterLimbs[$i]
            $side = if ($i -eq 0) { -1 } else { 1 }
            $gripX = if ($side -eq $bolterFlip.ScaleY) { 141 } else { 105 }
            $grip = $bolterMotion.Transform([Windows.Point]::new($gripX, 119))
            $span = $grip - $limb.Shoulder
            $length = [Math]::Max(1.0, $span.Length)
            $bend = [Math]::Sqrt([Math]::Max(16.0, 29 * 29 - $length * $length / 4))
            $elbow = [Windows.Point]::new(
                $limb.Shoulder.X + $span.X / 2 - $side * $span.Y * $bend / $length,
                $limb.Shoulder.Y + $span.Y / 2 + $side * $span.X * $bend / $length)
            Move-ArmorPiece $limb.Upper $limb.Shoulder $limb.Elbow $limb.Shoulder $elbow
            Move-ArmorPiece $limb.Forearm $limb.Elbow $limb.Grip $elbow $grip
        }
        $flash.Opacity = if ($shotAge -ge 150 -and $shotAge -lt 250) { (250 - $shotAge) / 100 } else { 0 }
        $flashCore.Opacity = $flash.Opacity
    } elseif ($state.HoverAt -ge 0 -and -not $menu.IsOpen) {
        if ($state.AmbientKind -ne 0 -and ($busy -or $edge -or $now - $state.AmbientAt -ge 2450)) {
        $state.AmbientKind = 0
        $state.AmbientDue = $now + (Get-Random -Minimum 60000 -Maximum 180001)
    }
    if ($state.AmbientKind -eq 0 -and -not $busy -and -not $edge -and
        -not $state.Walking -and $now -ge $state.AmbientDue) {
        $state.AmbientKind = Get-Random -Minimum 1 -Maximum 4
        $state.AmbientAt = $now
    }

    $row = 0
        $column = 0
        $hoverAge = $now - $state.HoverAt
        foreach ($blister in $blisters) {
            if ($hoverAge -lt $blister.Delay) { continue }
            $phase = ($hoverAge - $blister.Delay) % 1280
            if ($phase -lt 880) {
                $size = $blister.Size * (0.12 + 0.88 * $phase / 880)
                $blister.Growth.ScaleX = $size
                $blister.Growth.ScaleY = $size
                $blister.Bubble.Opacity = [Math]::Min(1.0, $phase / 130)
            } elseif ($phase -lt 1160) {
                $pop = ($phase - 880) / 280
                $size = $blister.Size * (0.48 + 0.8 * $pop)
                $blister.Spread.ScaleX = $size
                $blister.Spread.ScaleY = $size
                $blister.Burst.Opacity = 1 - $pop
            }
        }
    } elseif ($state.Working) {
        $row = 7
    } elseif ($state.AmbientKind -ne 0) {
        $column = 0
        $ambientAge = $now - $state.AmbientAt
        switch ($state.AmbientKind) {
            1 {
                $stomp.Opacity = 1
                $art.Clip = $stompBody
                $lift = [Math]::Min(1.0, $ambientAge / 470)
                $strike = [Math]::Max(0.0, [Math]::Min(1.0, ($ambientAge - 470) / 180))
                $return = [Math]::Max(0.0, [Math]::Min(1.0, ($ambientAge - 1010) / 440))
                $bootMotion.X = 29 * $lift * (1 - $return)
                $bootMotion.Y = -27 * $lift + 27 * $strike
                $skull.Opacity = if ($ambientAge -lt 650) { [Math]::Min(1.0, $ambientAge / 180) } else { 0 }
                $burstAge = ($ambientAge - 650) / 700
                foreach ($fragment in $fragments) {
                    $fragment.Shape.Opacity = if ($burstAge -ge 0 -and $burstAge -lt 1) { 1 - $burstAge } else { 0 }
                    $fragment.Shift.X = 160 + $fragment.X * $burstAge
                    $fragment.Shift.Y = 182 - $fragment.Y * (4 * $burstAge * (1 - $burstAge))
                    $fragment.Spin.Angle = $fragment.X * $burstAge * 7
                }
            }
            2 {
                $helmetLayer.Opacity = 1
                $art.Clip = $helmetBody
                $extension = [Math]::Min(1.0, [Math]::Min($ambientAge / 650, (2450 - $ambientAge) / 700))
                $ambientDrop.Y = 17 * $extension
                $helmetLift.Y = -12 * $extension
                $bolterArms.Opacity = 1
                $bolterHands.Opacity = 1
                for ($i = 0; $i -lt $bolterLimbs.Count; $i++) {
                    $limb = $bolterLimbs[$i]
                    $side = 2 * $i - 1
                    $shoulder = [Windows.Point]::new($limb.Shoulder.X, $limb.Shoulder.Y + $ambientDrop.Y)
                    $elbow = [Windows.Point]::new($limb.Elbow.X, $limb.Elbow.Y - 43 * $extension)
                    $grip = [Windows.Point]::new($limb.Grip.X - $side * 29 * $extension, $limb.Grip.Y - 86 * $extension)
                    Move-ArmorPiece $limb.Upper $limb.Shoulder $limb.Elbow $shoulder $elbow
                    Move-ArmorPiece $limb.Forearm $limb.Elbow $limb.Grip $elbow $grip
                }
            }
            3 {
                $breather.Opacity = [Math]::Min(1.0, [Math]::Min($ambientAge / 260, (2450 - $ambientAge) / 340))
                $connect = [Math]::Min(1.0, $ambientAge / 540)
                $bottleLift.X = 36 * (1 - $connect)
                                $bottleLift.Y = 33 * (1 - $connect)
                $filterSeal.Opacity = $connect * $connect
                $art.Clip = $bottleBody
                $elbow = [Windows.Point]::new(164, 121 + 12 * (1 - $connect))
                $grip = [Windows.Point]::new(108 + $bottleLift.X, 125 + $bottleLift.Y)
                Move-ArmorPiece $bottleShoulder $bottleArm.Shoulder $bottleArm.Elbow $bottleArm.Shoulder $elbow
                Move-ArmorPiece $bottleGauntlet $bottleArm.Elbow $bottleArm.Grip $elbow $grip
                $lensFog.Opacity = [Math]::Max(0.0, [Math]::Min(1.0, ($ambientAge - 560) / 440))
                $fall = [Math]::Max(0.0, [Math]::Min(1.0, [Math]::Min(($ambientAge - 1120) / 420, (2450 - $ambientAge) / 480)))
                $ambientFall.ScaleX = 1 - 0.18 * $fall
                $ambientFall.ScaleY = 1 - 0.74 * $fall
            }
        }
    } elseif ($edge) {
        $state.Walking = $false
        $state.IdleSince = $now
        $bounds = $monitor.WorkingArea
        $topLeft = $window.PointFromScreen([Windows.Point]::new($bounds.Left, $bounds.Top))
        $bottomRight = $window.PointFromScreen([Windows.Point]::new($bounds.Right, $bounds.Bottom))
        $axis = 'Left'
        $distance = $topLeft.X
        switch ($edge) {
            'Right' { $distance = $bottomRight.X - $window.Width }
            'Top' {
                $axis = 'Top'
                $distance = $topLeft.Y
            }
            'Bottom' {
                $axis = 'Top'
                $distance = $bottomRight.Y - $window.Height
            }
        }
        $step = 140 * $elapsed / 1000
        $window.$axis += [Math]::Sign($distance) * [Math]::Min($step, [Math]::Abs($distance))
        if ($edge -eq 'Left' -or $edge -eq 'Right') {
            $row = if ($edge -eq 'Left') { 2 } else { 1 }
            $column = [int]([Math]::Floor($now / 100) % 8)
        } else {
            $row = if ($edge -eq 'Top') { 9 } else { 10 }
            $column = 0
        }
        if ([Math]::Abs($distance) -le $step) {
            $effort = (1 + [Math]::Sin($now / 145)) / 2
            $bend.ScaleX = 1 - 0.13 * $effort
            $pushArms.Opacity = 1
            $art.Clip = $pushBodyClip
            $armFlip.ScaleX = 1
            $armTurn.Angle = 0
            $armOffset.Y = 0
            $column = 0
            switch ($edge) {
                'Left' {
                    $pushLean.AngleX = 2 + 7 * $effort
                }
                'Right' {
                    $row = 2
                    $pushFace.ScaleX = -1
                    $armFlip.ScaleX = -1
                    $pushLean.AngleX = -2 - 7 * $effort
                }
                'Top' {
                    $armTurn.Angle = 90
                    $armOffset.Y = -8
                    $pushLean.AngleY = -2 - 5 * $effort
                }
                'Bottom' {
                    $armTurn.Angle = -90
                    $armOffset.Y = 8
                    $pushLean.AngleY = 2 + 5 * $effort
                }
            }
        }
    } elseif (-not $busy -and ($state.Walking -or (
        $now - $state.IdleSince -ge $walkIdleMilliseconds -and
        (Get-UserIdleMilliseconds) -ge $walkIdleMilliseconds))) {
        $area = [Windows.SystemParameters]::WorkArea
        $minLeft = $area.Left
        $maxLeft = $area.Right - $window.Width
        if ($monitor) {
            $bounds = $monitor.WorkingArea
            $leftEdge = $window.PointFromScreen([Windows.Point]::new($bounds.Left, $bounds.Top))
            $rightEdge = $window.PointFromScreen([Windows.Point]::new($bounds.Right, $bounds.Top))
            $minLeft = $window.Left + $leftEdge.X
            $maxLeft = $window.Left + $rightEdge.X - $window.Width
        }
        if ($maxLeft -gt $minLeft) {
            if (-not $state.Walking) {
                $state.WalkDirection = if ($window.Left -lt ($minLeft + $maxLeft) / 2) { 1 } else { -1 }
                $state.Walking = $true
            }
            $target = if ($state.WalkDirection -gt 0) { $maxLeft } else { $minLeft }
            $remaining = ($target - $window.Left) * $state.WalkDirection
            $step = 75 * $elapsed / 1000
            if ($remaining -le $step) {
                $window.Left = $target
                $state.Walking = $false
                $state.IdleSince = $now
            } else {
                $window.Left += $state.WalkDirection * $step
                $row = if ($state.WalkDirection -gt 0) { 1 } else { 2 }
                $column = [int]([Math]::Floor($now / 90) % 8)
            }
        }
    } elseif ($window.IsVisible -and -not $menu.IsOpen) {
        $point = Get-DesktopPoint
        $x = $point.X - $window.ActualWidth / 2
        $y = $point.Y - $window.ActualHeight / 2
        $direction = ([int][Math]::Round([Math]::Atan2($x, -$y) * 8 / [Math]::PI) + 16) % 16
        $row = 9 + [int][Math]::Floor($direction / 8)
        $column = $direction % 8
    }
    $key = "$row,$column"
    if ($key -ne $state.LastFrame) {
        $art.Source = $frames[$key]
        $state.LastFrame = $key
    }
}
$timer.Add_Tick($renderFrame)
$window.Add_Closed({
    $timer.Stop()
    if ($typingWindow.IsVisible) { $typingWindow.Close() }
})

if ($SmokeTest) {
    if ($menu.Items.Count -ne 3 -or $menu.Items[0].Header -cne 'Play' -or
        $menu.Items[1].Header -cne 'Learn more' -or $menu.Items[2].Header -cne 'Exit') {
        throw 'Unexpected mascot menu items.'
    }
    $screen = [Drawing.Rectangle]::new(0, 0, 1920, 1080)
    if ((Get-NeighborEdge $screen ([Drawing.Rectangle]::new(-1280, 200, 1280, 800))) -ne 'Left' -or
        (Get-NeighborEdge $screen ([Drawing.Rectangle]::new(1920, -100, 1280, 800))) -ne 'Right' -or
        (Get-NeighborEdge $screen ([Drawing.Rectangle]::new(300, -800, 1280, 800))) -ne 'Top' -or
        (Get-NeighborEdge $screen ([Drawing.Rectangle]::new(300, 1080, 1280, 800))) -ne 'Bottom') {
        throw 'The mascot selected the wrong edge for a neighboring monitor.'
    }
    if ($frames.Count -ne 73 -or $stage.Children.Count -ne 12 + 2 * $blisters.Count) {
        throw "Unexpected sprite or layer count: $($frames.Count), $($stage.Children.Count)"
    }
    Start-Sleep -Milliseconds 1800
    $state.HoverAt = $clock.Elapsed.TotalMilliseconds - 950
    & $renderFrame
    if ($blisters[0].Burst.Opacity -le 0 -or $blisters[1].Bubble.Opacity -le 0 -or $weapon.Opacity -ne 0) {
        throw 'Hover did not animate blisters independently of the click spray.'
    }
    $state.HoverAt = $clock.Elapsed.TotalMilliseconds - 1480
    & $renderFrame
    if ($blisters[0].Bubble.Opacity -le 0 -or $blisters[0].Burst.Opacity -ne 0) {
        throw 'Hover blisters did not repeat their cycle.'
    }
    $state.HoverAt = -1
    & $renderFrame
    if ($blisters[0].Bubble.Opacity -ne 0 -or $blisters[0].Burst.Opacity -ne 0) {
        throw 'Blisters remained visible after hover ended.'
    }
    $state.SprayAt = $clock.Elapsed.TotalMilliseconds - 440
    & $renderFrame
    if ($state.LastFrame -ne '3,2' -or $weapon.Opacity -le 0 -or $jet.Opacity -le 0) {
        throw 'Click did not show the sprayer and spray.'
    }
    $state.SprayAt = $clock.Elapsed.TotalMilliseconds - 650
    & $renderFrame
    if ($coat.Opacity -ne 1 -or $drain.Y -ne 0 -or $null -ne $coat.OpacityMask) {
        throw 'Slime did not cover the full window.'
    }
    $state.SprayAt = $clock.Elapsed.TotalMilliseconds - 1650
    & $renderFrame
    if ($coat.Opacity -ne 1 -or $drain.Y -le 0 -or $drain.Y -ge 208) {
        throw 'Slime did not drain down the window.'
    }
    $state.DragAt = [Windows.Forms.Cursor]::Position
    $state.Dragging = $true
    $state.DragRow = 2
    & $renderFrame
    if ($state.LastFrame -notlike '2,*' -or $jet.Opacity -ne 0 -or $coat.Opacity -ne 0 -or $weapon.Opacity -ne 0) {
        throw 'Drag did not switch to the left walking frames.'
    }
    $state.DragAt = $null
    $state.Dragging = $false
    $state.SprayAt = -1
    $state.Working = $true
    & $renderFrame
    if ($state.LastFrame -notlike '7,*') {
        throw 'Working did not switch to the activity frames.'
    }
    $state.Working = $false
    [void](Get-UserIdleMilliseconds)
    $simulatedUserInput = @{ IdleMilliseconds = $walkIdleMilliseconds }
    function Get-UserIdleMilliseconds { $simulatedUserInput.IdleMilliseconds }

    $leftEdge = $workArea.Left
    $rightEdge = $workArea.Right - $window.Width
    $window.Left = $leftEdge
    $state.IdleSince = $clock.Elapsed.TotalMilliseconds - ($walkIdleMilliseconds - 1000)
    & $renderFrame
    if ($window.Left -ne $leftEdge -or $state.Walking) {
        throw 'The mascot started walking before the two-minute pause ended.'
    }
    $state.IdleSince = $clock.Elapsed.TotalMilliseconds - $walkIdleMilliseconds
    $simulatedUserInput.IdleMilliseconds = $walkIdleMilliseconds - 1
    & $renderFrame
    if ($window.Left -ne $leftEdge -or $state.Walking) {
        throw 'The mascot started walking despite recent Windows input.'
    }
    $simulatedUserInput.IdleMilliseconds = $walkIdleMilliseconds
    $state.LastTick = $clock.Elapsed.TotalMilliseconds - 45
    & $renderFrame
    if ($window.Left -le $leftEdge -or $state.LastFrame -notlike '1,*') {
        throw 'The mascot did not turn right at the left edge.'
    }
    $window.Left = $rightEdge - 1
    $state.LastTick = $clock.Elapsed.TotalMilliseconds - 45
    & $renderFrame
    if ($window.Left -ne $rightEdge -or $state.Walking -or $state.LastFrame -notlike '0,*') {
        throw 'The mascot did not stop at the right edge.'
    }
    & $renderFrame
    if ($window.Left -ne $rightEdge -or $state.Walking) {
        throw 'The mascot did not wait after arriving.'
    }
    $state.IdleSince = $clock.Elapsed.TotalMilliseconds - $walkIdleMilliseconds
    $state.LastTick = $clock.Elapsed.TotalMilliseconds - 45
    & $renderFrame
    if ($window.Left -ge $rightEdge -or $state.LastFrame -notlike '2,*') {
        throw 'The mascot did not turn left at the right edge.'
    }
    $state.Working = $false
    $state.Walking = $false
    $state.IdleSince = $clock.Elapsed.TotalMilliseconds
    Start-BolterShot ([Windows.Point]::new(1000, -100)) ($clock.Elapsed.TotalMilliseconds - 95)
    & $renderFrame
    $beforeRecoil = $bolterLimbs[1].Forearm.RenderTransform.Transform($bolterLimbs[1].Grip)
    $state.BolterAt = $clock.Elapsed.TotalMilliseconds - 174
    & $renderFrame
    if ($bolter.Opacity -ne 1 -or $bolterArms.Opacity -ne 1 -or $flash.Opacity -le 0 -or
        $bolterAim.Angle -ge 0 -or -not $stage.ClipToBounds) {
        throw 'The bolter did not aim and flash inside the window.'
    }
    for ($i = 0; $i -lt $bolterLimbs.Count; $i++) {
        $limb = $bolterLimbs[$i]
        $gripX = if ($i -eq 0) { 105 } else { 141 }
        $expectedGrip = $bolterMotion.Transform([Windows.Point]::new($gripX,119))
        $actualGrip = $limb.Forearm.RenderTransform.Transform($limb.Grip)
        if (($expectedGrip - $actualGrip).Length -gt 0.01) {
            throw 'An armored gauntlet separated from its grip during recoil.'
        }
    }
    if (($beforeRecoil - $bolterLimbs[1].Forearm.RenderTransform.Transform($bolterLimbs[1].Grip)).Length -lt 1) {
        throw 'The hands did not move during recoil.'
    }
    $state.BolterAt = -1
    & $renderFrame
    if ($bolter.Opacity -ne 0 -or $bolterArms.Opacity -ne 0) { throw 'Bolter pose remained visible after the shot.' }
    $state.AmbientDue = $clock.Elapsed.TotalMilliseconds - 1
    & $renderFrame
    if ($state.AmbientKind -lt 1 -or $state.AmbientKind -gt 3) { throw 'No ambient animation was selected.' }
    $state.AmbientKind = 1
    $state.AmbientAt = $clock.Elapsed.TotalMilliseconds - 875
    & $renderFrame
    if ($skull.Opacity -ne 0 -or $fragments[3].Shape.Opacity -le 0) { throw 'Skull did not break.' }
    $state.AmbientKind = 2
    $state.AmbientAt = $clock.Elapsed.TotalMilliseconds - 1000
    & $renderFrame
    if ($helmetLayer.Opacity -ne 1 -or $helmetLift.Y -ge 0 -or $ambientDrop.Y -le 0) { throw 'Helmet did not separate from the body.' }
    $state.AmbientKind = 3
    $state.AmbientAt = $clock.Elapsed.TotalMilliseconds - 1590
    & $renderFrame
    if ($lensFog.Opacity -ne 1 -or $filterSeal.Opacity -ne 1 -or $bottleLift.X -ne 0 -or $bottleLift.Y -ne 0 -or
        $ambientFall.ScaleY -gt 0.4 -or $ambientFall.Transform([Windows.Point]::new(96, 40)).X -ne 96) {
        throw 'The filter did not seal or the fall did not stay centered.'
    }
    $state.AmbientAt = $clock.Elapsed.TotalMilliseconds - 2500
    & $renderFrame
    $untilNext = $state.AmbientDue - $state.LastTick
    if ($state.AmbientKind -ne 0 -or $untilNext -lt 60000 -or $untilNext -gt 180000) { throw 'Ambient delay was outside the expected range.' }
    if ($typingWords.Count -ne 20 -or @($typingWords | Sort-Object -Unique).Count -ne 20 -or
        @($typingWords -cnotmatch '^[A-Z]{1,5}$').Count -ne 0) { throw 'Invalid typing dictionary.' }
    $typingNow = $clock.Elapsed.TotalMilliseconds
    Update-TypingBubble 1 $typingNow
    $word = $state.TypingWord
    if ($word -notin $typingWords -or $typingText.Text -cne $word.Substring(0,1)) {
        throw 'Typing did not reveal a word from the dictionary.'
    }
    Update-TypingBubble ($word.Length - 1) ($typingNow + 100)
    if ($typingText.Text -cne $word) { throw 'Typing did not finish revealing the word.' }
    Update-TypingBubble 1 ($typingNow + 200)
    if ($state.TypingWord -ceq $word -or $typingText.Text.Length -ne 1) { throw 'Typing did not start a new word.' }
    Update-TypingBubble 0 ($typingNow + 2500)
    if ($typingText.Text.Length -ne 0) { throw 'The word did not clear after the timeout.' }
    $state.ExitAt = $clock.Elapsed.TotalMilliseconds - 220
    & $renderFrame
    if ($exitBeam.Opacity -ne 1 -or $eraseClip.Rect.Y -le 0 -or $eraseClip.Rect.Height -le 0 -or
        $eraseClip.Rect.Y -ne $exitBeamPosition.Y) { throw 'Exit scan did not erase the rows above the beam.' }
    'Atlas loaded. Interactive animations, ambient animations, typing bubble and exit scan passed.'
    return
}
[DesktopInput]::StartMouseClicks()
try {
    [DesktopInput]::StartTypingPulse()
    $timer.Start()
    [void]$window.ShowDialog()
} finally {
    [DesktopInput]::StopTypingPulse()
    [DesktopInput]::StopMouseClicks()
}
