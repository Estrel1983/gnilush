function Show-RotBoard([Windows.Window]$owner) {
    foreach ($ownedWindow in $owner.OwnedWindows) {
        if ($ownedWindow.Name -eq 'RotBoard') {
            [void]$ownedWindow.Activate()
            return
        }
    }

    $layout = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Name="RotBoard" Title="Minesweeper · Gnilusha" Width="1150" Height="645"
        MinWidth="360" MinHeight="230" WindowStartupLocation="CenterOwner"
        Background="#181B14" FontFamily="Segoe UI" UseLayoutRounding="True">
    <Window.Resources>
        <RadialGradientBrush x:Key="Olive" GradientOrigin="0.35,0.25">
            <GradientStop Color="#B4BF58" Offset="0"/>
            <GradientStop Color="#76853B" Offset=".56"/>
            <GradientStop Color="#374622" Offset="1"/>
        </RadialGradientBrush>
        <RadialGradientBrush x:Key="Moss" GradientOrigin="0.34,0.26">
            <GradientStop Color="#A8B660" Offset="0"/>
            <GradientStop Color="#677F43" Offset=".55"/>
            <GradientStop Color="#31452A" Offset="1"/>
        </RadialGradientBrush>
        <RadialGradientBrush x:Key="Amber" GradientOrigin="0.36,0.26">
            <GradientStop Color="#C0B262" Offset="0"/>
            <GradientStop Color="#8C8042" Offset=".57"/>
            <GradientStop Color="#514728" Offset="1"/>
        </RadialGradientBrush>
        <Style x:Key="RotBubble" TargetType="ToggleButton">
            <Setter Property="Focusable" Value="False"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ToggleButton">
                        <Grid Background="Transparent">
                            <Canvas Width="28" Height="28" HorizontalAlignment="Center" VerticalAlignment="Center">
                                <Path x:Name="Stain" Opacity="0" Fill="#5C5631" Stroke="#746A3B" StrokeThickness=".65"
                                      Data="M3,17 Q2,14 7,12 L6,9 Q8,7 10,10 Q14,6 18,10 L22,9 25,12 22,15 Q27,17 24,20 L19,21 Q18,25 14,22 L10,24 7,21 Q4,21 3,17 Z M2,22 L4,22 4,24 2,24 Z M22,24 H24 V26 H22 Z"/>
                                <Canvas x:Name="Skin">
                                    <Canvas.RenderTransform>
                                        <ScaleTransform x:Name="Inflation" CenterX="14" CenterY="14"/>
                                    </Canvas.RenderTransform>
                                    <Ellipse Width="24" Height="21" Canvas.Left="2" Canvas.Top="4" Fill="#11150D" Opacity=".8"/>
                                    <Path Fill="{TemplateBinding Background}" Stroke="#28321B" StrokeThickness="1.2"
                                          Data="M3,14 C3,7 7,3 13,3 C20,2 25,7 25,14 C26,20 20,24 14,24 C7,24 2,20 3,14 Z"/>
                                    <Path Fill="#BFE4A96B" Data="M7,11 Q8,6 15,6 Q16,6 15,7 Q11,8 9,11 Q8,12 7,11 Z"/>
                                    <Ellipse Width="3.3" Height="2.2" Canvas.Left="16" Canvas.Top="15" Fill="#59475328"/>
                                    <Ellipse Width="1.7" Height="1.4" Canvas.Left="19" Canvas.Top="13" Fill="#55324122"/>
                                </Canvas>
                                <Path x:Name="Splash" Opacity="0" Fill="#C4B759" Stroke="#857640" StrokeThickness=".7"
                                      Data="M12,12 L9,4 11,2 15,10 20,6 22,8 18,13 26,12 27,15 18,17 22,23 19,25 14,19 8,24 6,22 10,17 2,17 2,14 Z"/>
                            </Canvas>
                            <TextBlock x:Name="MineCount" Text="{TemplateBinding Content}" Opacity="0"
                                       IsHitTestVisible="False" Foreground="#FFF0A8" FontSize="15" FontWeight="Bold"
                                       HorizontalAlignment="Center" VerticalAlignment="Center">
                                <TextBlock.Effect>
                                    <DropShadowEffect Color="#211A0E" ShadowDepth="0" BlurRadius="3" Opacity="1"/>
                                </TextBlock.Effect>
                            </TextBlock>
                            <Image x:Name="WolfMarker" Width="24" Height="24" HorizontalAlignment="Center"
                                   VerticalAlignment="Center" Visibility="Collapsed" IsHitTestVisible="False"
                                   Source="{DynamicResource WolfIcon}" RenderOptions.BitmapScalingMode="HighQuality"/>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="AutomationProperties.ItemStatus" Value="Marked">
                                <Setter TargetName="WolfMarker" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Skin" Property="Effect">
                                    <Setter.Value>
                                        <DropShadowEffect Color="#BBCB67" ShadowDepth="0" BlurRadius="6" Opacity=".75"/>
                                    </Setter.Value>
                                </Setter>
                            </Trigger>
                            <EventTrigger RoutedEvent="ToggleButton.Checked">
                                <BeginStoryboard>
                                    <Storyboard>
                                        <DoubleAnimationUsingKeyFrames Storyboard.TargetName="Inflation" Storyboard.TargetProperty="ScaleX">
                                            <LinearDoubleKeyFrame KeyTime="0:0:0.07" Value="1.13"/>
                                            <LinearDoubleKeyFrame KeyTime="0:0:0.16" Value=".3"/>
                                        </DoubleAnimationUsingKeyFrames>
                                        <DoubleAnimationUsingKeyFrames Storyboard.TargetName="Inflation" Storyboard.TargetProperty="ScaleY">
                                            <LinearDoubleKeyFrame KeyTime="0:0:0.07" Value="1.13"/>
                                            <LinearDoubleKeyFrame KeyTime="0:0:0.16" Value=".3"/>
                                        </DoubleAnimationUsingKeyFrames>
                                        <DoubleAnimation Storyboard.TargetName="Skin" Storyboard.TargetProperty="Opacity"
                                                         To="0" BeginTime="0:0:0.07" Duration="0:0:0.09"/>
                                        <DoubleAnimationUsingKeyFrames Storyboard.TargetName="Splash" Storyboard.TargetProperty="Opacity">
                                            <DiscreteDoubleKeyFrame KeyTime="0:0:0.07" Value=".96"/>
                                            <LinearDoubleKeyFrame KeyTime="0:0:0.25" Value="0"/>
                                        </DoubleAnimationUsingKeyFrames>
                                        <DoubleAnimation Storyboard.TargetName="Stain" Storyboard.TargetProperty="Opacity"
                                                         To="1" BeginTime="0:0:0.11" Duration="0:0:0.15"/>
                                        <DoubleAnimation Storyboard.TargetName="MineCount" Storyboard.TargetProperty="Opacity"
                                                         To="1" BeginTime="0:0:0.15" Duration="0:0:0.11"/>
                                    </Storyboard>
                                </BeginStoryboard>
                            </EventTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <DockPanel Margin="16">
        <Grid DockPanel.Dock="Top" Margin="0,0,0,11">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBlock Text="Minesweeper" Foreground="#D5DBB2" FontSize="22" FontWeight="SemiBold" VerticalAlignment="Center"/>
            <StackPanel Grid.Column="1" Orientation="Horizontal" Margin="8,0,12,0" VerticalAlignment="Center">
                <TextBlock Text="Mines left" Foreground="#A3A786" FontSize="13" Margin="0,0,6,0"/>
                <TextBlock x:Name="MinesLeft" Foreground="#EAD995" FontSize="13" FontWeight="Bold"
                           MinWidth="29" TextAlignment="Right"/>
            </StackPanel>
            <TextBlock Grid.Column="2" Text="40 × 20" Foreground="#A3A786" FontSize="13" VerticalAlignment="Center"/>
            <Button x:Name="VictoryPreview" Grid.ColumnSpan="3" HorizontalAlignment="Center"
                    Width="34" Height="32" Content="&#x2623;" FontFamily="Segoe UI Symbol" FontSize="19"
                    Foreground="#D6E58F" Background="#364129" BorderBrush="#788950" Cursor="Hand"
                    ToolTip="Preview victory animation" AutomationProperties.Name="Preview victory animation"
                    IsEnabled="{Binding IsEnabled, ElementName=Field}">
                <Button.Template>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="HazardFrame" Background="{TemplateBinding Background}"
                                BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="HazardFrame" Property="Background" Value="#4D5C34"/>
                                <Setter TargetName="HazardFrame" Property="BorderBrush" Value="#C5D785"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="HazardFrame" Property="BorderBrush" Value="#C5D785"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="HazardFrame" Property="Opacity" Value=".45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Button.Template>
            </Button>
        </Grid>
        <Border Background="#10130D" BorderBrush="#4A5035" BorderThickness="1" Padding="5" CornerRadius="8">
            <Grid>
                <Viewbox Stretch="Uniform">
                    <UniformGrid x:Name="Field" Rows="20" Columns="40" Width="1120" Height="560"/>
                </Viewbox>
                <Canvas x:Name="ExplosionLayer" ClipToBounds="True" IsHitTestVisible="False" Visibility="Hidden">
                    <Canvas x:Name="MineBlast" Width="160" Height="160" Opacity="0">
                        <Canvas.RenderTransform>
                            <ScaleTransform x:Name="BlastScale" CenterX="80" CenterY="80"/>
                        </Canvas.RenderTransform>
                        <Ellipse Width="154" Height="154" Canvas.Left="3" Canvas.Top="3">
                            <Ellipse.Fill>
                                <RadialGradientBrush>
                                    <GradientStop Color="#FFFDEA9A" Offset="0"/>
                                    <GradientStop Color="#F8F4A63C" Offset=".29"/>
                                    <GradientStop Color="#B5DC642F" Offset=".55"/>
                                    <GradientStop Color="#00A7602C" Offset="1"/>
                                </RadialGradientBrush>
                            </Ellipse.Fill>
                        </Ellipse>
                        <Ellipse Width="130" Height="130" Canvas.Left="15" Canvas.Top="15"
                                 Stroke="#F5B95A" StrokeThickness="2.3" Opacity=".85"/>
                        <Path Fill="#FFF1AC" Stroke="#F2B14B" StrokeThickness="1.3"
                              Data="M81,35 L87,66 108,49 99,71 136,73 103,84 118,111 94,94 91,130 79,101 61,118 64,96 40,103 55,84 27,72 63,72 49,50 73,64 Z"/>
                        <Path Fill="#BE9651" Stroke="#382418" StrokeThickness="1"
                              Data="M20,40 L30,36 34,45 23,49 Z M108,19 L114,12 121,19 115,27 Z M141,60 L150,55 154,62 145,68 Z M132,117 L141,120 138,131 130,129 Z M46,128 L55,132 51,142 44,137 Z M15,88 L25,93 20,102 10,96 Z"/>
                    </Canvas>
                </Canvas>
                <Canvas x:Name="BuboesLayer" ClipToBounds="True" IsHitTestVisible="False" Visibility="Hidden"/>
                <Grid x:Name="MineReveal" Background="#C5181B14" Visibility="Collapsed">
                <StackPanel HorizontalAlignment="Center" VerticalAlignment="Center" Margin="0,70,0,0">
                    <Viewbox x:Name="EmperorPortrait" Stretch="Uniform" HorizontalAlignment="Center">
                        <Grid Width="28" Height="28">
                            <Canvas x:Name="EmperorArt" Width="28" Height="28">
                                <Path Fill="#29201B" Stroke="#BF893F" StrokeThickness="1"
                                      Data="M14,1 L20,3 24,7 26,14 24,21 20,25 14,27 8,25 4,21 2,14 4,7 8,3 Z"/>
                                <Path Fill="#B98137" Stroke="#F6D172" StrokeThickness=".55"
                                      Data="M14,3 L15,7 19,4 18,8 22,7 20,10 24,11 21,13 24,15 20,16 21,20 17,18 14,23 11,18 7,20 8,16 4,15 7,13 4,11 8,10 6,7 10,8 9,4 13,7 Z"/>
                                <Path Fill="#39271D" Data="M5,23 L7,19 11,17 17,17 21,19 23,23 19,25 9,25 Z"/>
                                <Path Fill="#CE935B" Stroke="#55321E" StrokeThickness=".65"
                                      Data="M10,10 L12,8 16,8 18,10 18,15 16,19 14,21 12,19 10,15 Z"/>
                                <Path Fill="#FFDB9D" Data="M12,10 H16 L17,12 16,14 14,15 14,18 12,17 11,14 Z"/>
                                <Path Stroke="#48291B" StrokeThickness=".8"
                                      Data="M11,13 H13 M15,13 H17 M13,16 H15 M13,18 H15"/>
                                <Path Stroke="#FFE690" StrokeThickness=".85"
                                      Data="M10,12 L8,10 M10,10 L9,8 M11,9 L10,7 M18,12 L20,10 M18,10 L19,8 M17,9 L18,7 M7,22 L11,21 M21,22 L17,21"/>
                            </Canvas>
                            <Canvas x:Name="NurgleArt" Width="28" Height="28" Visibility="Collapsed">
                                <Path Fill="#304022" Stroke="#9A9E56" StrokeThickness=".8"
                                      Data="M2,23 Q1,18 5,15 L6,11 3,9 2,4 6,6 9,9 Q14,4 20,9 L22,6 26,5 25,10 22,13 Q27,18 26,24 L22,27 H6 Z"/>
                                <Path Fill="#B6A465" Stroke="#584831" StrokeThickness=".6"
                                      Data="M6,11 Q4,9 3,5 Q7,7 9,10 Z M20,10 Q23,6 26,6 Q25,10 22,13 Z"/>
                                <Path Fill="#738549" Stroke="#354627" StrokeThickness=".7"
                                      Data="M7,13 Q9,8 14,8 Q21,8 22,15 Q24,19 20,23 Q17,27 12,25 Q6,24 6,19 Z"/>
                                <Path Fill="#9DA354" Data="M8,14 Q11,9 15,9 Q17,9 18,11 Q15,11 13,13 L10,16 Z M17,18 Q20,16 21,18 Q22,20 19,22 L17,22 Z"/>
                                <Path Fill="#3D3123" Data="M7,19 Q11,22 15,20 Q19,18 22,17 Q21,22 17,24 Q11,26 7,19 Z"/>
                                <Path Fill="#E4D299" Data="M10,21 L12,21 12,23 11,23 Z M14,21 L16,20 17,22 15,23 Z M18,20 L20,19 19,21 Z"/>
                                <Path Fill="#E4C65C" Stroke="#53432A" StrokeThickness=".7"
                                      Data="M9,15 Q11,13 13,15 Q12,17 9,16 Z M16,14 Q18,12 20,14 Q20,16 17,16 Z"/>
                                <Path Fill="#28311F" Data="M11,14 H12 V16 H11 Z M18,13 H19 V15 H18 Z M13,18 L15,16 16,18 Z"/>
                                <Path Fill="#B7CC62" Stroke="#576631" StrokeThickness=".5"
                                      Data="M4,17 Q5,15 7,16 Q8,18 6,19 Q4,19 4,17 Z M21,12 Q23,10 24,12 Q25,14 23,15 Q21,15 21,12 Z M22,22 Q24,20 25,22 Q26,24 24,25 Q22,25 22,22 Z"/>
                            </Canvas>
                        </Grid>
                    </Viewbox>
                    <Border Margin="0,7,0,0" Padding="16,5" HorizontalAlignment="Center" 
                            Background="#F2241C16" BorderBrush="#CEA052" BorderThickness="1" CornerRadius="4">
                        <TextBlock x:Name="RoundMessage" Text="HERESY PURGED" Foreground="#FFE3A0" FontFamily="Georgia"
                                   FontSize="18" FontWeight="Bold"/>
                    </Border>
                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Center" Margin="0,10,0,0">
                        <StackPanel.Resources>
                            <Style TargetType="Button">
                                <Setter Property="FontFamily" Value="Segoe UI"/>
                                <Setter Property="FontWeight" Value="SemiBold"/>
                                <Setter Property="FontSize" Value="14"/>
                                <Setter Property="MinWidth" Value="100"/>
                                <Setter Property="Padding" Value="12,6"/>
                                <Setter Property="Cursor" Value="Hand"/>
                                <Setter Property="Foreground" Value="#ECE2C5"/>
                                <Setter Property="Background" Value="#34342A"/>
                                <Setter Property="BorderBrush" Value="#88764F"/>
                                <Setter Property="Template">
                                    <Setter.Value>
                                        <ControlTemplate TargetType="Button">
                                            <Border x:Name="ButtonFrame" Background="{TemplateBinding Background}"
                                                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1"
                                                    Padding="{TemplateBinding Padding}" CornerRadius="4">
                                                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Border>
                                            <ControlTemplate.Triggers>
                                                <Trigger Property="IsMouseOver" Value="True">
                                                    <Setter TargetName="ButtonFrame" Property="BorderBrush" Value="#F4D88B"/>
                                                </Trigger>
                                                <Trigger Property="IsKeyboardFocused" Value="True">
                                                    <Setter TargetName="ButtonFrame" Property="BorderBrush" Value="#F4D88B"/>
                                                </Trigger>
                                            </ControlTemplate.Triggers>
                                        </ControlTemplate>
                                    </Setter.Value>
                                </Setter>
                            </Style>
                        </StackPanel.Resources>
                        <Button x:Name="CloseBoard" Content="Close" Margin="0,0,8,0"/>
                        <Button x:Name="ReplayBoard" Content="Play again" Background="#655027" BorderBrush="#BB924E"/>
                    </StackPanel>
                </StackPanel>
                </Grid>
            </Grid>
        </Border>
    </DockPanel>
</Window>
"@
    $boardWindow = [Windows.Markup.XamlReader]::Parse($layout)
    $wolfIcon = [Windows.Media.Imaging.BitmapImage]::new()
    $wolfIcon.BeginInit()
    $wolfIcon.CacheOption = 'OnLoad'
    $wolfIcon.UriSource = [uri](Join-Path $PSScriptRoot 'WolfMarker.png')
    $wolfIcon.DecodePixelWidth = 64
    $wolfIcon.EndInit()
    $wolfIcon.Freeze()
    $boardWindow.Resources['WolfIcon'] = $wolfIcon
    $field = $boardWindow.FindName('Field')
    $mineReveal = $boardWindow.FindName('MineReveal')
    $emperorPortrait = $boardWindow.FindName('EmperorPortrait')
    $emperorPortrait.Width = $owner.Width
    $emperorPortrait.Height = $owner.Height
    $closeBoard = $boardWindow.FindName('CloseBoard')
    $replayBoard = $boardWindow.FindName('ReplayBoard')
    $victoryPreview = $boardWindow.FindName('VictoryPreview')
    $explosionLayer = $boardWindow.FindName('ExplosionLayer')
    $mineBlast = $boardWindow.FindName('MineBlast')
    $blastScale = $boardWindow.FindName('BlastScale')
    $emperorArt = $boardWindow.FindName('EmperorArt')
    $nurgleArt = $boardWindow.FindName('NurgleArt')
    $roundMessage = $boardWindow.FindName('RoundMessage')
    $buboesLayer = $boardWindow.FindName('BuboesLayer')
    $showResult = {
        $explosionLayer.Visibility = 'Hidden'
        $mineReveal.Opacity = 1
        $mineReveal.Visibility = 'Visible'
        $fade = [Windows.Media.Animation.DoubleAnimation]::new(
            0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(160)))
        $fade.FillBehavior = 'Stop'
        $mineReveal.BeginAnimation([Windows.UIElement]::OpacityProperty,$fade)
        if ($replayBoard.IsVisible) { [void]$replayBoard.Focus() }
    }.GetNewClosure()

    $revealMine = {
        param($sender, $eventArgs)
        if (-not $field.IsEnabled) { return }
        $field.IsEnabled = $false
        $point = $sender.TranslatePoint(
            [Windows.Point]::new($sender.ActualWidth / 2, $sender.ActualHeight / 2), $explosionLayer)
        [Windows.Controls.Canvas]::SetLeft($mineBlast, $point.X - $mineBlast.Width / 2)
        [Windows.Controls.Canvas]::SetTop($mineBlast, $point.Y - $mineBlast.Height / 2)
        $explosionLayer.Visibility = 'Visible'
        $duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(550))
        $expansion = [Windows.Media.Animation.DoubleAnimation]::new(0.16, 1.2, $duration)
        $decelerate = [Windows.Media.Animation.QuadraticEase]::new()
        $decelerate.EasingMode = 'EaseOut'
        $expansion.EasingFunction = $decelerate
        $blastScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty,$expansion)
        $blastScale.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty,$expansion)

        $flash = [Windows.Media.Animation.DoubleAnimationUsingKeyFrames]::new()
        $flash.Duration = $duration
        foreach ($frame in @(
            @{ At = 40; Alpha = 1.0 }
            @{ At = 220; Alpha = 0.85 }
            @{ At = 550; Alpha = 0.0 }
        )) {
            $time = [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($frame.At))
            $flash.KeyFrames.Add([Windows.Media.Animation.LinearDoubleKeyFrame]::new($frame.Alpha,$time))
        }
        $flash.Add_Completed($showResult)
        $mineBlast.BeginAnimation([Windows.UIElement]::OpacityProperty,$flash)
    }.GetNewClosure()
    $bubbleStyle = $boardWindow.FindResource('RotBubble')
    $palette = @('Olive', 'Moss', 'Amber') | ForEach-Object { $boardWindow.FindResource($_) }
    $cellCount = $field.Rows * $field.Columns
    $mineCount = 120
    $safeCount = $cellCount - $mineCount
    $round = @{ SafeOpened = 0; Previewing = $false; OpeningRegion = $false }
    $finishPreview = {
        if (-not $boardWindow.IsVisible) { return }
        $mineReveal.Visibility = 'Collapsed'
        $mineReveal.BeginAnimation([Windows.UIElement]::OpacityProperty,$null)
        $buboesLayer.BeginAnimation([Windows.UIElement]::OpacityProperty,$null)
        $buboesLayer.Visibility = 'Hidden'
        $buboesLayer.Children.Clear()
        $emperorArt.Visibility = 'Visible'
        $nurgleArt.Visibility = 'Collapsed'
        $roundMessage.Text = 'HERESY PURGED'
        $round.Previewing = $false
        $field.IsEnabled = $true
    }.GetNewClosure()
    $showVictory = {
        $emperorArt.Visibility = 'Collapsed'
        $nurgleArt.Visibility = 'Visible'
        $roundMessage.Text = 'YOU HAVE ACCEPTED THE GIFTS'
        & $showResult
    }.GetNewClosure()

    $startVictory = {
        $field.IsEnabled = $false
        $buboesLayer.Visibility = 'Visible'
        $brush = [Windows.Media.RadialGradientBrush]::new()
        $brush.GradientOrigin = [Windows.Point]::new(0.33,0.27)
        foreach ($stop in @(
            @{ Color = '#F5E998'; At = 0.0 }
            @{ Color = '#B8BA54'; At = 0.25 }
            @{ Color = '#777F39'; At = 0.64 }
            @{ Color = '#433E25'; At = 1.0 }
        )) {
            $color = [Windows.Media.ColorConverter]::ConvertFromString($stop.Color)
            $brush.GradientStops.Add([Windows.Media.GradientStop]::new($color,$stop.At))
        }
        $brush.Freeze()
        $pitchX = $buboesLayer.ActualWidth / 15
        $pitchY = $buboesLayer.ActualHeight / 9
        $rim = [Windows.Media.BrushConverter]::new().ConvertFromString('#645133')
        $rim.Freeze()

        foreach ($row in 0..8) {
            foreach ($column in 0..14) {
                $bubo = [Windows.Shapes.Ellipse]::new()
                $size = (Get-Random -Minimum 85 -Maximum 154) / 100 * [Math]::Min($pitchX,$pitchY)
                $bubo.Width = $size
                $bubo.Height = 0.9 * $size
                $bubo.Fill = $brush
                $bubo.Stroke = $rim
                $bubo.StrokeThickness = 1.6
                $bubo.RenderTransformOrigin = [Windows.Point]::new(0.5,0.5)
                $swell = [Windows.Media.ScaleTransform]::new(0,0)
                $bubo.RenderTransform = $swell
                $x = ($column + (Get-Random -Minimum 25 -Maximum 76) / 100) * $pitchX
                $y = ($row + (Get-Random -Minimum 25 -Maximum 76) / 100) * $pitchY
                [Windows.Controls.Canvas]::SetLeft($bubo, $x - $bubo.Width / 2)
                [Windows.Controls.Canvas]::SetTop($bubo, $y - $bubo.Height / 2)
                [void]$buboesLayer.Children.Add($bubo)
                $inflate = [Windows.Media.Animation.DoubleAnimation]::new(
                    0.0, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(600)))
                $inflate.BeginTime = [TimeSpan]::FromMilliseconds(65 * $column + 45 * $row + (Get-Random -Minimum 0 -Maximum 360))
                $ease = [Windows.Media.Animation.QuadraticEase]::new()
                $ease.EasingMode = 'EaseOut'
                $inflate.EasingFunction = $ease
                $swell.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty,$inflate)
                $swell.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty,$inflate)
            }
        }
        $dwell = [Windows.Media.Animation.DoubleAnimation]::new(
            0.9, 1.0, [Windows.Duration]::new([TimeSpan]::FromMilliseconds(2550)))
        $dwell.Add_Completed($showVictory)
        $buboesLayer.BeginAnimation([Windows.UIElement]::OpacityProperty,$dwell)
    }.GetNewClosure()
    $getNeighbors = {
        param([int]$index)
        $row = [int][Math]::Floor($index / $field.Columns)
        $column = $index % $field.Columns
        $firstRow = [Math]::Max(0, $row - 1)
        $lastRow = [Math]::Min($field.Rows - 1, $row + 1)
        $firstColumn = [Math]::Max(0, $column - 1)
        $lastColumn = [Math]::Min($field.Columns - 1, $column + 1)
        for ($neighborRow = $firstRow; $neighborRow -le $lastRow; $neighborRow++) {
            for ($neighborColumn = $firstColumn; $neighborColumn -le $lastColumn; $neighborColumn++) {
                $neighbor = $neighborRow * $field.Columns + $neighborColumn
                if ($neighbor -ne $index) { $neighbor }
            }
        }
    }.GetNewClosure()

    $revealSafe = {
        param($sender, $eventArgs)
        if (-not $field.IsEnabled) { return }
        $round.SafeOpened++
        if ($round.SafeOpened -eq $safeCount) {
            & $startVictory
            return
        }
        if ($sender.Content -or $round.OpeningRegion) { return }

        $round.OpeningRegion = $true
        try {
            $pending = [Collections.Generic.Queue[int]]::new()
            $pending.Enqueue($field.Children.IndexOf($sender))
            while ($pending.Count -gt 0 -and $field.IsEnabled) {
                foreach ($index in (& $getNeighbors ($pending.Dequeue()))) {
                    $neighbor = $field.Children[$index]
                    if ($neighbor.IsChecked -or $neighbor.Tag -eq 'Mine' -or
                        [Windows.Automation.AutomationProperties]::GetItemStatus($neighbor) -eq 'Marked') { continue }

                    $neighbor.IsChecked = $true
                    if (-not $neighbor.Content) { $pending.Enqueue($index) }
                }
            }
        } finally {
            $round.OpeningRegion = $false
        }
    }.GetNewClosure()

    $victoryPreview.Add_Click({
        if (-not $field.IsEnabled) { return }
        $round.Previewing = $true
        & $startVictory
    }.GetNewClosure())
    $minesLeftLabel = $boardWindow.FindName('MinesLeft')
    $markers = @{ Count = 0 }
    $toggleMarker = {
        param($sender, $eventArgs)
        if ($sender.IsChecked) { return }
        $marked = [Windows.Automation.AutomationProperties]::GetItemStatus($sender) -eq 'Marked'
        $status = if ($marked) { '' } else { 'Marked' }
        [Windows.Automation.AutomationProperties]::SetItemStatus($sender, $status)
        $markers.Count += if ($marked) { -1 } else { 1 }
        $minesLeftLabel.Text = [string]($mineCount - $markers.Count)
        $eventArgs.Handled = $true
    }.GetNewClosure()
    $openNeighbors = {
        param($sender, $eventArgs)
        if ([Windows.Automation.AutomationProperties]::GetItemStatus($sender) -eq 'Marked') {
            $eventArgs.Handled = $true
            return
        }
        if (-not $sender.IsChecked) { return }
        $eventArgs.Handled = $true
        if ($sender.Tag -eq 'Mine' -or $eventArgs.ClickCount -ne 2) { return }

        foreach ($index in (& $getNeighbors ($field.Children.IndexOf($sender)))) {
            $neighbor = $field.Children[$index]
            if (-not $field.IsEnabled) { break }
            if (-not $neighbor.IsChecked -and
                [Windows.Automation.AutomationProperties]::GetItemStatus($neighbor) -ne 'Marked') {
                $neighbor.IsChecked = $true
            }
        }
    }.GetNewClosure()

    $protectLeftRelease = {
        param($sender, $eventArgs)
        if ($sender.IsChecked -or [Windows.Automation.AutomationProperties]::GetItemStatus($sender) -eq 'Marked') {
            $eventArgs.Handled = $true
        }
    }
    $resetBoard = {
        $mineReveal.BeginAnimation([Windows.UIElement]::OpacityProperty, $null)
        $mineReveal.Visibility = 'Collapsed'
        $explosionLayer.Visibility = 'Hidden'
        $buboesLayer.BeginAnimation([Windows.UIElement]::OpacityProperty,$null)
        $buboesLayer.Visibility = 'Hidden'
        $buboesLayer.Children.Clear()
        $emperorArt.Visibility = 'Visible'
        $nurgleArt.Visibility = 'Collapsed'
        $roundMessage.Text = 'HERESY PURGED'
        $round.SafeOpened = 0
        $round.OpeningRegion = $false
        $round.Previewing = $false
        $mineBlast.BeginAnimation([Windows.UIElement]::OpacityProperty,$null)
        $field.Children.Clear()
        $markers.Count = 0
        $minesLeftLabel.Text = [string]$mineCount
        $minePositions = [Collections.Generic.HashSet[int]]::new()
        foreach ($position in (0..($cellCount - 1) | Get-Random -Count $mineCount)) {
            [void]$minePositions.Add($position)
        }
        foreach ($index in 0..($cellCount - 1)) {
            $bubble = [Windows.Controls.Primitives.ToggleButton]::new()
            $bubble.Style = $bubbleStyle
            $bubble.Add_PreviewMouseRightButtonUp($toggleMarker)
            $bubble.Add_PreviewMouseLeftButtonDown($openNeighbors)
            $bubble.Add_PreviewMouseLeftButtonUp($protectLeftRelease)
            $bubble.Background = $palette[(Get-Random -Maximum $palette.Count)]
            if ($minePositions.Contains($index)) {
                $bubble.Tag = 'Mine'
                $bubble.Add_Checked($revealMine)
            } else {
                $bubble.Add_Checked($revealSafe)
                $nearbyMines = 0
                foreach ($neighbor in (& $getNeighbors $index)) {
                    if ($minePositions.Contains($neighbor)) { $nearbyMines++ }
                }
                if ($nearbyMines -gt 0) { $bubble.Content = [string]$nearbyMines }
            }
            [void]$field.Children.Add($bubble)
        }
        $field.IsEnabled = $true
    }.GetNewClosure()
    $closeBoard.Add_Click({ $boardWindow.Close() }.GetNewClosure())
    $replayBoard.Add_Click({ & $resetBoard }.GetNewClosure())
    & $resetBoard
    $boardWindow.Add_PreviewKeyDown({
        param($sender, $eventArgs)
        if ($eventArgs.Key -eq 'Escape') {
            $eventArgs.Handled = $true
            if ($round.Previewing) {
                & $finishPreview
            } else {
                $sender.Close()
            }
        }
    }.GetNewClosure())
    $boardWindow.Owner = $owner
    $boardWindow.Show()
}